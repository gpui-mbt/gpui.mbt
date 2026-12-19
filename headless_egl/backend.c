#define _POSIX_C_SOURCE 200809L
#include "backend.h"
#include "../platform/linux_text/linux_text.h"
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <limits.h>
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef EGL_PLATFORM_SURFACELESS_MESA
#define EGL_PLATFORM_SURFACELESS_MESA 0x31DD
#endif

#define MAX_HEADLESS_WINDOWS 32
#define QUEUE_CAPACITY 1024
#define UNUSED(x) (void)(x)

struct headless_window {
  int id;
  int width, height, scale;
  int configured, frame, visible;
  EGLSurface egl_surface;
  uint8_t *frame_pixels;
  int frame_width, frame_height, frame_scale;
  char *title;
};

struct host {
  int token, window, state, error;
  pthread_t owner;
  struct headless_window windows[MAX_HEADLESS_WINDOWS];
  struct headless_window *active_win;
  double queue[QUEUE_CAPACITY][10];
  int read, count, seq;
  int width, height, scale, configured, frame;
  EGLDisplay egl;
  EGLContext context;
  EGLSurface egl_surface;
  EGLConfig config;
  GLuint program, mask_program, rounded_program, image_program;
  GLint color_uniform, mask_color_uniform, mask_sampler_uniform;
  GLint rounded_color_uniform, rounded_size_uniform, rounded_shape_uniform;
  GLint image_opacity_uniform, image_sampler_uniform;
  struct gpui_host_image images[GPUI_MAX_HOST_IMAGES];
  uint8_t *frame_pixels;
  int frame_width, frame_height, frame_scale;
};

static struct host *active;
static pthread_mutex_t registry_mutex = PTHREAD_MUTEX_INITIALIZER;
static int next_host = 1, next_window = 1;
static int stopping;

static int native_e2e_enabled(void) {
  const char *value = getenv("GPUI_NATIVE_E2E");
  return value && !strcmp(value, "1");
}

static int valid_size(int w, int h, int scale) {
  return w > 0 && h > 0 && scale > 0 && w <= 16384 / scale &&
         h <= 16384 / scale;
}

static int utf8_valid(const uint8_t *bytes, int length) {
  for (int i = 0; i < length;) {
    uint8_t c = bytes[i];
    if (c < 0x80) {
      ++i;
      continue;
    }
    int n = (c & 0xE0) == 0xC0 ? 2 : (c & 0xF0) == 0xE0 ? 3
                                   : (c & 0xF8) == 0xF0 ? 4
                                                        : 0;
    if (!n || i + n > length)
      return 0;
    uint32_t cp = c & (n == 2 ? 0x1F : n == 3 ? 0x0F : 0x07);
    for (int j = 1; j < n; ++j) {
      if ((bytes[i + j] & 0xC0) != 0x80)
        return 0;
      cp = (cp << 6) | (bytes[i + j] & 0x3F);
    }
    if ((n == 2 && cp < 0x80) || (n == 3 && cp < 0x800) ||
        (n == 4 && (cp < 0x10000 || cp > 0x10FFFF)) ||
        (cp >= 0xD800 && cp <= 0xDFFF))
      return 0;
    i += n;
  }
  return 1;
}

static int title_valid(const uint8_t *title, int length) {
  return length >= 0 && length <= 4096 && (title || !length) &&
         !(length && memchr(title, 0, (size_t)length)) &&
         utf8_valid(title, length);
}

static void sync_active_to_window(struct host *h) {
  if (!h->active_win)
    return;
  struct headless_window *w = h->active_win;
  w->frame = h->frame;
  w->frame_pixels = h->frame_pixels;
  w->frame_width = h->frame_width;
  w->frame_height = h->frame_height;
  w->frame_scale = h->frame_scale;
}

static void select_window(struct host *h, struct headless_window *w) {
  if (h->active_win == w)
    return;
  sync_active_to_window(h);
  h->active_win = w;
  if (w) {
    h->window = w->id;
    h->width = w->width;
    h->height = w->height;
    h->scale = w->scale;
    h->configured = w->configured;
    h->frame = w->frame;
    h->egl_surface = w->egl_surface;
    h->frame_pixels = w->frame_pixels;
    h->frame_width = w->frame_width;
    h->frame_height = w->frame_height;
    h->frame_scale = w->frame_scale;
  } else {
    h->window = 0;
    h->width = 0;
    h->height = 0;
    h->scale = 1;
    h->configured = 0;
    h->frame = 0;
    h->egl_surface = EGL_NO_SURFACE;
    h->frame_pixels = NULL;
    h->frame_width = 0;
    h->frame_height = 0;
    h->frame_scale = 0;
  }
}

static struct headless_window *find_window(struct host *h, int window_id) {
  if (window_id <= 0)
    return NULL;
  for (int i = 0; i < MAX_HEADLESS_WINDOWS; ++i) {
    if (h->windows[i].id == window_id)
      return &h->windows[i];
  }
  return NULL;
}

static int check(int token, struct host **out) {
  pthread_mutex_lock(&registry_mutex);
  int s = !active || active->token != token                  ? GPUI_STALE
          : !pthread_equal(active->owner, pthread_self())    ? GPUI_WRONG_THREAD
                                                             : GPUI_OK;
  if (!s)
    *out = active;
  pthread_mutex_unlock(&registry_mutex);
  return s;
}

static int window_check(int token, int window, struct host **out) {
  int s = check(token, out);
  if (s)
    return s;
  struct headless_window *w = find_window(*out, window);
  if (!w)
    return GPUI_STALE;
  select_window(*out, w);
  return GPUI_OK;
}

static void push_event(struct host *h, int window_id, int width, int height,
                       int scale, int kind, double detail, double x, double y) {
  if (!window_id || h->count >= QUEUE_CAPACITY || h->seq == INT_MAX)
    return;
  int slot = (h->read + h->count++) % QUEUE_CAPACITY;
  double *e = h->queue[slot];
  e[0] = kind;
  e[1] = window_id;
  e[2] = ++h->seq;
  e[3] = scale;
  e[4] = width;
  e[5] = height;
  e[6] = x;
  e[7] = y;
  e[8] = detail;
  e[9] = 0;
}

static int pump(struct host *h, int timeout) {
  UNUSED(timeout);
  return h->error;
}

#include "../platform/linux_renderer/programs.inc.c"

static void release_renderer(struct host *h, int terminate) {
  sync_active_to_window(h);
  if (h->egl != EGL_NO_DISPLAY) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    for (int i = 0; i < MAX_HEADLESS_WINDOWS; ++i) {
      if (h->windows[i].egl_surface != EGL_NO_SURFACE) {
        eglDestroySurface(h->egl, h->windows[i].egl_surface);
        h->windows[i].egl_surface = EGL_NO_SURFACE;
      }
    }
    if (h->context != EGL_NO_CONTEXT)
      eglDestroyContext(h->egl, h->context);
    if (terminate)
      eglTerminate(h->egl);
  }
  h->egl_surface = EGL_NO_SURFACE;
  h->context = EGL_NO_CONTEXT;
  h->program = h->mask_program = h->rounded_program = h->image_program = 0;
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    h->images[i].texture = 0;
    if (h->images[i].used)
      h->images[i].dirty = 1;
  }
  if (terminate) {
    h->egl = EGL_NO_DISPLAY;
    h->config = NULL;
  }
}

static int prepare_gpu(struct host *h) {
  if (h->egl != EGL_NO_DISPLAY && h->context != EGL_NO_CONTEXT)
    return GPUI_OK;
  if (h->egl == EGL_NO_DISPLAY) {
    PFNEGLGETPLATFORMDISPLAYEXTPROC get_display =
        (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress(
            "eglGetPlatformDisplayEXT");
    if (get_display) {
      h->egl =
          get_display(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, NULL);
    }
    if (h->egl == EGL_NO_DISPLAY || !eglInitialize(h->egl, NULL, NULL)) {
      h->egl = eglGetDisplay(EGL_DEFAULT_DISPLAY);
      if (h->egl == EGL_NO_DISPLAY || !eglInitialize(h->egl, NULL, NULL)) {
        h->egl = EGL_NO_DISPLAY;
        return GPUI_UNSUPPORTED;
      }
    }
    if (!eglBindAPI(EGL_OPENGL_ES_API)) {
      release_renderer(h, 1);
      return GPUI_DEVICE_LOST;
    }
    const EGLint attrs[] = {EGL_SURFACE_TYPE,
                            EGL_PBUFFER_BIT,
                            EGL_RENDERABLE_TYPE,
                            EGL_OPENGL_ES2_BIT,
                            EGL_RED_SIZE,
                            8,
                            EGL_GREEN_SIZE,
                            8,
                            EGL_BLUE_SIZE,
                            8,
                            EGL_ALPHA_SIZE,
                            8,
                            EGL_NONE};
    EGLint n = 0;
    if (!eglChooseConfig(h->egl, attrs, &h->config, 1, &n) || !n) {
      release_renderer(h, 1);
      return GPUI_DEVICE_LOST;
    }
  }
  if (h->context == EGL_NO_CONTEXT) {
    const EGLint ctx_attrs[] = {EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE};
    h->context = eglCreateContext(h->egl, h->config, EGL_NO_CONTEXT, ctx_attrs);
    if (h->context == EGL_NO_CONTEXT) {
      release_renderer(h, 1);
      return GPUI_DEVICE_LOST;
    }
  }
  return GPUI_OK;
}

static EGLSurface create_pbuffer(struct host *h, int width, int height) {
  const EGLint attrs[] = {EGL_WIDTH, width, EGL_HEIGHT, height, EGL_NONE};
  return eglCreatePbufferSurface(h->egl, h->config, attrs);
}

static void release_window_slot(struct host *h, struct headless_window *w) {
  if (!w || !w->id)
    return;
  if (h->active_win == w) {
    sync_active_to_window(h);
    select_window(h, NULL);
  }
  if (h->egl != EGL_NO_DISPLAY && w->egl_surface != EGL_NO_SURFACE) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, w->egl_surface);
  }
  free(w->frame_pixels);
  free(w->title);
  memset(w, 0, sizeof(*w));
  w->egl_surface = EGL_NO_SURFACE;
}

static void release_host(struct host *h) {
  sync_active_to_window(h);
  h->active_win = NULL;
  h->frame_pixels = NULL;
  release_renderer(h, 1);
  for (int i = 0; i < MAX_HEADLESS_WINDOWS; ++i) {
    free(h->windows[i].frame_pixels);
    free(h->windows[i].title);
    h->windows[i].frame_pixels = NULL;
    h->windows[i].title = NULL;
    h->windows[i].id = 0;
  }
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    free(h->images[i].rgba);
    h->images[i].rgba = NULL;
    h->images[i].used = 0;
  }
  free(h);
}

int32_t gpui_headless_egl_start(int32_t abi) {
  if (abi != GPUI_HEADLESS_EGL_ABI)
    return -GPUI_INVALID;
  pthread_mutex_lock(&registry_mutex);
  if (active || stopping) {
    pthread_mutex_unlock(&registry_mutex);
    return -GPUI_BUSY;
  }
  if (next_host == INT_MAX) {
    pthread_mutex_unlock(&registry_mutex);
    return -GPUI_RESOURCE;
  }
  struct host *h = calloc(1, sizeof(*h));
  if (!h) {
    pthread_mutex_unlock(&registry_mutex);
    return -GPUI_RESOURCE;
  }
  h->owner = pthread_self();
  h->scale = 1;
  h->egl = EGL_NO_DISPLAY;
  h->context = EGL_NO_CONTEXT;
  h->egl_surface = EGL_NO_SURFACE;
  for (int i = 0; i < MAX_HEADLESS_WINDOWS; ++i)
    h->windows[i].egl_surface = EGL_NO_SURFACE;
  int s = prepare_gpu(h);
  if (s) {
    release_host(h);
    pthread_mutex_unlock(&registry_mutex);
    return -s;
  }
  h->token = next_host++;
  active = h;
  pthread_mutex_unlock(&registry_mutex);
  return h->token;
}

int32_t gpui_headless_egl_state(int32_t token) {
  struct host *h;
  return check(token, &h) ? 2 : h->state;
}

int32_t gpui_headless_egl_stop(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s == GPUI_STALE)
    return GPUI_OK;
  if (s)
    return s;
  h->state = 1;
  pthread_mutex_lock(&registry_mutex);
  active = NULL;
  stopping = 1;
  pthread_mutex_unlock(&registry_mutex);
  release_host(h);
  pthread_mutex_lock(&registry_mutex);
  stopping = 0;
  pthread_mutex_unlock(&registry_mutex);
  return GPUI_OK;
}

int32_t gpui_headless_egl_wake(int32_t token) {
  struct host *h;
  return check(token, &h);
}

int32_t gpui_headless_egl_exit(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  h->state = 1;
  return GPUI_OK;
}

int32_t gpui_headless_egl_create_v2(int32_t token, int32_t w, int32_t hh,
                                    const uint8_t *title, int32_t length,
                                    int32_t visible) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (h->state)
    return -GPUI_STOPPING;
  if (!valid_size(w, hh, 1) || !title_valid(title, length) ||
      (visible != 0 && visible != 1))
    return -GPUI_INVALID;
  if (next_window == INT_MAX)
    return -GPUI_RESOURCE;
  struct headless_window *slot = NULL;
  for (int i = 0; i < MAX_HEADLESS_WINDOWS; ++i) {
    if (!h->windows[i].id) {
      slot = &h->windows[i];
      break;
    }
  }
  if (!slot)
    return -GPUI_RESOURCE;
  s = prepare_gpu(h);
  if (s)
    return -s;
  EGLSurface surf = create_pbuffer(h, w, hh);
  if (surf == EGL_NO_SURFACE)
    return -GPUI_SURFACE_LOST;
  if (!eglMakeCurrent(h->egl, surf, surf, h->context)) {
    eglDestroySurface(h->egl, surf);
    return -GPUI_SURFACE_LOST;
  }
  s = create_programs(h);
  if (s) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, surf);
    return -s;
  }
  char *title_copy = malloc((size_t)length + 1);
  if (!title_copy) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, surf);
    return -GPUI_RESOURCE;
  }
  if (length)
    memcpy(title_copy, title, (size_t)length);
  title_copy[length] = 0;
  slot->id = next_window++;
  slot->width = w;
  slot->height = hh;
  slot->scale = 1;
  slot->configured = 1;
  slot->frame = 0;
  slot->visible = visible;
  slot->egl_surface = surf;
  slot->frame_pixels = NULL;
  slot->frame_width = 0;
  slot->frame_height = 0;
  slot->frame_scale = 0;
  slot->title = title_copy;
  select_window(h, slot);
  push_event(h, slot->id, w, hh, 1, 1, 0, 0, 0);
  return slot->id;
}

int32_t gpui_headless_egl_create(int32_t token, int32_t w, int32_t hh,
                                 const uint8_t *title, int32_t length) {
  return gpui_headless_egl_create_v2(token, w, hh, title, length, 1);
}

int32_t gpui_headless_egl_close(int32_t token, int32_t window) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  push_event(h, h->window, h->width, h->height, h->scale, 3, 0, 0, 0);
  return h->error;
}

int32_t gpui_headless_egl_destroy(int32_t token, int32_t window) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  struct headless_window *w = find_window(h, window);
  if (!w) {
    if (window > 0 && window < next_window)
      return GPUI_OK;
    return GPUI_STALE;
  }
  push_event(h, w->id, w->width, w->height, w->scale, 4, 0, 0, 0);
  release_window_slot(h, w);
  return h->error;
}

int32_t gpui_headless_egl_title(int32_t token, int32_t window,
                                const uint8_t *title, int32_t length) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!title_valid(title, length))
    return GPUI_INVALID;
  char *copy = malloc((size_t)length + 1);
  if (!copy)
    return GPUI_RESOURCE;
  if (length)
    memcpy(copy, title, (size_t)length);
  copy[length] = 0;
  free(h->active_win->title);
  h->active_win->title = copy;
  return GPUI_OK;
}

int32_t gpui_headless_egl_set_visible(int32_t token, int32_t window,
                                      int32_t visible) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (visible != 0 && visible != 1)
    return GPUI_INVALID;
  if (h->active_win->visible == visible)
    return GPUI_OK;
  h->active_win->visible = visible;
  push_event(h, h->window, h->width, h->height, h->scale, 14, visible, 0, 0);
  return h->error;
}

int32_t gpui_headless_egl_size(int32_t token, int32_t window, int32_t w,
                               int32_t hh) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!valid_size(w, hh, 1))
    return GPUI_INVALID;
  struct headless_window *win = h->active_win;
  if (win->width == w && win->height == hh)
    return GPUI_OK;
  EGLSurface new_surf = create_pbuffer(h, w, hh);
  if (new_surf == EGL_NO_SURFACE)
    return GPUI_SURFACE_LOST;
  eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  if (win->egl_surface != EGL_NO_SURFACE)
    eglDestroySurface(h->egl, win->egl_surface);
  win->egl_surface = new_surf;
  win->width = w;
  win->height = hh;
  h->egl_surface = new_surf;
  h->width = w;
  h->height = hh;
  push_event(h, win->id, w, hh, win->scale, 1, 0, 0, 0);
  return GPUI_OK;
}

int32_t gpui_headless_egl_metrics(int32_t token, int32_t window, double *out) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!out)
    return GPUI_INVALID;
  out[0] = h->width;
  out[1] = h->height;
  out[2] = h->scale;
  return GPUI_OK;
}

int32_t gpui_headless_egl_dispatch(int32_t token, int32_t timeout) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (timeout < 0 || timeout > 60000)
    return GPUI_INVALID;
  return h->error;
}

int32_t gpui_headless_egl_next(int32_t token, double *out) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (!out)
    return -GPUI_INVALID;
  if (!h->count)
    return 0;
  memcpy(out, h->queue[h->read], sizeof(h->queue[0]));
  h->read = (h->read + 1) % QUEUE_CAPACITY;
  --h->count;
  return 1;
}

static int submit_frame(struct host *h) {
  glFinish();
  push_event(h, h->window, h->width, h->height, h->scale, 5, 0, 0, 0);
  return h->error;
}

#define GPUI_RENDER_EXPORT(name) gpui_headless_egl_##name
#include "../platform/linux_renderer/frame.inc.c"
#undef GPUI_RENDER_EXPORT

int32_t gpui_headless_egl_recover(int32_t token, int32_t window) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (h->state)
    return GPUI_STOPPING;
  struct headless_window *win = h->active_win;
  int w = win->width, hh = win->height;
  if (h->egl != EGL_NO_DISPLAY && win->egl_surface != EGL_NO_SURFACE) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, win->egl_surface);
    win->egl_surface = EGL_NO_SURFACE;
    h->egl_surface = EGL_NO_SURFACE;
  }
  s = prepare_gpu(h);
  if (s)
    return s;
  EGLSurface surf = create_pbuffer(h, w, hh);
  if (surf == EGL_NO_SURFACE)
    return GPUI_SURFACE_LOST;
  if (!eglMakeCurrent(h->egl, surf, surf, h->context)) {
    eglDestroySurface(h->egl, surf);
    return GPUI_SURFACE_LOST;
  }
  s = create_programs(h);
  if (s) {
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, surf);
    return s;
  }
  win->egl_surface = surf;
  h->egl_surface = surf;
  return GPUI_OK;
}

int32_t gpui_headless_egl_capability(int32_t token, int32_t capability) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  UNUSED(capability);
  return GPUI_UNSUPPORTED;
}
