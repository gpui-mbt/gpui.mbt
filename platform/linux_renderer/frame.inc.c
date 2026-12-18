/* Shared validated scene preflight, grayscale text, GLES2 drawing and readback.
 * Including platform supplies struct host, check, window_check, pump, submit_frame,
 * native_e2e_enabled, and GPUI_RENDER_EXPORT(name). submit_frame owns scheduling
 * and native swap; this file must not call Wayland or Xlib. */
struct staged_text {
  int item_index;
  struct gpui_linux_text_mask mask;
  GLuint texture;
  double u0, v0, u1, v1;
};

static struct gpui_host_image *find_host_image(struct host *h,
                                               uint64_t resource_id,
                                               int32_t frame_index) {
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    if (h->images[i].used && h->images[i].resource_id == resource_id &&
        h->images[i].frame_index == frame_index)
      return &h->images[i];
  }
  return NULL;
}

int32_t GPUI_RENDER_EXPORT(upload_image_v1)(int32_t token,
                                            int32_t resource_id_lo,
                                            int32_t resource_id_hi,
                                            int32_t frame_index,
                                            int32_t width, int32_t height,
                                            const uint8_t *rgba,
                                            int32_t length) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (h->state)
    return GPUI_STOPPING;
  if (frame_index < 0 || frame_index >= 256 || width < 1 || width > 16384 ||
      height < 1 || height > 16384)
    return GPUI_INVALID;
  int64_t expected = (int64_t)width * (int64_t)height * 4;
  if (expected > GPUI_MAX_IMAGE_BYTES)
    return GPUI_RESOURCE;
  if (!rgba || length < 0 || (int64_t)length != expected)
    return GPUI_INVALID;
  uint64_t rid = ((uint64_t)(uint32_t)resource_id_hi << 32) |
                 (uint64_t)(uint32_t)resource_id_lo;
  struct gpui_host_image *slot = find_host_image(h, rid, frame_index);
  if (!slot) {
    for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
      if (!h->images[i].used && !h->images[i].texture) {
        slot = &h->images[i];
        break;
      }
    }
  }
  if (!slot) {
    for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
      if (!h->images[i].used) {
        slot = &h->images[i];
        break;
      }
    }
  }
  if (!slot)
    return GPUI_RESOURCE;
  size_t other_bytes = 0;
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    if (&h->images[i] != slot && h->images[i].used) {
      size_t item_bytes =
          (size_t)h->images[i].width * (size_t)h->images[i].height * 4;
      if (item_bytes > (size_t)GPUI_MAX_IMAGE_BYTES - other_bytes)
        return GPUI_RESOURCE;
      other_bytes += item_bytes;
    }
  }
  if ((size_t)expected > (size_t)GPUI_MAX_IMAGE_BYTES - other_bytes)
    return GPUI_RESOURCE;
  uint8_t *copy = malloc((size_t)expected);
  if (!copy)
    return GPUI_RESOURCE;
  memcpy(copy, rgba, (size_t)expected);
  free(slot->rgba);
  slot->rgba = copy;
  slot->resource_id = rid;
  slot->frame_index = frame_index;
  slot->width = width;
  slot->height = height;
  slot->used = 1;
  slot->dirty = 1;
  return GPUI_OK;
}

int32_t GPUI_RENDER_EXPORT(release_image_v1)(int32_t token,
                                             int32_t resource_id_lo,
                                             int32_t resource_id_hi) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  uint64_t rid = ((uint64_t)(uint32_t)resource_id_hi << 32) |
                 (uint64_t)(uint32_t)resource_id_lo;
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    if (h->images[i].used && h->images[i].resource_id == rid) {
      free(h->images[i].rgba);
      h->images[i].rgba = NULL;
      h->images[i].used = 0;
      h->images[i].dirty = 0;
      h->images[i].width = 0;
      h->images[i].height = 0;
    }
  }
  return GPUI_OK;
}

static void release_staged_text(struct staged_text *texts, int count,
                                 int textures_current) {
  for (int i = 0; i < count; ++i) {
    if (textures_current && texts[i].texture)
      glDeleteTextures(1, &texts[i].texture);
    gpui_linux_text_mask_release_v1(&texts[i].mask);
  }
}

static int text_status(int status) {
  switch (status) {
  case GPUI_LINUX_TEXT_OK:
    return GPUI_OK;
  case GPUI_LINUX_TEXT_UNSUPPORTED_INPUT:
  case GPUI_LINUX_TEXT_UNSUPPORTED_COLOR:
  case GPUI_LINUX_TEXT_UNSUPPORTED_RASTER:
    return GPUI_UNSUPPORTED;
  case GPUI_LINUX_TEXT_INPUT_TOO_LARGE:
  case GPUI_LINUX_TEXT_RESOURCE_LIMIT:
  case GPUI_LINUX_TEXT_CAPACITY_TOO_SMALL:
    return GPUI_RESOURCE;
  case GPUI_LINUX_TEXT_INVALID_ARGUMENT:
  case GPUI_LINUX_TEXT_INVALID_COORDINATES:
    return GPUI_INVALID;
  default:
    return GPUI_NATIVE;
  }
}

/* Validate all common fields and every transformed corner before rasterizing
 * or touching GL. Same limits as the original private quad ABI. */
static int valid_common_item(const double *q) {
  if (q[2] < 0 || q[3] < 0 || q[14] < 0 || q[14] > 1 || q[17] < 0 ||
      q[18] < 0)
    return 0;
  for (int c = 4; c < 8; ++c)
    if (q[c] < 0 || q[c] > 255)
      return 0;
  for (int j = 0; j < 4; ++j) {
    double px = q[0] + ((j == 1 || j == 3) ? q[2] : 0);
    double py = q[1] + ((j >= 2) ? q[3] : 0);
    double tx = q[8] * px + q[10] * py + q[12];
    double ty = q[9] * px + q[11] * py + q[13];
    if (!isfinite(tx) || !isfinite(ty) || fabs(tx) > 1e20 || fabs(ty) > 1e20)
      return 0;
  }
  return 1;
}

static int item_scissor(struct host *h, const double *q) {
  double left = fmax(0, q[15]), top = fmax(0, q[16]);
  double right = fmin(h->width, q[15] + q[17]);
  double bottom = fmin(h->height, q[16] + q[18]);
  if (right <= left || bottom <= top)
    return 0;
  /* Device sample centers inside the logical half-open viewport-space clip. */
  int x = (int)ceil(left * h->scale - 0.5);
  int y = (int)ceil(top * h->scale - 0.5);
  int r = (int)ceil(right * h->scale - 0.5);
  int b = (int)ceil(bottom * h->scale - 0.5);
  int dw = h->width * h->scale, dh = h->height * h->scale;
  if (x < 0) x = 0;
  if (y < 0) y = 0;
  if (r < 0) r = 0;
  if (b < 0) b = 0;
  if (x > dw) x = dw;
  if (r > dw) r = dw;
  if (y > dh) y = dh;
  if (b > dh) b = dh;
  if (r <= x || b <= y)
    return 0;
  glScissor(x, dh - b, r - x, b - y);
  return 1;
}

static int32_t present_mixed(int32_t abi, int32_t expected_abi, int stride,
                            int origin_enabled, int shape_enabled,
                            int image_enabled, int styled_text_enabled,
                            int force_capture,
                            int32_t token, int32_t window,
                            const double *data, int32_t length,
                            const uint8_t *text, int32_t text_length) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (h->state)
    return GPUI_STOPPING;
  if (h->error)
    return h->error;
  s = pump(h, 0);
  if (s)
    return s;
  /* Native dispatch can close/destroy the target. Revalidate after callbacks
   * before staging or touching EGL; no captured host state is assumed live. */
  if (h->state)
    return GPUI_STOPPING;
  if (h->window != window || !h->configured)
    return GPUI_STALE;
  if (abi != expected_abi || !data || length < 5 ||
      (length - 5) % stride || text_length < 0 ||
      (text_length && !text))
    return GPUI_INVALID;
  if ((length - 5) / stride > GPUI_MAX_ITEMS ||
      text_length > GPUI_MAX_FRAME_TEXT_BYTES)
    return GPUI_RESOURCE;
  for (int i = 0; i < length; ++i)
    if (!isfinite(data[i]) || fabs(data[i]) > 1e20)
      return GPUI_INVALID;
  int text_count = 0;
  for (int i = 5; i < length; i += stride) {
    const double *record = data + i, *q = record + 1;
    if (floor(record[0]) != record[0])
      return GPUI_UNSUPPORTED;
    int kind = (int)record[0];
    if (kind != 0 && kind != 1 &&
        (!origin_enabled || kind != 2) &&
        (!shape_enabled || (kind != 3 && kind != 4)) &&
        (!image_enabled || kind != 5) &&
        (!styled_text_enabled || kind != 6))
      return GPUI_UNSUPPORTED;
    if (origin_enabled && kind != 2 && kind != 6 &&
        (record[23] != 0 || record[24] != 0))
      return GPUI_INVALID;
    if (!valid_common_item(q))
      return GPUI_INVALID;
    if (shape_enabled) {
      if (kind == 0 || kind == 1 || kind == 2 || kind == 5 || kind == 6) {
        if (record[25] != 0 || record[26] != 0)
          return GPUI_INVALID;
      } else if (kind == 3) {
        if (q[2] <= 0 || q[3] <= 0 || record[25] < 0 ||
            record[25] > q[2] * 0.5 || record[25] > q[3] * 0.5 ||
            record[26] != 0)
          return GPUI_INVALID;
      } else if (kind == 4) {
        if (q[2] <= 0 || q[3] <= 0 || record[25] < 0 ||
            record[25] > q[2] * 0.5 || record[25] > q[3] * 0.5 ||
            record[26] <= 0 || record[26] > q[2] * 0.5 ||
            record[26] > q[3] * 0.5)
          return GPUI_INVALID;
      }
    }
    if (image_enabled) {
      if (kind != 5) {
        for (int k = 27; k <= 33; ++k)
          if (record[k] != 0)
            return GPUI_INVALID;
      } else {
        if (record[27] < 0 || record[27] > 4294967295.0 ||
            floor(record[27]) != record[27] ||
            record[28] < 0 || record[28] > 4294967295.0 ||
            floor(record[28]) != record[28] ||
            record[29] < 0 || record[29] >= 256.0 ||
            floor(record[29]) != record[29] ||
            record[30] < 0 || record[30] > 1 ||
            record[31] < 0 || record[31] > 1 ||
            record[32] < 0 || record[32] > 1 ||
            record[33] < 0 || record[33] > 1 ||
            record[30] > record[32] || record[31] > record[33])
          return GPUI_INVALID;
        uint64_t rid = ((uint64_t)(uint32_t)record[28] << 32) |
                       (uint64_t)(uint32_t)record[27];
        if (!find_host_image(h, rid, (int32_t)record[29]))
          return GPUI_INVALID;
      }
    }
    if (styled_text_enabled) {
      if (kind != 6) {
        if (record[34] != 0 || record[35] != 0 || record[36] != 0)
          return GPUI_INVALID;
      } else {
        if (record[34] < 0 || record[35] <= 0 ||
            record[34] > text_length || record[35] > text_length - record[34] ||
            floor(record[34]) != record[34] || floor(record[35]) != record[35] ||
            record[36] < 1 || record[36] > 1000 ||
            floor(record[36]) != record[36])
          return GPUI_INVALID;
        if (record[35] > GPUI_LINUX_TEXT_MAX_FAMILY_BYTES)
          return GPUI_RESOURCE;
      }
    }
    if (kind == 0 || kind == 3 || kind == 4 || kind == 5) {
      if (record[20] != 0 || record[21] != 0 || record[22] != 0)
        return GPUI_INVALID;
    } else {
      if (++text_count > GPUI_MAX_TEXT_ITEMS)
        return GPUI_RESOURCE;
      if (record[20] < 0 || record[21] < 0 ||
          record[20] > text_length || record[21] > text_length - record[20] ||
          floor(record[20]) != record[20] || floor(record[21]) != record[21] ||
          record[22] <= 0)
        return GPUI_INVALID;
      if (record[21] > GPUI_LINUX_TEXT_MAX_TEXT_BYTES)
        return GPUI_RESOURCE;
      if (record[22] > GPUI_LINUX_TEXT_MAX_FONT_SIZE_PX)
        return GPUI_UNSUPPORTED;
    }
  }
  if (data[0] != 0 || data[1] != 0)
    return GPUI_UNSUPPORTED;
  if (data[2] != h->width || data[3] != h->height || data[4] != h->scale)
    return GPUI_BUSY;
  if (!h->configured || h->frame)
    return GPUI_BUSY;

  struct staged_text *texts = NULL;
  if (text_count > 0) {
    texts = calloc((size_t)text_count, sizeof(*texts));
    if (!texts)
      return GPUI_RESOURCE;
  }
  int staged = 0;
  size_t total_mask_bytes = 0;
  static const uint8_t sans[] = "sans";
  for (int i = 5; i < length; i += stride) {
    const double *record = data + i, *q = record + 1;
    if (record[0] != 1 && record[0] != 2 && record[0] != 6)
      continue;
    struct staged_text *item = texts + staged;
    item->item_index = (i - 5) / stride;
    ++staged;
    int offset = (int)record[20], bytes = (int)record[21];
    const uint8_t *span = bytes ? text + offset : (const uint8_t *)"";
    int32_t budget = (int32_t)(GPUI_MAX_FRAME_MASK_BYTES - total_mask_bytes);
    if (record[0] == 6) {
      int fam_offset = (int)record[34], fam_bytes = (int)record[35];
      const uint8_t *fam_span = text + fam_offset;
      struct gpui_linux_text_mask_v2 mask = {0};
      s = text_status(gpui_linux_text_raster_v3(
          GPUI_LINUX_TEXT_RASTER_STYLED_ABI, span, bytes, fam_span, fam_bytes,
          record[22], (int32_t)record[36], record[23], record[24],
          q[0], q[1], q[2], q[3], budget, &mask));
      if (!s) {
        item->mask = mask.mask; // Transfer the successful pixel ownership.
        item->u0 = mask.u0; item->v0 = mask.v0;
        item->u1 = mask.u1; item->v1 = mask.v1;
        memset(&mask, 0, sizeof(mask));
      }
    } else if (record[0] == 2) {
      struct gpui_linux_text_mask_v2 mask = {0};
      s = text_status(gpui_linux_text_raster_v2(
          GPUI_LINUX_TEXT_RASTER_ABI, span, bytes, sans, 4, record[22],
          record[23], record[24], q[0], q[1], q[2], q[3], budget, &mask));
      if (!s) {
        item->mask = mask.mask; // Transfer the successful pixel ownership.
        item->u0 = mask.u0; item->v0 = mask.v0;
        item->u1 = mask.u1; item->v1 = mask.v1;
        memset(&mask, 0, sizeof(mask));
      }
    } else {
      s = text_status(gpui_linux_text_raster_v1(
          GPUI_LINUX_TEXT_ABI, span, bytes, sans, 4, record[22], q[2], q[3],
          budget, &item->mask));
      if (!s && item->mask.pixels) {
        item->u1 = (item->mask.right - item->mask.left) / item->mask.width;
        item->v1 = (item->mask.bottom - item->mask.top) / item->mask.height;
      }
    }
    if (s)
      goto preflight_failure;
    size_t mask_bytes = (size_t)item->mask.width * (size_t)item->mask.height;
    if (mask_bytes > GPUI_MAX_FRAME_MASK_BYTES - total_mask_bytes) {
      s = GPUI_RESOURCE;
      goto preflight_failure;
    }
    total_mask_bytes += mask_bytes;
  }
  if (h->egl_surface == EGL_NO_SURFACE ||
      !eglMakeCurrent(h->egl, h->egl_surface, h->egl_surface, h->context)) {
    s = GPUI_SURFACE_LOST;
    goto preflight_failure;
  }
  if (glGetError() != GL_NO_ERROR) {
    s = GPUI_DEVICE_LOST;
    goto preflight_failure;
  }
  GLint maximum_texture = 0;
  glGetIntegerv(GL_MAX_TEXTURE_SIZE, &maximum_texture);
  if (maximum_texture <= 0 || glGetError() != GL_NO_ERROR) {
    s = GPUI_DEVICE_LOST;
    goto preflight_failure;
  }
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    if (!h->images[i].used && h->images[i].texture) {
      GLuint tex = (GLuint)h->images[i].texture;
      glDeleteTextures(1, &tex);
      h->images[i].texture = 0;
    }
  }
  glActiveTexture(GL_TEXTURE0);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  for (int i = 0; i < staged; ++i) {
    struct staged_text *item = texts + i;
    if (!item->mask.pixels)
      continue;
    if (item->mask.width > maximum_texture || item->mask.height > maximum_texture) {
      s = GPUI_RESOURCE;
      goto texture_failure;
    }
    glGenTextures(1, &item->texture);
    glBindTexture(GL_TEXTURE_2D, item->texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, item->mask.width, item->mask.height,
                 0, GL_ALPHA, GL_UNSIGNED_BYTE, item->mask.pixels);
    GLenum error = glGetError();
    if (!item->texture || error != GL_NO_ERROR) {
      s = error == GL_OUT_OF_MEMORY ? GPUI_RESOURCE : GPUI_DEVICE_LOST;
      goto texture_failure;
    }
  }
  if (image_enabled) {
    for (int i = 5; i < length; i += stride) {
      const double *record = data + i;
      if ((int)record[0] != 5)
        continue;
      uint64_t rid = ((uint64_t)(uint32_t)record[28] << 32) |
                     (uint64_t)(uint32_t)record[27];
      struct gpui_host_image *img = find_host_image(h, rid, (int32_t)record[29]);
      if (!img || !img->rgba) {
        s = GPUI_INVALID;
        goto texture_failure;
      }
      if (img->width > maximum_texture || img->height > maximum_texture) {
        s = GPUI_RESOURCE;
        goto texture_failure;
      }
      if (!img->texture || img->dirty) {
        GLuint tex = (GLuint)img->texture;
        if (!tex) {
          glGenTextures(1, &tex);
          img->texture = (uint32_t)tex;
        }
        glBindTexture(GL_TEXTURE_2D, tex);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, img->width, img->height,
                     0, GL_RGBA, GL_UNSIGNED_BYTE, img->rgba);
        GLenum error = glGetError();
        if (!img->texture || error != GL_NO_ERROR) {
          s = error == GL_OUT_OF_MEMORY ? GPUI_RESOURCE : GPUI_DEVICE_LOST;
          goto texture_failure;
        }
        img->dirty = 0;
      }
    }
  }

  /* All inputs, Pango layouts, allocations and uploads passed before clear.
   * Device/surface failures after this point retain the existing typed recovery
   * semantics; they are not an atomic-display guarantee. */
  glViewport(0, 0, h->width * h->scale, h->height * h->scale);
  glDisable(GL_SCISSOR_TEST);
  glClearColor(0, 0, 0, 0);
  glClear(GL_COLOR_BUFFER_BIT);
  glEnable(GL_BLEND);
  glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  glEnableVertexAttribArray(0);
  glEnable(GL_SCISSOR_TEST);
  int text_index = 0;
  for (int i = 5; i < length; i += stride) {
    const double *record = data + i, *q = record + 1;
    int kind = (int)record[0];
    struct staged_text *item = NULL;
    if (kind == 1 || kind == 2 || kind == 6)
      item = texts + text_index++;
    if (!item_scissor(h, q) || (item && !item->texture))
      continue;
    double left = q[0], top = q[1], right = q[0] + q[2], bottom = q[1] + q[3];
    GLfloat uvs[8];
    GLint color_uniform = -1;
    if (item) {
      const struct gpui_linux_text_mask *mask = &item->mask;
      double offset_x = kind == 1 ? q[0] : 0;
      double offset_y = kind == 1 ? q[1] : 0;
      left = offset_x + mask->left;
      top = offset_y + mask->top;
      right = offset_x + mask->right;
      bottom = offset_y + mask->bottom;
      GLfloat mapped[8] = {
          (GLfloat)item->u0, (GLfloat)item->v0,
          (GLfloat)item->u1, (GLfloat)item->v0,
          (GLfloat)item->u0, (GLfloat)item->v1,
          (GLfloat)item->u1, (GLfloat)item->v1};
      memcpy(uvs, mapped, sizeof(uvs));
      glUseProgram(h->mask_program);
      glUniform1i(h->mask_sampler_uniform, 0);
      glBindTexture(GL_TEXTURE_2D, item->texture);
      glEnableVertexAttribArray(1);
      glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 0, uvs);
      color_uniform = h->mask_color_uniform;
    } else if (kind == 3 || kind == 4) {
      GLfloat local_coords[8] = {
          0.0f, 0.0f,
          (GLfloat)q[2], 0.0f,
          0.0f, (GLfloat)q[3],
          (GLfloat)q[2], (GLfloat)q[3]};
      memcpy(uvs, local_coords, sizeof(uvs));
      glUseProgram(h->rounded_program);
      glUniform2f(h->rounded_size_uniform, (GLfloat)q[2], (GLfloat)q[3]);
      glUniform3f(h->rounded_shape_uniform, (GLfloat)record[25],
                  kind == 4 ? (GLfloat)record[26] : 0.0f,
                  h->scale > 0 ? (GLfloat)(1.0 / (double)h->scale) : 1.0f);
      glEnableVertexAttribArray(1);
      glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 0, uvs);
      color_uniform = h->rounded_color_uniform;
    } else if (kind == 5) {
      if (q[2] <= 0 || q[3] <= 0)
        continue;
      uint64_t rid = ((uint64_t)(uint32_t)record[28] << 32) |
                     (uint64_t)(uint32_t)record[27];
      struct gpui_host_image *img = find_host_image(h, rid, (int32_t)record[29]);
      if (!img || !img->texture)
        continue;
      GLfloat mapped[8] = {
          (GLfloat)record[30], (GLfloat)record[31],
          (GLfloat)record[32], (GLfloat)record[31],
          (GLfloat)record[30], (GLfloat)record[33],
          (GLfloat)record[32], (GLfloat)record[33]};
      memcpy(uvs, mapped, sizeof(uvs));
      glUseProgram(h->image_program);
      glUniform1i(h->image_sampler_uniform, 0);
      glUniform1f(h->image_opacity_uniform, (GLfloat)q[14]);
      glBindTexture(GL_TEXTURE_2D, (GLuint)img->texture);
      glEnableVertexAttribArray(1);
      glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 0, uvs);
    } else {
      glUseProgram(h->program);
      glDisableVertexAttribArray(1);
      color_uniform = h->color_uniform;
    }
    GLfloat vertices[8];
    for (int j = 0; j < 4; ++j) {
      double px = (j == 1 || j == 3) ? right : left;
      double py = j >= 2 ? bottom : top;
      double tx = q[8] * px + q[10] * py + q[12];
      double ty = q[9] * px + q[11] * py + q[13];
      vertices[j * 2] = (GLfloat)(2 * tx / h->width - 1);
      vertices[j * 2 + 1] = (GLfloat)(1 - 2 * ty / h->height);
    }
    if (kind != 5) {
      float alpha = (float)(q[7] / 255.0 * q[14]);
      glUniform4f(color_uniform, (float)(q[4] / 255.0) * alpha,
                  (float)(q[5] / 255.0) * alpha, (float)(q[6] / 255.0) * alpha,
                  alpha);
    }
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, vertices);
    glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
  }
  glDisableVertexAttribArray(0);
  glDisableVertexAttribArray(1);
  glDisable(GL_SCISSOR_TEST);
  glBindTexture(GL_TEXTURE_2D, 0);
  release_staged_text(texts, staged, 1);
  free(texts);
  texts = NULL;
  if (glGetError() != GL_NO_ERROR)
    return GPUI_DEVICE_LOST;
  uint8_t *captured = NULL;
  int capture_width = 0;
  int capture_height = 0;
  int64_t capture_width64 = (int64_t)h->width * h->scale;
  int64_t capture_height64 = (int64_t)h->height * h->scale;
  if (force_capture || native_e2e_enabled()) {
    int64_t capture_pixels = capture_width64 * capture_height64;
    if (capture_width64 <= 0 || capture_height64 <= 0 ||
        capture_width64 > 16384 || capture_height64 > 16384 ||
        capture_pixels > 16 * 1024 * 1024)
      return GPUI_RESOURCE;
    capture_width = (int)capture_width64;
    capture_height = (int)capture_height64;
    size_t capture_bytes = (size_t)capture_pixels * 4;
    captured = malloc(capture_bytes);
    uint8_t *row = malloc((size_t)capture_width * 4);
    if (!captured || !row) {
      free(captured);
      free(row);
      return GPUI_RESOURCE;
    }
    GLint old_pack_alignment = 4;
    glGetIntegerv(GL_PACK_ALIGNMENT, &old_pack_alignment);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glFinish();
    glReadPixels(0, 0, capture_width, capture_height, GL_RGBA,
                 GL_UNSIGNED_BYTE, captured);
    GLenum capture_error = glGetError();
    glPixelStorei(GL_PACK_ALIGNMENT, old_pack_alignment);
    if (capture_error != GL_NO_ERROR || glGetError() != GL_NO_ERROR) {
      free(captured);
      free(row);
      return GPUI_DEVICE_LOST;
    }
    for (int y = 0; y < capture_height / 2; ++y) {
      uint8_t *top = captured + (size_t)y * (size_t)capture_width * 4;
      uint8_t *bottom = captured + (size_t)(capture_height - y - 1) *
                                       (size_t)capture_width * 4;
      memcpy(row, top, (size_t)capture_width * 4);
      memcpy(top, bottom, (size_t)capture_width * 4);
      memcpy(bottom, row, (size_t)capture_width * 4);
    }
    free(row);
  }
  s = submit_frame(h);
  if (s) {
    free(captured);
    return s;
  }
  if (captured) {
    free(h->frame_pixels);
    h->frame_pixels = captured;
    h->frame_width = capture_width;
    h->frame_height = capture_height;
    h->frame_scale = h->scale;
  }
  return GPUI_OK;

texture_failure:
  glBindTexture(GL_TEXTURE_2D, 0);
  release_staged_text(texts, staged, 1);
  free(texts);
  return s;
preflight_failure:
  release_staged_text(texts, staged, 0);
  free(texts);
  return s;
}

int32_t GPUI_RENDER_EXPORT(present_v2)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_MIXED_FRAME_ABI, GPUI_MIXED_STRIDE, 0, 0, 0, 0, 0,
      token, window, data, length, text, text_length);
}
int32_t GPUI_RENDER_EXPORT(present_v3)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_ORIGIN_FRAME_ABI, GPUI_ORIGIN_STRIDE, 1, 0, 0, 0, 0,
      token, window, data, length, text, text_length);
}
int32_t GPUI_RENDER_EXPORT(present_v4)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_SHAPE_FRAME_ABI, GPUI_SHAPE_STRIDE, 1, 1, 0, 0, 0,
      token, window, data, length, text, text_length);
}
int32_t GPUI_RENDER_EXPORT(present_v5)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_IMAGE_FRAME_ABI, GPUI_IMAGE_STRIDE, 1, 1, 1, 0, 0,
      token, window, data, length, text, text_length);
}
int32_t GPUI_RENDER_EXPORT(present_v6)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_STYLED_TEXT_FRAME_ABI, GPUI_STYLED_TEXT_STRIDE,
      1, 1, 1, 1, 0, token, window, data, length, text, text_length);
}
int32_t GPUI_RENDER_EXPORT(present_capture_v6)(int32_t abi, int32_t token, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  return present_mixed(abi, GPUI_STYLED_TEXT_FRAME_ABI, GPUI_STYLED_TEXT_STRIDE,
      1, 1, 1, 1, 1, token, window, data, length, text, text_length);
}

static int32_t copy_captured_metrics(struct host *h, double *output) {
  if (!output)
    return GPUI_INVALID;
  if (!h->frame_pixels || h->frame_width <= 0 || h->frame_height <= 0)
    return GPUI_BUSY;
  output[0] = h->frame_width;
  output[1] = h->frame_height;
  output[2] = h->frame_scale;
  return GPUI_OK;
}

static int32_t copy_captured_pixels(struct host *h, uint8_t *output,
                                    int32_t capacity) {
  if (!h->frame_pixels || h->frame_width <= 0 || h->frame_height <= 0)
    return GPUI_BUSY;
  int64_t required = (int64_t)h->frame_width * h->frame_height * 4;
  if (required > 64 * 1024 * 1024)
    return GPUI_RESOURCE;
  if (!output || capacity < 0 || capacity != required)
    return GPUI_INVALID;
  memcpy(output, h->frame_pixels, (size_t)required);
  return GPUI_OK;
}

int32_t GPUI_RENDER_EXPORT(capture_frame_metrics_v1)(int32_t token, int32_t window,
                                                     double *output) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return status;
  return copy_captured_metrics(h, output);
}

int32_t GPUI_RENDER_EXPORT(capture_frame_copy_v1)(int32_t token, int32_t window,
                                                  uint8_t *output, int32_t capacity) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return status;
  return copy_captured_pixels(h, output, capacity);
}

int32_t GPUI_RENDER_EXPORT(test_frame_metrics_v1)(int32_t token, int32_t window,
                                   double *output) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return status;
  if (!native_e2e_enabled())
    return GPUI_UNSUPPORTED;
  return copy_captured_metrics(h, output);
}

int32_t GPUI_RENDER_EXPORT(test_frame_copy_v1)(int32_t token, int32_t window,
                                uint8_t *output, int32_t capacity) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return status;
  if (!native_e2e_enabled())
    return GPUI_UNSUPPORTED;
  return copy_captured_pixels(h, output, capacity);
}

int32_t GPUI_RENDER_EXPORT(present)(int32_t token, int32_t window, const double *data,
                     int32_t length) {
  if (!data || length < 5 || (length - 5) % GPUI_QUAD_STRIDE)
    return GPUI_INVALID;
  int count = (length - 5) / GPUI_QUAD_STRIDE;
  if (count > GPUI_MAX_ITEMS)
    return GPUI_RESOURCE;
  int mixed_length = 5 + count * GPUI_MIXED_STRIDE;
  double *mixed = malloc((size_t)mixed_length * sizeof(double));
  if (!mixed)
    return GPUI_RESOURCE;
  memcpy(mixed, data, 5 * sizeof(double));
  for (int i = 0; i < count; ++i) {
    double *record = mixed + 5 + i * GPUI_MIXED_STRIDE;
    record[0] = 0;
    memcpy(record + 1, data + 5 + i * GPUI_QUAD_STRIDE,
            GPUI_QUAD_STRIDE * sizeof(double));
    record[20] = record[21] = record[22] = 0;
  }
  int status = GPUI_RENDER_EXPORT(present_v2)(GPUI_MIXED_FRAME_ABI, token, window, mixed,
                               mixed_length, NULL, 0);
  free(mixed);
  return status;
}
