/* Private shared GLES2 shader setup. The including platform owns EGL and
 * supplies struct host with renderer fields. No platform connection operations. */
static GLuint shader(GLenum type, const char *src) {
  GLuint sh = glCreateShader(type);
  glShaderSource(sh, 1, &src, NULL);
  glCompileShader(sh);
  GLint ok;
  glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
  if (!ok) {
    glDeleteShader(sh);
    return 0;
  }
  return sh;
}
static int create_programs(struct host *h) {
  if (!h->program) {
    GLuint v =
        shader(GL_VERTEX_SHADER,
               "attribute vec2 pos; void main(){gl_Position=vec4(pos,0.,1.);}");
    GLuint f = shader(
        GL_FRAGMENT_SHADER,
        "precision mediump float; uniform vec4 color; "
        "void main(){gl_FragColor=color;}");
    if (!v || !f) {
      if (v)
        glDeleteShader(v);
      if (f)
        glDeleteShader(f);
      return GPUI_DEVICE_LOST;
    }
    h->program = glCreateProgram();
    glAttachShader(h->program, v);
    glAttachShader(h->program, f);
    glBindAttribLocation(h->program, 0, "pos");
    glLinkProgram(h->program);
    glDeleteShader(v);
    glDeleteShader(f);
    GLint ok;
    glGetProgramiv(h->program, GL_LINK_STATUS, &ok);
    if (!ok)
      return GPUI_DEVICE_LOST;
    h->color_uniform = glGetUniformLocation(h->program, "color");
  }
  if (!h->mask_program) {
    GLuint v = shader(GL_VERTEX_SHADER,
        "attribute vec2 pos; attribute vec2 uv; varying vec2 texcoord; "
        "void main(){gl_Position=vec4(pos,0.,1.);texcoord=uv;}");
    GLuint f = shader(GL_FRAGMENT_SHADER,
        "precision mediump float; uniform vec4 color; uniform sampler2D mask; "
        "varying vec2 texcoord; "
        "void main(){gl_FragColor=color*texture2D(mask,texcoord).a;}");
    if (!v || !f) {
      if (v) glDeleteShader(v);
      if (f) glDeleteShader(f);
      return GPUI_DEVICE_LOST;
    }
    h->mask_program = glCreateProgram();
    glAttachShader(h->mask_program, v);
    glAttachShader(h->mask_program, f);
    glBindAttribLocation(h->mask_program, 0, "pos");
    glBindAttribLocation(h->mask_program, 1, "uv");
    glLinkProgram(h->mask_program);
    glDeleteShader(v);
    glDeleteShader(f);
    GLint ok;
    glGetProgramiv(h->mask_program, GL_LINK_STATUS, &ok);
    if (!ok) return GPUI_DEVICE_LOST;
    h->mask_color_uniform = glGetUniformLocation(h->mask_program, "color");
    h->mask_sampler_uniform = glGetUniformLocation(h->mask_program, "mask");
  }
  if (!h->rounded_program) {
    GLuint v = shader(GL_VERTEX_SHADER,
        "attribute vec2 pos; attribute vec2 local_pos; varying vec2 v_local; "
        "void main(){gl_Position=vec4(pos,0.,1.);v_local=local_pos;}");
    GLuint f = shader(GL_FRAGMENT_SHADER,
        "#ifdef GL_FRAGMENT_PRECISION_HIGH\n"
        "precision highp float;\n"
        "#else\n"
        "precision mediump float;\n"
        "#endif\n"
        "uniform vec4 color; uniform vec2 size; uniform vec3 shape; "
        "varying vec2 v_local; "
        "float sd_rounded_box(vec2 p, vec2 b, float r) { "
        "  vec2 q = abs(p) - b + vec2(r); "
        "  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; "
        "} "
        "void main() { "
        "  vec2 half_size = size * 0.5; "
        "  vec2 p = v_local - half_size; "
        "  float r = shape.x; float bw = shape.y; float aa = max(shape.z, 0.0001); "
        "  float outer = sd_rounded_box(p, half_size, r); "
        "  float cov = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, outer); "
        "  if (bw > 0.0 && half_size.x > bw && half_size.y > bw) { "
        "    vec2 inner_half = half_size - vec2(bw); "
        "    float inner_r = max(r - bw, 0.0); "
        "    float inner = sd_rounded_box(p, inner_half, inner_r); "
        "    float inner_cov = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, inner); "
        "    cov = max(cov - inner_cov, 0.0); "
        "  } "
        "  gl_FragColor = color * cov; "
        "}");
    if (!v || !f) {
      if (v) glDeleteShader(v);
      if (f) glDeleteShader(f);
      return GPUI_DEVICE_LOST;
    }
    h->rounded_program = glCreateProgram();
    glAttachShader(h->rounded_program, v);
    glAttachShader(h->rounded_program, f);
    glBindAttribLocation(h->rounded_program, 0, "pos");
    glBindAttribLocation(h->rounded_program, 1, "local_pos");
    glLinkProgram(h->rounded_program);
    glDeleteShader(v);
    glDeleteShader(f);
    GLint ok;
    glGetProgramiv(h->rounded_program, GL_LINK_STATUS, &ok);
    if (!ok) return GPUI_DEVICE_LOST;
    h->rounded_color_uniform = glGetUniformLocation(h->rounded_program, "color");
    h->rounded_size_uniform = glGetUniformLocation(h->rounded_program, "size");
    h->rounded_shape_uniform = glGetUniformLocation(h->rounded_program, "shape");
  }
  if (!h->image_program) {
    GLuint v = shader(GL_VERTEX_SHADER,
        "attribute vec2 pos; attribute vec2 uv; varying vec2 texcoord; "
        "void main(){gl_Position=vec4(pos,0.,1.);texcoord=uv;}");
    GLuint f = shader(GL_FRAGMENT_SHADER,
        "precision mediump float; uniform float opacity; uniform sampler2D image; "
        "varying vec2 texcoord; "
        "void main(){vec4 tex=texture2D(image,texcoord);float a=tex.a*opacity;"
        "gl_FragColor=vec4(tex.rgb*a,a);}");
    if (!v || !f) {
      if (v) glDeleteShader(v);
      if (f) glDeleteShader(f);
      return GPUI_DEVICE_LOST;
    }
    h->image_program = glCreateProgram();
    glAttachShader(h->image_program, v);
    glAttachShader(h->image_program, f);
    glBindAttribLocation(h->image_program, 0, "pos");
    glBindAttribLocation(h->image_program, 1, "uv");
    glLinkProgram(h->image_program);
    glDeleteShader(v);
    glDeleteShader(f);
    GLint ok;
    glGetProgramiv(h->image_program, GL_LINK_STATUS, &ok);
    if (!ok) return GPUI_DEVICE_LOST;
    h->image_opacity_uniform = glGetUniformLocation(h->image_program, "opacity");
    h->image_sampler_uniform = glGetUniformLocation(h->image_program, "image");
  }
  return GPUI_OK;
}
