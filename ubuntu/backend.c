#define _POSIX_C_SOURCE 200809L
#include "backend.h"
#if defined(__linux__) && defined(__has_include)
#if __has_include(<wayland-client.h>) && __has_include(<wayland-cursor.h>) && \
    __has_include(<wayland-egl.h>) && __has_include(<EGL/egl.h>) && \
    __has_include(<GLES2/gl2.h>) && __has_include(<xkbcommon/xkbcommon.h>) && \
    __has_include(<xkbcommon/xkbcommon-compose.h>)
#define GPUI_UBUNTU_HAVE_WAYLAND 1
#endif
#endif

#ifndef GPUI_UBUNTU_HAVE_WAYLAND
#define GPUI_UBUNTU_UNUSED(x) (void)(x)
int32_t gpui_start(int32_t abi) {
  GPUI_UBUNTU_UNUSED(abi);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_stop(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return GPUI_STALE;
}
int32_t gpui_wake(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_exit(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_state(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return 2;
}
int32_t gpui_owner_thread_check(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return GPUI_STALE;
}
int32_t gpui_create(int32_t host, int32_t width, int32_t height,
                    const uint8_t *title, int32_t length) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  GPUI_UBUNTU_UNUSED(title);
  GPUI_UBUNTU_UNUSED(length);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_create_v2(int32_t host, int32_t width, int32_t height,
                       const uint8_t *title, int32_t length, int32_t visible) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  GPUI_UBUNTU_UNUSED(title);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(visible);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_set_visible(int32_t host, int32_t window, int32_t visible) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(visible);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_close(int32_t host, int32_t window) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_destroy(int32_t host, int32_t window) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_title(int32_t host, int32_t window, const uint8_t *title,
                   int32_t length) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(title);
  GPUI_UBUNTU_UNUSED(length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_size(int32_t host, int32_t window, int32_t width, int32_t height) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_metrics(int32_t host, int32_t window, double *metrics) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(metrics);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_output_snapshot_v1(int32_t abi, int32_t host, double *records,
                                int32_t capacity) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(records);
  GPUI_UBUNTU_UNUSED(capacity);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_dispatch(int32_t host, int32_t timeout_ms) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(timeout_ms);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_next(int32_t host, double *event) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(event);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_next_v2(int32_t abi, int32_t host, double *event,
                     int32_t event_capacity, uint8_t *text,
                     int32_t text_capacity) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(event);
  GPUI_UBUNTU_UNUSED(event_capacity);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_capacity);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_direct_keyboard_text_mode(int32_t host, int32_t window,
                                       int32_t enabled) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(enabled);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_direct_keyboard_text_epoch(int32_t host, int32_t window) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_direct_keyboard_text_active(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_text_composition_mode(int32_t host, int32_t window,
                                   int32_t enabled) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(enabled);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_text_composition_caret(int32_t host, int32_t window, int32_t x,
                                    int32_t y, int32_t width, int32_t height) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(x);
  GPUI_UBUNTU_UNUSED(y);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_text_composition_finish(int32_t host, int32_t window,
                                     int32_t commit) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(commit);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_text_composition_active(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_test_post_composition(int32_t host, int32_t window, int32_t kind,
                                   const uint8_t *text, int32_t length,
                                   int32_t cursor_utf16) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(kind);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(cursor_utf16);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_text_session_begin(int32_t host, int32_t window,
                                const uint8_t *text, int32_t length,
                                int32_t cursor, int32_t anchor, int32_t x,
                                int32_t y, int32_t width, int32_t height) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(cursor);
  GPUI_UBUNTU_UNUSED(anchor);
  GPUI_UBUNTU_UNUSED(x);
  GPUI_UBUNTU_UNUSED(y);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_text_session_update(int32_t host, int32_t window, int32_t epoch,
                                 const uint8_t *text, int32_t length,
                                 int32_t cursor, int32_t anchor, int32_t x,
                                 int32_t y, int32_t width, int32_t height,
                                 int32_t external_edit) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(epoch);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(cursor);
  GPUI_UBUNTU_UNUSED(anchor);
  GPUI_UBUNTU_UNUSED(x);
  GPUI_UBUNTU_UNUSED(y);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  GPUI_UBUNTU_UNUSED(external_edit);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_text_session_cancel(int32_t host, int32_t window, int32_t epoch) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(epoch);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_text_session_end(int32_t host, int32_t window, int32_t epoch) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(epoch);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_text_session_panel(int32_t host, int32_t window, int32_t epoch,
                                int32_t visible) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(epoch);
  GPUI_UBUNTU_UNUSED(visible);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_next_editor(int32_t abi, int32_t host, double *event,
                         int32_t event_capacity, uint8_t *text,
                         int32_t text_capacity) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(event);
  GPUI_UBUNTU_UNUSED(event_capacity);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_capacity);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_present(int32_t host, int32_t window, const double *data,
                     int32_t length) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_v2(int32_t abi, int32_t host, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_v3(int32_t abi, int32_t host, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_v4(int32_t abi, int32_t host, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_v5(int32_t abi, int32_t host, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_v6(int32_t abi, int32_t host, int32_t window,
                        const double *data, int32_t length,
                        const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_present_capture_v6(int32_t abi, int32_t host, int32_t window,
                                const double *data, int32_t length,
                                const uint8_t *text, int32_t text_length) {
  GPUI_UBUNTU_UNUSED(abi);
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(data);
  GPUI_UBUNTU_UNUSED(length);
  GPUI_UBUNTU_UNUSED(text);
  GPUI_UBUNTU_UNUSED(text_length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_upload_image_v1(int32_t host, int32_t resource_id_lo,
                             int32_t resource_id_hi, int32_t frame_index,
                             int32_t width, int32_t height,
                             const uint8_t *rgba, int32_t length) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(resource_id_lo);
  GPUI_UBUNTU_UNUSED(resource_id_hi);
  GPUI_UBUNTU_UNUSED(frame_index);
  GPUI_UBUNTU_UNUSED(width);
  GPUI_UBUNTU_UNUSED(height);
  GPUI_UBUNTU_UNUSED(rgba);
  GPUI_UBUNTU_UNUSED(length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_release_image_v1(int32_t host, int32_t resource_id_lo,
                              int32_t resource_id_hi) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(resource_id_lo);
  GPUI_UBUNTU_UNUSED(resource_id_hi);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_capture_frame_metrics_v1(int32_t host, int32_t window,
                                      double *output) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(output);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_capture_frame_copy_v1(int32_t host, int32_t window,
                                   uint8_t *output, int32_t capacity) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(output);
  GPUI_UBUNTU_UNUSED(capacity);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_test_frame_metrics_v1(int32_t host, int32_t window,
                                   double *output) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(output);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_test_frame_copy_v1(int32_t host, int32_t window,
                                uint8_t *output, int32_t capacity) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  GPUI_UBUNTU_UNUSED(output);
  GPUI_UBUNTU_UNUSED(capacity);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_recover(int32_t host, int32_t window) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(window);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_capability(int32_t host, int32_t capability) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(capability);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_read_clipboard(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_clipboard_length(int32_t host) {
  GPUI_UBUNTU_UNUSED(host);
  return -GPUI_UNSUPPORTED;
}
int32_t gpui_clipboard_copy(int32_t host, uint8_t *bytes, int32_t capacity) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(bytes);
  GPUI_UBUNTU_UNUSED(capacity);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_write_clipboard(int32_t host, const uint8_t *bytes,
                             int32_t length) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(bytes);
  GPUI_UBUNTU_UNUSED(length);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_set_cursor(int32_t host, int32_t cursor) {
  GPUI_UBUNTU_UNUSED(host);
  GPUI_UBUNTU_UNUSED(cursor);
  return GPUI_UNSUPPORTED;
}
#else
#include "../platform/linux_text/linux_text.h"
#include "xdg-shell-client-protocol.h"
#include "text-input-v1-client-protocol.h"
#include "ime_transport.h"
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <math.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <wayland-cursor.h>
#include <wayland-egl.h>
#include <xkbcommon/xkbcommon.h>
#include <xkbcommon/xkbcommon-compose.h>

#define QUEUE_CAPACITY 1024
#define MAX_WL_WINDOWS 32
#define OUTPUT_CAPACITY GPUI_OUTPUT_CAPACITY
#define CLIPBOARD_LIMIT (16 * 1024 * 1024)
#define CLIPBOARD_TIMEOUT_MS 3000
#define SOURCE_TRANSFER_CAPACITY 8
#define UNUSED(x) (void)(x)
struct host;
struct clipboard_source {
  struct host *host;
  struct wl_data_source *proxy;
  uint8_t *bytes;
  size_t length, transfers;
  int cancelled;
  struct clipboard_source *next;
};
struct source_transfer {
  struct clipboard_source *source;
  int fd;
  size_t offset;
};
struct output_metadata {
  int32_t x, y, physical_width, physical_height, subpixel, transform;
  int32_t geometry_valid;
  uint32_t mode_flags;
  int32_t mode_width, mode_height, mode_refresh;
  int32_t scale;
};
struct output {
  struct wl_output *proxy;
  uint32_t name;
  struct output_metadata committed, pending;
  int entered, ready;
};
struct direct_event_meta {
  int epoch, direct_origin, text_length, revoked, composition_epoch;
  uint8_t text[GPUI_DIRECT_TEXT_MAX_BYTES + 1];
};
struct key_repeat {
  int armed, epoch, modifiers, text_length;
  uint32_t key, scalar;
  xkb_keysym_t symbol;
  int64_t deadline, last_time;
  uint8_t text[GPUI_DIRECT_TEXT_MAX_BYTES];
};
struct direct_key_state {
  int epoch, direct_origin, swallowed, pressed;
};
enum input_serial_origin {
  INPUT_SERIAL_NONE,
  INPUT_SERIAL_POINTER,
  INPUT_SERIAL_KEYBOARD
};
struct wl_window {
  int id;
  struct wl_surface *surface;
  struct xdg_surface *xdg;
  struct xdg_toplevel *toplevel;
  struct wl_callback *frame;
  struct wl_egl_window *egl_window;
  EGLSurface egl_surface;
  int width, height, pending_width, pending_height, scale, configured;
  int visible;
  char *title;
  uint8_t *frame_pixels;
  int frame_width, frame_height, frame_scale;
  double px, py;
  int output_entered[OUTPUT_CAPACITY];
};
struct host {
  int token, window, state, wake_fd, error;
  pthread_t owner;
  struct wl_display *display;
  struct wl_registry *registry;
  struct wl_compositor *compositor;
  struct xdg_wm_base *shell;
  struct wl_shm *shm;
  struct wl_data_device_manager *data_manager;
  struct wl_data_device *data_device;
  struct wl_data_offer *selection_offer, *pending_offer;
  uint32_t compositor_name, shell_name, shm_name, data_manager_name;
  uint32_t seat_name, seat_version;
  struct wl_seat *seat;
  struct wl_pointer *pointer;
  struct wl_keyboard *keyboard;
  uint32_t pointer_serial, input_serial;
  int input_serial_window;
  enum input_serial_origin input_serial_origin;
  int pointer_inside, pointer_focus_current, keyboard_focus_current;
  int pointer_focus_window, keyboard_focus_window;
  struct wl_cursor_theme *cursor_theme;
  struct wl_cursor *cursors[3];
  struct wl_surface *cursor_surface;
  int cursor_kind, cursor_scale;
  int clipboard_has_utf8, clipboard_has_plain;
  int pending_has_utf8, pending_has_plain;
  uint8_t *clipboard_result;
  size_t clipboard_result_length;
  struct clipboard_source *sources;
  struct source_transfer transfers[SOURCE_TRANSFER_CAPACITY];
  struct xkb_context *xkb;
  struct xkb_keymap *keymap;
  struct xkb_state *keys;
  struct xkb_compose_table *compose_table;
  struct xkb_compose_state *compose;
  int compose_attempted, direct_keymap_valid;
  int direct_enabled, direct_epoch, direct_exhausted, direct_ever_enabled;
  int repeat_rate, repeat_delay;
  struct key_repeat repeat;
  struct output outputs[OUTPUT_CAPACITY];
  struct wl_window windows[MAX_WL_WINDOWS];
  struct wl_window *active_win;
  struct wl_surface *surface;
  struct xdg_surface *xdg;
  struct xdg_toplevel *toplevel;
  struct wl_callback *frame;
  struct wl_egl_window *egl_window;
  EGLDisplay egl;
  EGLContext context;
  EGLSurface egl_surface;
  EGLConfig config;
  GLuint program, mask_program, rounded_program, image_program;
  GLint color_uniform, mask_color_uniform, mask_sampler_uniform;
  GLint rounded_color_uniform, rounded_size_uniform, rounded_shape_uniform;
  GLint image_opacity_uniform, image_sampler_uniform;
  struct gpui_host_image images[GPUI_MAX_HOST_IMAGES];
  int width, height, pending_width, pending_height, scale, configured, seq;
  uint8_t *frame_pixels;
  int frame_width, frame_height, frame_scale;
  double px, py;
  int modifiers;
  double queue[QUEUE_CAPACITY][10];
  struct direct_event_meta direct_queue[QUEUE_CAPACITY];
  struct direct_key_state direct_keys[GPUI_DIRECT_KEY_CAPACITY];
  int read, count;
  struct ime_state ime;
  struct ime_payload *ime_queue[QUEUE_CAPACITY];
  size_t ime_queue_bytes;
};
static struct host *active;
static pthread_mutex_t registry_mutex = PTHREAD_MUTEX_INITIALIZER;
static int next_host = 1;
static int next_window = 1;
static void flush_transfers(struct host *h);
static void collect_source(struct clipboard_source *source);
static void ime_invalidate(struct host *h, int emit_leave, int deactivate);
static void ime_drop_proxy(struct host *h);
static void ime_free_slot(struct host *h, int slot);
static int native_e2e_enabled(void) {
  const char *value = getenv("GPUI_NATIVE_E2E");
  return value && strcmp(value, "1") == 0;
}
static void ime_raw_keyboard_key(struct host *h, uint32_t state,
                                  xkb_keysym_t symbol);
static void remember_input_serial(struct host *h, uint32_t serial,
                                  enum input_serial_origin origin) {
  int focused = origin == INPUT_SERIAL_POINTER
                    ? h->pointer_focus_current
                    : (origin == INPUT_SERIAL_KEYBOARD
                           ? h->keyboard_focus_current
                           : 0);
  if (!serial || !focused || !h->seat_name)
    return;
  h->input_serial = serial;
  h->input_serial_window = h->window;
  h->input_serial_origin = origin;
}
static void invalidate_input_serial(struct host *h,
                                    enum input_serial_origin origin) {
  if (origin == INPUT_SERIAL_NONE || h->input_serial_origin == origin) {
    h->input_serial = 0;
    h->input_serial_window = 0;
    h->input_serial_origin = INPUT_SERIAL_NONE;
  }
}
static int has_input_serial(const struct host *h) {
  return h->seat_name && h->window && h->input_serial &&
         h->input_serial_window == h->window &&
         ((h->input_serial_origin == INPUT_SERIAL_POINTER &&
           h->pointer_focus_current) ||
          (h->input_serial_origin == INPUT_SERIAL_KEYBOARD &&
           h->keyboard_focus_current));
}
static int valid_size(int w, int h, int scale) {
  return w > 0 && h > 0 && scale > 0 && w <= 16384 / scale &&
         h <= 16384 / scale;
}
static int check(int token, struct host **out) {
  /* Wrong-thread callers never acquire a native object that can be torn down.
   * The UI owner serializes operations; this lock only protects registry reads
   * from simultaneous startup/stop attempts on other threads. */
  pthread_mutex_lock(&registry_mutex);
  int status = GPUI_OK;
  if (!active || active->token != token)
    status = GPUI_STALE;
  else if (!pthread_equal(active->owner, pthread_self()))
    status = GPUI_WRONG_THREAD;
  else
    *out = active;
  pthread_mutex_unlock(&registry_mutex);
  return status;
}
int32_t gpui_owner_thread_check(int32_t token) {
  struct host *h;
  return check(token, &h);
}
static void sync_active_to_window(struct host *h) {
  struct wl_window *w = h->active_win;
  if (!w)
    return;
  w->id = h->window;
  w->surface = h->surface;
  w->xdg = h->xdg;
  w->toplevel = h->toplevel;
  w->frame = h->frame;
  w->egl_window = h->egl_window;
  w->egl_surface = h->egl_surface;
  w->width = h->width;
  w->height = h->height;
  w->pending_width = h->pending_width;
  w->pending_height = h->pending_height;
  w->scale = h->scale;
  w->configured = h->configured;
  w->frame_pixels = h->frame_pixels;
  w->frame_width = h->frame_width;
  w->frame_height = h->frame_height;
  w->frame_scale = h->frame_scale;
  w->px = h->px;
  w->py = h->py;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    w->output_entered[i] = h->outputs[i].entered;
}
static void clear_active_window_fields(struct host *h) {
  h->window = 0;
  h->surface = NULL;
  h->xdg = NULL;
  h->toplevel = NULL;
  h->frame = NULL;
  h->egl_window = NULL;
  h->egl_surface = EGL_NO_SURFACE;
  h->width = h->height = 0;
  h->pending_width = h->pending_height = 0;
  h->scale = 1;
  h->configured = 0;
  h->frame_pixels = NULL;
  h->frame_width = h->frame_height = h->frame_scale = 0;
  h->px = h->py = 0;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    h->outputs[i].entered = 0;
}
static int select_window(struct host *h, struct wl_window *w) {
  if (h->active_win == w) {
    if (w && h->egl != EGL_NO_DISPLAY && h->context != EGL_NO_CONTEXT &&
        h->egl_surface != EGL_NO_SURFACE &&
        eglGetCurrentSurface(EGL_DRAW) != h->egl_surface) {
      if (!eglMakeCurrent(h->egl, h->egl_surface, h->egl_surface, h->context))
        return eglGetError() == EGL_CONTEXT_LOST ? GPUI_DEVICE_LOST
                                                 : GPUI_SURFACE_LOST;
    }
    return GPUI_OK;
  }
  sync_active_to_window(h);
  h->active_win = w;
  if (!w) {
    clear_active_window_fields(h);
    return GPUI_OK;
  }
  h->window = w->id;
  h->surface = w->surface;
  h->xdg = w->xdg;
  h->toplevel = w->toplevel;
  h->frame = w->frame;
  h->egl_window = w->egl_window;
  h->egl_surface = w->egl_surface;
  h->width = w->width;
  h->height = w->height;
  h->pending_width = w->pending_width;
  h->pending_height = w->pending_height;
  h->scale = w->scale > 0 ? w->scale : 1;
  h->configured = w->configured;
  h->frame_pixels = w->frame_pixels;
  h->frame_width = w->frame_width;
  h->frame_height = w->frame_height;
  h->frame_scale = w->frame_scale;
  h->px = w->px;
  h->py = w->py;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    h->outputs[i].entered = w->output_entered[i];
  if (h->egl != EGL_NO_DISPLAY && h->context != EGL_NO_CONTEXT &&
      h->egl_surface != EGL_NO_SURFACE &&
      eglGetCurrentSurface(EGL_DRAW) != h->egl_surface) {
    if (!eglMakeCurrent(h->egl, h->egl_surface, h->egl_surface, h->context))
      return eglGetError() == EGL_CONTEXT_LOST ? GPUI_DEVICE_LOST
                                               : GPUI_SURFACE_LOST;
  }
  return GPUI_OK;
}
static struct wl_window *find_window_by_id(struct host *h, int id) {
  if (id <= 0)
    return NULL;
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].id == id)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *find_window_by_surface(struct host *h,
                                                struct wl_surface *surface) {
  if (!surface)
    return NULL;
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].surface == surface)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *find_window_by_xdg(struct host *h,
                                            struct xdg_surface *xdg) {
  if (!xdg)
    return NULL;
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].xdg == xdg)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *find_window_by_toplevel(struct host *h,
                                                 struct xdg_toplevel *tl) {
  if (!tl)
    return NULL;
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].toplevel == tl)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *find_window_by_frame(struct host *h,
                                              struct wl_callback *frame) {
  if (!frame)
    return NULL;
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].frame == frame)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *alloc_window_slot(struct host *h) {
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (!h->windows[i].id && !h->windows[i].surface)
      return &h->windows[i];
  return NULL;
}
static struct wl_window *any_live_window(struct host *h) {
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    if (h->windows[i].id)
      return &h->windows[i];
  return NULL;
}
static int window_check(int token, int window, struct host **out) {
  int s = check(token, out);
  if (s)
    return s;
  struct host *h = *out;
  if (window <= 0)
    return GPUI_STALE;
  struct wl_window *w = find_window_by_id(h, window);
  if (w)
    return select_window(h, w);
  return h->window && h->window == window ? GPUI_OK : GPUI_STALE;
}
static void cancel_key_repeat(struct host *h) {
  memset(&h->repeat, 0, sizeof(h->repeat));
}
static int input_failure(struct host *h, int status) {
  cancel_key_repeat(h);
  h->error = status;
  return status;
}
static int64_t monotonic_milliseconds(void) {
  struct timespec now;
  if (clock_gettime(CLOCK_MONOTONIC, &now) != 0 || now.tv_sec < 0 ||
      now.tv_nsec < 0 || now.tv_nsec >= 1000000000 ||
      (uint64_t)now.tv_sec >
          (uint64_t)(INT64_MAX - now.tv_nsec / 1000000) / 1000)
    return -1;
  return (int64_t)now.tv_sec * 1000 + now.tv_nsec / 1000000;
}
static void event(struct host *h, int kind, double detail, double x, double y) {
  if (!h->window)
    return;
  if (h->count == QUEUE_CAPACITY || h->seq == INT_MAX) {
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  int slot = (h->read + h->count++) % QUEUE_CAPACITY;
  double *e = h->queue[slot];
  ime_free_slot(h, slot);
  memset(&h->direct_queue[slot], 0, sizeof(h->direct_queue[slot]));
  e[0] = kind;
  e[1] = h->window;
  e[2] = ++h->seq;
  e[3] = h->scale;
  e[4] = h->width;
  e[5] = h->height;
  e[6] = x;
  e[7] = y;
  e[8] = detail;
  e[9] = h->modifiers;
}
static void reset_compose(struct host *h) {
  if (h->compose)
    xkb_compose_state_reset(h->compose);
}
/* A target generation is never reused, including on resource exhaustion. */
static int advance_direct_epoch(struct host *h) {
  cancel_key_repeat(h);
  reset_compose(h);
  if (h->direct_exhausted || h->direct_epoch == INT_MAX) {
    h->direct_exhausted = 1;
    h->direct_enabled = 0;
    return GPUI_RESOURCE;
  }
  ++h->direct_epoch;
  return GPUI_OK;
}
static void reset_direct_text(struct host *h, int disable, int clear_device) {
  /* The same physical keyboard's consumed releases survive focus/keymap
   * resets. Removing that keyboard excludes old callbacks before clearing. */
  if (clear_device)
    memset(h->direct_keys, 0, sizeof(h->direct_keys));
  if (disable)
    h->direct_enabled = 0;
  (void)advance_direct_epoch(h);
}
static void quiesce_host(struct host *h) {
  ime_invalidate(h, 1, 1);
  cancel_key_repeat(h);
  /* All transitions out of Running revoke the editor target exactly once.
   * Repeated exit/error handling must not consume more generations. */
  if (h->state == 0 || h->direct_enabled)
    reset_direct_text(h, 1, 0);
  h->state = 1;
}
static void release_compose(struct host *h) {
  xkb_compose_state_unref(h->compose);
  xkb_compose_table_unref(h->compose_table);
  h->compose = NULL;
  h->compose_table = NULL;
  h->compose_attempted = 0;
}
static int require_direct_keyboard(struct host *h) {
  if (h->direct_exhausted)
    return GPUI_RESOURCE;
  if (h->state != 0)
    return GPUI_STOPPING;
  if (!h->seat_name || !h->keyboard || !h->direct_keymap_valid ||
      !h->keymap || !h->keys || !h->xkb ||
      xkb_keymap_max_keycode(h->keymap) >= GPUI_DIRECT_KEY_CAPACITY + 8)
    return GPUI_UNSUPPORTED;
  if (!h->compose_table && !h->compose_attempted) {
    const char *locale = getenv("LC_ALL");
    if (!locale || !*locale)
      locale = getenv("LC_CTYPE");
    if (!locale || !*locale)
      locale = getenv("LANG");
    if (!locale || !*locale)
      locale = "C";
    h->compose_attempted = 1;
    h->compose_table = xkb_compose_table_new_from_locale(
        h->xkb, locale, XKB_COMPOSE_COMPILE_NO_FLAGS);
  }
  if (!h->compose_table)
    return GPUI_UNSUPPORTED;
  if (!h->compose) {
    h->compose = xkb_compose_state_new(h->compose_table,
                                      XKB_COMPOSE_STATE_NO_FLAGS);
    if (!h->compose)
      return GPUI_RESOURCE;
  }
  return GPUI_OK;
}
#include "../platform/linux_renderer/utf8.inc.c"
static void direct_key_record(struct host *h, int kind, xkb_keysym_t sym,
                               uint32_t scalar, int epoch, int origin, int repeat) {
  int slot = (h->read + h->count) % QUEUE_CAPACITY;
  int prior = h->count;
  event(h, kind, sym, scalar, repeat);
  if (h->count != prior) {
    h->direct_queue[slot].epoch = epoch;
    h->direct_queue[slot].direct_origin = origin;
  }
}
static void direct_text_record(struct host *h, const uint8_t *text, int length) {
  int slot = (h->read + h->count) % QUEUE_CAPACITY;
  int prior = h->count;
  event(h, 13, length, 0, 0);
  if (h->count != prior) {
    struct direct_event_meta *meta = &h->direct_queue[slot];
    meta->epoch = h->direct_epoch;
    meta->direct_origin = 1;
    meta->text_length = length;
    memcpy(meta->text, text, (size_t)length);
    meta->text[length] = 0;
  }
}
/* Match the bounded portable key decoder, so a repeat never introduces an
 * undecodable key. This is representation admission, not shortcut policy. */
static int repeat_symbol_supported(xkb_keysym_t symbol, uint32_t scalar) {
  switch (symbol) {
  case XKB_KEY_Return: case XKB_KEY_Escape: case XKB_KEY_BackSpace:
  case XKB_KEY_Delete: case XKB_KEY_Tab: case XKB_KEY_ISO_Left_Tab:
  case XKB_KEY_space: case XKB_KEY_Left: case XKB_KEY_Up:
  case XKB_KEY_Right: case XKB_KEY_Down: case XKB_KEY_Home:
  case XKB_KEY_End: case XKB_KEY_Page_Up: case XKB_KEY_Page_Down:
    return 1;
  default:
    return scalar >= 32 && scalar <= 0x10ffff &&
           !(scalar >= 0xd800 && scalar <= 0xdfff);
  }
}
static void arm_key_repeat(struct host *h, uint32_t key, xkb_keysym_t symbol,
                           uint32_t scalar, const uint8_t *text, int length) {
  if (h->error || h->seat_version < 4 || h->repeat_rate <= 0 ||
      !xkb_keymap_key_repeats(h->keymap, key + 8) ||
      !repeat_symbol_supported(symbol, scalar))
    return;
  int64_t now = monotonic_milliseconds();
  if (now < 0) {
    (void)input_failure(h, GPUI_NATIVE);
    return;
  }
  if (now > INT64_MAX - h->repeat_delay) {
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  h->repeat.armed = 1;
  h->repeat.key = key;
  h->repeat.epoch = h->direct_epoch;
  h->repeat.modifiers = h->modifiers;
  h->repeat.symbol = symbol;
  h->repeat.scalar = scalar;
  h->repeat.text_length = length;
  h->repeat.last_time = now;
  h->repeat.deadline = now + h->repeat_delay;
  if (length)
    memcpy(h->repeat.text, text, (size_t)length);
}
static int key_repeat_current(struct host *h) {
  struct key_repeat *repeat = &h->repeat;
  if (!repeat->armed)
    return 0;
  if (h->error || h->state || !h->window || !h->seat_name ||
      h->seat_version < 4 || !h->keyboard || !h->direct_keymap_valid ||
      !h->keymap || !h->keys ||
      !h->keyboard_focus_current || !h->direct_enabled ||
      h->ime.requested || h->ime.phase != IME_INACTIVE ||
      h->direct_exhausted || h->repeat_rate <= 0 ||
      repeat->epoch != h->direct_epoch ||
      repeat->modifiers != h->modifiers ||
      repeat->key >= GPUI_DIRECT_KEY_CAPACITY ||
      !h->direct_keys[repeat->key].pressed ||
      h->direct_keys[repeat->key].epoch != repeat->epoch ||
      !h->direct_keys[repeat->key].direct_origin ||
      h->direct_keys[repeat->key].swallowed || !h->compose ||
      xkb_compose_state_get_status(h->compose) != XKB_COMPOSE_NOTHING) {
    cancel_key_repeat(h);
    return 0;
  }
  return 1;
}
static int key_repeat_time(struct host *h, int64_t *out) {
  int64_t now = monotonic_milliseconds();
  if (now < 0 || now < h->repeat.last_time)
    return input_failure(h, GPUI_NATIVE);
  h->repeat.last_time = now;
  *out = now;
  return GPUI_OK;
}
static int key_repeat_wait(struct host *h, int timeout) {
  if (h->count || h->state)
    return 0;
  if (!key_repeat_current(h))
    return timeout;
  int64_t now;
  int status = key_repeat_time(h, &now);
  if (status)
    return -status;
  int64_t remaining = h->repeat.deadline > now
                          ? h->repeat.deadline - now : 0;
  return remaining < timeout ? (int)remaining : timeout;
}
static int service_key_repeat(struct host *h) {
  if (!key_repeat_current(h))
    return GPUI_OK;
  int64_t now;
  int status = key_repeat_time(h, &now);
  if (status)
    return status;
  if (now < h->repeat.deadline)
    return GPUI_OK;
  /* Millisecond resolution saturates high rates at one millisecond. Missed
   * deadlines are discarded, including ticks skipped for queued input. */
  int interval = 1 + 999 / h->repeat_rate;
  if (now > INT64_MAX - interval)
    return input_failure(h, GPUI_RESOURCE);
  h->repeat.deadline = now + interval;
  if (h->count)
    return GPUI_OK;
  struct key_repeat *repeat = &h->repeat;
  int length = repeat->text_length;
  if (length < 0 || length > GPUI_DIRECT_TEXT_MAX_BYTES ||
      !direct_utf8_valid(repeat->text, length))
    return input_failure(h, GPUI_INVALID);
  int records = 1 + (length > 0);
  if (records > QUEUE_CAPACITY - h->count || records > INT_MAX - h->seq)
    return input_failure(h, GPUI_RESOURCE);
  direct_key_record(h, 11, repeat->symbol, repeat->scalar, repeat->epoch, 1, 1);
  if (length)
    direct_text_record(h, repeat->text, length);
  return h->error;
}
static void direct_keyboard_key(struct host *h, uint32_t key, uint32_t state,
                                 xkb_keysym_t sym) {
  if (h->ime.exhausted && h->ime.ever_enabled) {
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  /* IME owns text exclusively. Preserve raw command keysyms when the
   * compositor sends wl_keyboard events (e.g. before an IME keyboard grab).
   * A leave fence excludes old-target keys; no scalar/text is derived. */
  if (h->ime.composition_enabled || h->ime.requested || h->ime.phase != IME_INACTIVE) {
    cancel_key_repeat(h);
    if (h->ime.composition_enabled && key < GPUI_DIRECT_KEY_CAPACITY) {
      if (state == WL_KEYBOARD_KEY_STATE_PRESSED) {
        if (!h->ime.composition_raw_symbols[key] ||
            h->ime.composition_raw_epochs[key] != h->ime.epoch) {
          h->ime.composition_raw_symbols[key] = sym;
          h->ime.composition_raw_epochs[key] = h->ime.epoch;
        }
      } else if (state == WL_KEYBOARD_KEY_STATE_RELEASED) {
        /* XKB resolves a release using current modifiers, which may no
         * longer match the symbol whose press owns the composition slot. */
        if (h->ime.composition_raw_symbols[key])
          sym = h->ime.composition_raw_symbols[key];
        h->ime.composition_raw_symbols[key] = 0;
      }
    }
    ime_raw_keyboard_key(h, state, sym);
    return;
  }
  struct direct_key_state *pressed = key < GPUI_DIRECT_KEY_CAPACITY
                                         ? &h->direct_keys[key]
                                         : NULL;
  uint32_t scalar = xkb_keysym_to_utf32(sym);
  if (state == WL_KEYBOARD_KEY_STATE_PRESSED ||
      (state == WL_KEYBOARD_KEY_STATE_RELEASED && h->repeat.armed &&
       h->repeat.key == key))
    cancel_key_repeat(h);
  if ((h->state != 0 && (h->direct_ever_enabled || h->ime.ever_enabled)) ||
      (h->error && h->ime.ever_enabled)) {
    if (pressed && state == WL_KEYBOARD_KEY_STATE_RELEASED)
      memset(pressed, 0, sizeof(*pressed));
    return;
  }
  if (h->direct_exhausted && h->direct_ever_enabled) {
    if (pressed && state == WL_KEYBOARD_KEY_STATE_RELEASED)
      memset(pressed, 0, sizeof(*pressed));
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  if (state == WL_KEYBOARD_KEY_STATE_RELEASED) {
    int epoch = pressed && pressed->pressed ? pressed->epoch : 0;
    int origin = pressed && pressed->pressed ? pressed->direct_origin : 0;
    int swallowed = pressed && pressed->swallowed;
    if (pressed)
      memset(pressed, 0, sizeof(*pressed));
    if (!swallowed)
      direct_key_record(h, 12, sym, scalar, epoch, origin, 0);
    return;
  }
  if (pressed) {
    pressed->pressed = 1;
    pressed->epoch = h->direct_epoch;
    pressed->direct_origin = h->direct_enabled;
    pressed->swallowed = 0;
  }
  if (!h->direct_enabled) {
    direct_key_record(h, 11, sym, scalar, h->direct_epoch, 0, 0);
    return;
  }
  if (!h->keyboard_focus_current)
    return;
  if (!pressed || state != WL_KEYBOARD_KEY_STATE_PRESSED) {
    (void)input_failure(h, GPUI_INVALID);
    return;
  }
  int admission = require_direct_keyboard(h);
  if (admission != GPUI_OK) {
    (void)input_failure(h, admission);
    return;
  }
  uint8_t text[GPUI_DIRECT_TEXT_MAX_BYTES + 1];
  int length = 0;
  int emit_key = 1;
  if (h->modifiers & (2 | 8)) {
    reset_compose(h);
  } else {
    enum xkb_compose_feed_result feed = xkb_compose_state_feed(h->compose, sym);
    enum xkb_compose_status status = xkb_compose_state_get_status(h->compose);
    if (feed == XKB_COMPOSE_FEED_ACCEPTED &&
        status != XKB_COMPOSE_NOTHING) {
      emit_key = 0;
      pressed->swallowed = 1;
      if (status == XKB_COMPOSE_COMPOSED) {
        length = xkb_compose_state_get_utf8(h->compose, (char *)text,
                                           sizeof(text));
        reset_compose(h);
      } else if (status == XKB_COMPOSE_CANCELLED) {
        reset_compose(h);
      }
    } else {
      length = xkb_state_key_get_utf8(h->keys, key + 8, (char *)text,
                                      sizeof(text));
    }
  }
  if (length < 0 || length > GPUI_DIRECT_TEXT_MAX_BYTES) {
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  if (!direct_utf8_valid(text, length)) {
    (void)input_failure(h, GPUI_INVALID);
    return;
  }
  if (direct_has_control(text, length))
    length = 0;
  int records = emit_key + (length > 0);
  if (records > QUEUE_CAPACITY - h->count || records > INT_MAX - h->seq) {
    (void)input_failure(h, GPUI_RESOURCE);
    return;
  }
  if (emit_key)
    direct_key_record(h, 11, sym, scalar, h->direct_epoch, 1, 0);
  if (length > 0)
    direct_text_record(h, text, length);
  if (emit_key && !pressed->swallowed)
    arm_key_repeat(h, key, sym, scalar, text, length);
}
/* Same owner thread and ordered queue as direct input. */
#include "ime_transport.inc.c"

static ssize_t write_without_sigpipe(int fd, const void *bytes, size_t length) {
  sigset_t blocked, old_mask, pending;
  sigemptyset(&blocked);
  sigaddset(&blocked, SIGPIPE);
  if (pthread_sigmask(SIG_BLOCK, &blocked, &old_mask) != 0) {
    errno = EINVAL;
    return -1;
  }
  int had_pending = sigpending(&pending) == 0 && sigismember(&pending, SIGPIPE);
  ssize_t written = write(fd, bytes, length);
  int saved_errno = errno;
  if (written < 0 && saved_errno == EPIPE && !had_pending) {
    struct timespec zero = {0, 0};
    while (sigtimedwait(&blocked, NULL, &zero) < 0 && errno == EINTR) {
    }
  }
  pthread_sigmask(SIG_SETMASK, &old_mask, NULL);
  errno = saved_errno;
  return written;
}
static void finish_transfer(struct source_transfer *transfer) {
  struct clipboard_source *source = transfer->source;
  if (transfer->fd >= 0)
    close(transfer->fd);
  transfer->fd = -1;
  transfer->offset = 0;
  transfer->source = NULL;
  if (source) {
    if (source->transfers)
      --source->transfers;
    collect_source(source);
  }
}
static void flush_transfer(struct source_transfer *transfer) {
  struct clipboard_source *source = transfer->source;
  if (!source || transfer->fd < 0)
    return;
  while (transfer->offset < source->length) {
    ssize_t count = write_without_sigpipe(
        transfer->fd, source->bytes + transfer->offset,
        source->length - transfer->offset);
    if (count > 0) {
      transfer->offset += (size_t)count;
      continue;
    }
    if (count < 0 && (errno == EINTR))
      continue;
    if (count < 0 && (errno == EAGAIN || errno == EWOULDBLOCK))
      return;
    finish_transfer(transfer);
    return;
  }
  finish_transfer(transfer);
}
static void flush_transfers(struct host *h) {
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i)
    if (h->transfers[i].fd >= 0)
      flush_transfer(&h->transfers[i]);
}
static void unlink_source(struct clipboard_source *source) {
  struct clipboard_source **item = &source->host->sources;
  while (*item && *item != source)
    item = &(*item)->next;
  if (*item == source)
    *item = source->next;
  free(source->bytes);
  free(source);
}
static void collect_source(struct clipboard_source *source) {
  if (source->cancelled && source->transfers == 0)
    unlink_source(source);
}
static void source_target(void *d, struct wl_data_source *proxy,
                          const char *mime) {
  UNUSED(d);
  UNUSED(proxy);
  UNUSED(mime);
}
static void source_send(void *d, struct wl_data_source *proxy, const char *mime,
                        int32_t fd) {
  UNUSED(proxy);
  struct clipboard_source *source = d;
  if (!source || source->cancelled ||
      (strcmp(mime, "text/plain;charset=utf-8") &&
       strcmp(mime, "text/plain"))) {
    close(fd);
    return;
  }
  int flags = fcntl(fd, F_GETFL);
  if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) {
    close(fd);
    return;
  }
  struct source_transfer *transfer = NULL;
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i)
    if (source->host->transfers[i].fd < 0) {
      transfer = &source->host->transfers[i];
      break;
    }
  if (!transfer) {
    close(fd);
    return;
  }
  transfer->source = source;
  transfer->fd = fd;
  transfer->offset = 0;
  ++source->transfers;
  flush_transfer(transfer);
}
static void source_cancelled(void *d, struct wl_data_source *proxy) {
  struct clipboard_source *source = d;
  if (!source)
    return;
  if (source->proxy == proxy) {
    source->proxy = NULL;
    wl_data_source_destroy(proxy);
  }
  source->cancelled = 1;
  collect_source(source);
}
static const struct wl_data_source_listener source_listener = {
    .target = source_target,
    .send = source_send,
    .cancelled = source_cancelled};
static void reset_pending_mime_types(struct host *h) {
  h->pending_has_utf8 = 0;
  h->pending_has_plain = 0;
}
static void note_pending_mime_type(struct host *h, const char *mime) {
  if (!strcmp(mime, "text/plain;charset=utf-8"))
    h->pending_has_utf8 = 1;
  else if (!strcmp(mime, "text/plain"))
    h->pending_has_plain = 1;
}
static void commit_pending_mime_types(struct host *h) {
  h->clipboard_has_utf8 = h->pending_has_utf8;
  h->clipboard_has_plain = h->pending_has_plain;
}
static void clear_selection_mime_types(struct host *h) {
  h->clipboard_has_utf8 = 0;
  h->clipboard_has_plain = 0;
}
static void offer_mime(void *d, struct wl_data_offer *offer, const char *mime) {
  struct host *h = d;
  if (offer != h->pending_offer)
    return;
  note_pending_mime_type(h, mime);
}
static const struct wl_data_offer_listener offer_listener = {.offer =
                                                                  offer_mime};
static void data_offer(void *d, struct wl_data_device *device,
                       struct wl_data_offer *offer) {
  struct host *h = d;
  if (device != h->data_device) {
    /* This event introduces a fresh proxy, unlike selection/MIME callbacks
     * which may name already-retired offers. Release the orphan exactly once. */
    if (offer)
      wl_data_offer_destroy(offer);
    return;
  }
  if (h->pending_offer && h->pending_offer != h->selection_offer)
    wl_data_offer_destroy(h->pending_offer);
  h->pending_offer = offer;
  reset_pending_mime_types(h);
  wl_data_offer_add_listener(offer, &offer_listener, h);
}
static void data_enter(void *d, struct wl_data_device *device,
                       uint32_t serial, struct wl_surface *surface,
                       wl_fixed_t x, wl_fixed_t y,
                       struct wl_data_offer *offer) {
  UNUSED(d);
  UNUSED(device);
  UNUSED(serial);
  UNUSED(surface);
  UNUSED(x);
  UNUSED(y);
  UNUSED(offer);
}
static void data_leave(void *d, struct wl_data_device *device) {
  UNUSED(d);
  UNUSED(device);
}
static void data_motion(void *d, struct wl_data_device *device, uint32_t time,
                        wl_fixed_t x, wl_fixed_t y) {
  UNUSED(d);
  UNUSED(device);
  UNUSED(time);
  UNUSED(x);
  UNUSED(y);
}
static void data_drop(void *d, struct wl_data_device *device) {
  UNUSED(d);
  UNUSED(device);
}
static void data_selection(void *d, struct wl_data_device *device,
                           struct wl_data_offer *offer) {
  struct host *h = d;
  if (device != h->data_device)
    return;
  struct wl_data_offer *previous = h->selection_offer;
  struct wl_data_offer *pending = h->pending_offer;
  if (offer && offer != previous && offer != pending)
    return;
  if (previous && previous != offer)
    wl_data_offer_destroy(previous);
  if (pending && pending != previous && pending != offer)
    wl_data_offer_destroy(pending);
  if (offer && offer == pending) {
    /* The data_offer MIME events may describe a drag-and-drop offer rather
     * than the clipboard selection. Publish staged types only when the
     * compositor identifies this offer as the selection. */
    commit_pending_mime_types(h);
  } else if (offer == previous) {
    /* A repeated selection notification keeps the selected offer's MIME
     * types. Discard staged types from any intervening drag offer. */
    h->pending_has_utf8 = h->clipboard_has_utf8;
    h->pending_has_plain = h->clipboard_has_plain;
  } else {
    clear_selection_mime_types(h);
    reset_pending_mime_types(h);
  }
  h->selection_offer = offer;
  h->pending_offer = offer;
  if (!offer) {
    h->pending_has_utf8 = 0;
    h->pending_has_plain = 0;
  }
}
static const struct wl_data_device_listener data_device_listener = {
    .data_offer = data_offer,
    .enter = data_enter,
    .leave = data_leave,
    .motion = data_motion,
    .drop = data_drop,
    .selection = data_selection};
static void detach_seat_data_device(struct host *h) {
  struct wl_data_device *device = h->data_device;
  struct wl_data_offer *selection = h->selection_offer;
  struct wl_data_offer *pending = h->pending_offer;
  h->data_device = NULL;
  h->selection_offer = h->pending_offer = NULL;
  clear_selection_mime_types(h);
  reset_pending_mime_types(h);
  if (selection)
    wl_data_offer_destroy(selection);
  if (pending && pending != selection)
    wl_data_offer_destroy(pending);
  if (device)
    wl_data_device_destroy(device);
  /* Owned sources and active transfers retain their existing cancel/refcount
   * cleanup. A completed read result keeps its documented next-read lifetime. */
}
static void maybe_create_data_device(struct host *h) {
  if (!h->data_device && h->data_manager && h->seat && h->seat_name) {
    h->data_device =
        wl_data_device_manager_get_data_device(h->data_manager, h->seat);
    if (h->data_device)
      wl_data_device_add_listener(h->data_device, &data_device_listener, h);
    else
      h->error = GPUI_RESOURCE;
  }
}
static struct wl_cursor *find_cursor(struct wl_cursor_theme *theme,
                                     const char *first, const char *second,
                                     const char *third) {
  struct wl_cursor *cursor = wl_cursor_theme_get_cursor(theme, first);
  if (!cursor && second)
    cursor = wl_cursor_theme_get_cursor(theme, second);
  if (!cursor && third)
    cursor = wl_cursor_theme_get_cursor(theme, third);
  return cursor;
}
static int load_cursors(struct host *h) {
  if (!h->shm || !h->compositor)
    return GPUI_UNSUPPORTED;
  h->cursor_theme = wl_cursor_theme_load(NULL, 24, h->shm);
  if (!h->cursor_theme)
    return GPUI_RESOURCE;
  h->cursors[0] = find_cursor(h->cursor_theme, "left_ptr", "default", NULL);
  h->cursors[1] = find_cursor(h->cursor_theme, "pointer", "hand2", "hand1");
  h->cursors[2] = find_cursor(h->cursor_theme, "text", "xterm", NULL);
  if (!h->cursors[0] || !h->cursors[1] || !h->cursors[2])
    return GPUI_UNSUPPORTED;
  h->cursor_surface = wl_compositor_create_surface(h->compositor);
  if (!h->cursor_surface)
    return GPUI_RESOURCE;
  h->cursor_kind = 0;
  return GPUI_OK;
}
static int apply_cursor(struct host *h, int kind) {
  if (!h->pointer || !h->pointer_inside || !h->pointer_serial ||
      !h->cursor_surface || kind < 0 || kind >= 3)
    return GPUI_UNSUPPORTED;
  struct wl_cursor *cursor = h->cursors[kind];
  if (!cursor || cursor->image_count == 0)
    return GPUI_UNSUPPORTED;
  struct wl_cursor_image *image = cursor->images[0];
  struct wl_buffer *buffer = wl_cursor_image_get_buffer(image);
  if (!buffer)
    return GPUI_RESOURCE;
  wl_pointer_set_cursor(h->pointer, h->pointer_serial, h->cursor_surface,
                        image->hotspot_x, image->hotspot_y);
  wl_surface_attach(h->cursor_surface, buffer, 0, 0);
  wl_surface_damage(h->cursor_surface, 0, 0, image->width, image->height);
  wl_surface_commit(h->cursor_surface);
  h->cursor_kind = kind;
  return GPUI_OK;
}
static void apply_size(struct host *h) {
  if (!valid_size(h->width, h->height, h->scale)) {
    h->error = GPUI_INVALID;
    return;
  }
  if (h->surface)
    wl_surface_set_buffer_scale(h->surface, h->scale);
  if (h->egl_window)
    wl_egl_window_resize(h->egl_window, h->width * h->scale,
                         h->height * h->scale, 0, 0);
}
static struct output *find_output(struct host *h, struct wl_output *proxy) {
  if (!proxy)
    return NULL;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].proxy == proxy)
      return &h->outputs[i];
  return NULL;
}
static void init_output(struct output *output, struct wl_output *proxy,
                        uint32_t name) {
  memset(output, 0, sizeof(*output));
  output->proxy = proxy;
  output->name = name;
  output->committed.scale = 1;
  output->pending = output->committed;
}
static void reset_output(struct output *output) {
  memset(output, 0, sizeof(*output));
}
static void update_scale(struct host *h) {
  int scale = 1;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].entered && h->outputs[i].committed.scale > scale)
      scale = h->outputs[i].committed.scale;
  if (scale != h->scale) {
    h->scale = scale;
    apply_size(h);
    event(h, 2, 0, 0, 0);
  }
}
static void output_geometry(void *d, struct wl_output *o, int32_t x, int32_t y,
                            int32_t pw, int32_t ph, int32_t sub,
                            const char *make, const char *model, int32_t tr) {
  struct host *h = d;
  struct output *output = find_output(h, o);
  if (!output)
    return;
  output->pending.x = x;
  output->pending.y = y;
  output->pending.physical_width = pw;
  output->pending.physical_height = ph;
  output->pending.subpixel = sub;
  output->pending.transform = tr;
  output->pending.geometry_valid = 1;
  /* Manufacturer/model strings are not retained by this private snapshot. */
  UNUSED(make);
  UNUSED(model);
}
static void output_mode(void *d, struct wl_output *o, uint32_t f, int32_t w,
                        int32_t hh, int32_t r) {
  struct host *h = d;
  struct output *output = find_output(h, o);
  if (!output)
    return;
  /* Prefer the current mode when a batch also reports preferred modes. */
  if ((f & WL_OUTPUT_MODE_CURRENT) ||
      !(output->pending.mode_flags & WL_OUTPUT_MODE_CURRENT)) {
    output->pending.mode_flags = f;
    output->pending.mode_width = w;
    output->pending.mode_height = hh;
    output->pending.mode_refresh = r;
  }
}
static void update_scale_all(struct host *h) {
  struct wl_window *prev = h->active_win;
  int found = 0;
  for (int i = 0; i < MAX_WL_WINDOWS; ++i) {
    if (h->windows[i].id) {
      found = 1;
      select_window(h, &h->windows[i]);
      update_scale(h);
    }
  }
  if (found)
    select_window(h, prev);
  else
    update_scale(h);
}
static void output_done(void *d, struct wl_output *o) {
  struct host *h = d;
  struct output *output = find_output(h, o);
  if (!output)
    return;
  output->committed = output->pending;
  output->ready = 1;
  update_scale_all(h);
}
static void output_scale(void *d, struct wl_output *o, int32_t scale) {
  struct host *h = d;
  struct output *output = find_output(h, o);
  if (output)
    output->pending.scale = scale > 0 ? scale : 1;
}
static const struct wl_output_listener output_listener = {
    .geometry = output_geometry,
    .mode = output_mode,
    .done = output_done,
    .scale = output_scale};
static void surface_enter(void *d, struct wl_surface *s, struct wl_output *o) {
  struct host *h = d;
  struct wl_window *w = find_window_by_surface(h, s);
  struct wl_window *prev = h->active_win;
  if (w)
    select_window(h, w);
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].proxy == o)
      h->outputs[i].entered = 1;
  update_scale(h);
  if (w)
    select_window(h, prev);
}
static void surface_leave(void *d, struct wl_surface *s, struct wl_output *o) {
  struct host *h = d;
  struct wl_window *w = find_window_by_surface(h, s);
  struct wl_window *prev = h->active_win;
  if (w)
    select_window(h, w);
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].proxy == o)
      h->outputs[i].entered = 0;
  update_scale(h);
  if (w)
    select_window(h, prev);
}
static const struct wl_surface_listener surface_listener = {
    .enter = surface_enter, .leave = surface_leave};
static void ping(void *d, struct xdg_wm_base *s, uint32_t serial) {
  UNUSED(d);
  xdg_wm_base_pong(s, serial);
}
static const struct xdg_wm_base_listener shell_listener = {.ping = ping};
static void configured(void *d, struct xdg_surface *s, uint32_t serial) {
  struct host *h = d;
  struct wl_window *w = find_window_by_xdg(h, s);
  struct wl_window *prev = h->active_win;
  if (w)
    select_window(h, w);
  xdg_surface_ack_configure(s, serial);
  if (h->pending_width > 0)
    h->width = h->pending_width;
  if (h->pending_height > 0)
    h->height = h->pending_height;
  h->pending_width = h->pending_height = 0;
  h->configured = 1;
  apply_size(h);
  event(h, 1, 0, 0, 0);
  if (w)
    select_window(h, prev);
}
static const struct xdg_surface_listener xdg_listener = {.configure =
                                                             configured};
static void toplevel_configure(void *d, struct xdg_toplevel *t, int32_t w,
                               int32_t hh, struct wl_array *states) {
  UNUSED(states);
  struct host *h = d;
  struct wl_window *win = find_window_by_toplevel(h, t);
  if (win) {
    win->pending_width = w;
    win->pending_height = hh;
    if (win == h->active_win) {
      h->pending_width = w;
      h->pending_height = hh;
    }
    return;
  }
  h->pending_width = w;
  h->pending_height = hh;
}
static void toplevel_close(void *d, struct xdg_toplevel *t) {
  struct host *h = d;
  struct wl_window *w = find_window_by_toplevel(h, t);
  struct wl_window *prev = h->active_win;
  if (w)
    select_window(h, w);
  cancel_key_repeat(h);
  ime_invalidate(h, 1, 1);
  event(h, 3, 0, 0, 0);
  if (w)
    select_window(h, prev);
}
static const struct xdg_toplevel_listener toplevel_listener = {
    .configure = toplevel_configure, .close = toplevel_close};
static void frame_done(void *d, struct wl_callback *c, uint32_t time) {
  UNUSED(time);
  struct host *h = d;
  struct wl_window *w = find_window_by_frame(h, c);
  struct wl_window *prev = h->active_win;
  if (w)
    select_window(h, w);
  wl_callback_destroy(c);
  h->frame = NULL;
  event(h, 5, 0, 0, 0);
  if (w)
    select_window(h, prev);
}
static const struct wl_callback_listener frame_listener = {.done = frame_done};
static void pointer_enter(void *d, struct wl_pointer *p, uint32_t serial,
                          struct wl_surface *s, wl_fixed_t x, wl_fixed_t y) {
  struct host *h = d;
  if (p != h->pointer)
    return;
  invalidate_input_serial(h, INPUT_SERIAL_POINTER);
  h->pointer_serial = serial;
  h->pointer_inside = 1;
  struct wl_window *w = find_window_by_surface(h, s);
  if (w) {
    select_window(h, w);
    h->pointer_focus_window = w->id;
    h->pointer_focus_current = 1;
  } else {
    h->pointer_focus_window = 0;
    h->pointer_focus_current = h->surface && s == h->surface;
  }
  h->px = wl_fixed_to_double(x);
  h->py = wl_fixed_to_double(y);
  if (h->cursor_surface)
    (void)apply_cursor(h, h->cursor_kind);
  event(h, 7, 0, h->px, h->py);
}
static void pointer_leave(void *d, struct wl_pointer *p, uint32_t serial,
                          struct wl_surface *s) {
  struct host *h = d;
  if (p != h->pointer)
    return;
  struct wl_window *w = find_window_by_surface(h, s);
  if (h->pointer_focus_window && (!w || w->id != h->pointer_focus_window))
    return;
  h->pointer_inside = 0;
  h->pointer_focus_current = 0;
  h->pointer_focus_window = 0;
  h->pointer_serial = serial;
  invalidate_input_serial(h, INPUT_SERIAL_POINTER);
}
static void pointer_motion(void *d, struct wl_pointer *p, uint32_t time,
                           wl_fixed_t x, wl_fixed_t y) {
  UNUSED(time);
  struct host *h = d;
  if (p != h->pointer)
    return;
  struct wl_window *w = find_window_by_id(h, h->pointer_focus_window);
  if (w)
    select_window(h, w);
  h->px = wl_fixed_to_double(x);
  h->py = wl_fixed_to_double(y);
  event(h, 7, 0, h->px, h->py);
}
static void pointer_button(void *d, struct wl_pointer *p, uint32_t serial,
                           uint32_t time, uint32_t button, uint32_t state) {
  UNUSED(time);
  struct host *h = d;
  if (p != h->pointer)
    return;
  struct wl_window *w = find_window_by_id(h, h->pointer_focus_window);
  if (w)
    select_window(h, w);
  if (state == WL_POINTER_BUTTON_STATE_PRESSED)
    remember_input_serial(h, serial, INPUT_SERIAL_POINTER);
  if (button >= 0x110 && button <= 0x114)
    event(h, state ? 8 : 9, button - 0x110, h->px, h->py);
}
static void pointer_axis(void *d, struct wl_pointer *p, uint32_t time,
                         uint32_t axis, wl_fixed_t value) {
  UNUSED(time);
  struct host *h = d;
  if (p != h->pointer)
    return;
  struct wl_window *w = find_window_by_id(h, h->pointer_focus_window);
  if (w)
    select_window(h, w);
  int slot = (h->read + h->count) % QUEUE_CAPACITY;
  int prior = h->count;
  event(h, 10, axis, h->px, h->py);
  if (h->count != prior)
    h->queue[slot][4] = wl_fixed_to_double(value);
}
static const struct wl_pointer_listener pointer_listener = {
    .enter = pointer_enter,
    .leave = pointer_leave,
    .motion = pointer_motion,
    .button = pointer_button,
    .axis = pointer_axis};
static void keyboard_keymap(void *d, struct wl_keyboard *k, uint32_t format,
                             int32_t fd, uint32_t size) {
  struct host *h = d;
  if (k != h->keyboard) {
    close(fd);
    return;
  }
  if (h->ime.phase == IME_DRAINING_MODIFIERS)
    ime_invalidate(h, 1, 1);
  int was_enabled = h->direct_enabled;
  reset_direct_text(h, 1, 0);
  h->direct_keymap_valid = 0;
  if (format != WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1 || size == 0) {
    close(fd);
    return;
  }
  char *map = mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0);
  close(fd);
  if (map == MAP_FAILED) {
    h->error = GPUI_NATIVE;
    return;
  }
  struct xkb_keymap *keymap =
      map[size - 1] == 0 ? xkb_keymap_new_from_string(
                               h->xkb, map, XKB_KEYMAP_FORMAT_TEXT_V1, 0)
                         : NULL;
  munmap(map, size);
  struct xkb_state *keys = keymap ? xkb_state_new(keymap) : NULL;
  if (!keys) {
    xkb_keymap_unref(keymap);
    h->error = GPUI_NATIVE;
    return;
  }
  xkb_state_unref(h->keys);
  xkb_keymap_unref(h->keymap);
  h->keymap = keymap;
  h->keys = keys;
  h->direct_keymap_valid = 1;
  if (!h->compose_table)
    h->compose_attempted = 0;
  if (was_enabled && require_direct_keyboard(h) == GPUI_OK)
    h->direct_enabled = 1;
}
static void keyboard_enter(void *d, struct wl_keyboard *k, uint32_t serial,
                           struct wl_surface *s, struct wl_array *keys) {
  UNUSED(serial);
  UNUSED(keys);
  struct host *h = d;
  if (k != h->keyboard)
    return;
  reset_direct_text(h, 1, 0);
  invalidate_input_serial(h, INPUT_SERIAL_KEYBOARD);
  struct wl_window *w = find_window_by_surface(h, s);
  if (w) {
    select_window(h, w);
    h->keyboard_focus_window = w->id;
    h->keyboard_focus_current = 1;
  } else {
    h->keyboard_focus_window = 0;
    h->keyboard_focus_current = h->surface && s == h->surface;
  }
  event(h, 6, 1, 0, 0);
  if (h->keyboard_focus_current && h->ime.composition_enabled && !h->ime.requested)
    (void)gpui_text_composition_mode(h->token, h->window, 1);
}
static void keyboard_leave(void *d, struct wl_keyboard *k, uint32_t serial,
                           struct wl_surface *s) {
  UNUSED(serial);
  struct host *h = d;
  if (k != h->keyboard)
    return;
  struct wl_window *w = find_window_by_surface(h, s);
  if (h->keyboard_focus_window && (!w || w->id != h->keyboard_focus_window))
    return;
  if (w)
    (void)select_window(h, w);
  ime_invalidate(h, 1, 1);
  h->ime.composition_direct_pending = 0;
  reset_direct_text(h, 1, 0);
  h->modifiers = 0;
  h->keyboard_focus_current = 0;
  h->keyboard_focus_window = 0;
  invalidate_input_serial(h, INPUT_SERIAL_KEYBOARD);
  event(h, 6, 0, 0, 0);
}
static void keyboard_key(void *d, struct wl_keyboard *k, uint32_t serial,
                         uint32_t time, uint32_t key, uint32_t state) {
  UNUSED(time);
  struct host *h = d;
  if (k != h->keyboard)
    return;
  struct wl_window *w = find_window_by_id(h, h->keyboard_focus_window);
  if (w)
    select_window(h, w);
  if (state == WL_KEYBOARD_KEY_STATE_PRESSED)
    remember_input_serial(h, serial, INPUT_SERIAL_KEYBOARD);
  if (!h->keys)
    return;
  if (h->direct_enabled && key >= GPUI_DIRECT_KEY_CAPACITY) {
    (void)input_failure(h, GPUI_INVALID);
    return;
  }
  xkb_keysym_t sym = xkb_state_key_get_one_sym(h->keys, key + 8);
  direct_keyboard_key(h, key, state, sym);
}
static void keyboard_modifiers(void *d, struct wl_keyboard *k, uint32_t serial,
                               uint32_t dep, uint32_t lat, uint32_t lock,
                               uint32_t group) {
  UNUSED(serial);
  struct host *h = d;
  if (k != h->keyboard)
    return;
  ime_observe_keyboard_modifiers(h, dep, lat);
  if (!h->keys)
    return;
  if (xkb_state_update_mask(h->keys, dep, lat, lock, 0, 0, group))
    cancel_key_repeat(h);
  h->modifiers = (xkb_state_mod_name_is_active(h->keys, XKB_MOD_NAME_SHIFT,
                                               XKB_STATE_MODS_EFFECTIVE)
                      ? 1
                      : 0) |
                 (xkb_state_mod_name_is_active(h->keys, XKB_MOD_NAME_CTRL,
                                               XKB_STATE_MODS_EFFECTIVE)
                      ? 2
                      : 0) |
                 (xkb_state_mod_name_is_active(h->keys, XKB_MOD_NAME_ALT,
                                               XKB_STATE_MODS_EFFECTIVE)
                      ? 4
                      : 0) |
                 (xkb_state_mod_name_is_active(h->keys, XKB_MOD_NAME_LOGO,
                                               XKB_STATE_MODS_EFFECTIVE)
                      ? 8
                      : 0);
}
static void keyboard_repeat_info(void *d, struct wl_keyboard *keyboard,
                                  int32_t rate, int32_t delay) {
  struct host *h = d;
  if (keyboard != h->keyboard || h->seat_version < 4)
    return;
  if (rate < 0 || delay < 0) {
    h->repeat_rate = h->repeat_delay = 0;
    (void)input_failure(h, GPUI_INVALID);
    return;
  }
  if (rate != h->repeat_rate || delay != h->repeat_delay)
    cancel_key_repeat(h);
  h->repeat_rate = rate;
  h->repeat_delay = delay;
}
static void destroy_keyboard(struct host *h) {
  if (h->seat_version >= 3)
    wl_keyboard_release(h->keyboard);
  else
    wl_keyboard_destroy(h->keyboard);
  h->keyboard = NULL;
}
static void destroy_pointer(struct host *h) {
  if (h->seat_version >= 3)
    wl_pointer_release(h->pointer);
  else
    wl_pointer_destroy(h->pointer);
  h->pointer = NULL;
}
static const struct wl_keyboard_listener keyboard_listener = {
    .keymap = keyboard_keymap,
    .enter = keyboard_enter,
    .leave = keyboard_leave,
    .key = keyboard_key,
    .modifiers = keyboard_modifiers,
    .repeat_info = keyboard_repeat_info};
static void seat_caps(void *d, struct wl_seat *s, uint32_t caps) {
  struct host *h = d;
  if (s != h->seat)
    return;
  if ((caps & WL_SEAT_CAPABILITY_POINTER) && !h->pointer) {
    h->pointer = wl_seat_get_pointer(s);
    wl_pointer_add_listener(h->pointer, &pointer_listener, h);
    h->pointer_inside = 0;
    h->pointer_serial = 0;
  } else if (!(caps & WL_SEAT_CAPABILITY_POINTER)) {
    invalidate_input_serial(h, INPUT_SERIAL_POINTER);
    h->pointer_focus_current = 0;
    if (h->pointer) {
      h->pointer_inside = 0;
      h->pointer_serial = 0;
      destroy_pointer(h);
    }
  }
  if ((caps & WL_SEAT_CAPABILITY_KEYBOARD) && !h->keyboard) {
    h->keyboard = wl_seat_get_keyboard(s);
    wl_keyboard_add_listener(h->keyboard, &keyboard_listener, h);
  } else if (!(caps & WL_SEAT_CAPABILITY_KEYBOARD)) {
    ime_drop_proxy(h);
    invalidate_input_serial(h, INPUT_SERIAL_KEYBOARD);
    h->keyboard_focus_current = 0;
    if (h->keyboard) {
      event(h, 6, 0, 0, 0);
      destroy_keyboard(h);
    }
    reset_direct_text(h, 1, 1);
    h->repeat_rate = h->repeat_delay = 0;
    h->direct_keymap_valid = 0;
  }
}
static void seat_name(void *d, struct wl_seat *seat, const char *name) {
  UNUSED(d);
  UNUSED(seat);
  UNUSED(name);
}
static const struct wl_seat_listener seat_listener = {
    .capabilities = seat_caps, .name = seat_name};
static void global(void *d, struct wl_registry *r, uint32_t name,
                   const char *interface, uint32_t version) {
  struct host *h = d;
  if (!strcmp(interface, "wl_compositor") && version >= 3 && !h->compositor) {
    h->compositor = wl_registry_bind(r, name, &wl_compositor_interface, 3);
    h->compositor_name = name;
  } else if (!strcmp(interface, "xdg_wm_base") && !h->shell) {
    h->shell = wl_registry_bind(r, name, &xdg_wm_base_interface, 1);
    h->shell_name = name;
    xdg_wm_base_add_listener(h->shell, &shell_listener, h);
  } else if (!strcmp(interface, "wl_seat") && version >= 1 && !h->seat) {
    /* Pointer v5+ events are deliberately outside the implemented listener. */
    h->seat_version = version < 4 ? version : 4;
    h->seat = wl_registry_bind(r, name, &wl_seat_interface, h->seat_version);
    h->seat_name = name;
    wl_seat_add_listener(h->seat, &seat_listener, h);
    maybe_create_data_device(h);
  } else if (!strcmp(interface, "zwp_text_input_manager_v1") && !h->ime.manager) {
    h->ime.manager = wl_registry_bind(r, name,
        &zwp_text_input_manager_v1_interface, 1);
    h->ime.manager_name = name;
  } else if (!strcmp(interface, "wl_shm") && !h->shm) {
    h->shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    h->shm_name = name;
  } else if (!strcmp(interface, "wl_data_device_manager") &&
             !h->data_manager) {
    h->data_manager = wl_registry_bind(
        r, name, &wl_data_device_manager_interface, 1);
    h->data_manager_name = name;
    maybe_create_data_device(h);
  } else if (!strcmp(interface, "wl_output") && version >= 2) {
    for (int i = 0; i < OUTPUT_CAPACITY; ++i)
      if (!h->outputs[i].proxy) {
        struct wl_output *output =
            wl_registry_bind(r, name, &wl_output_interface, 2);
        init_output(&h->outputs[i], output, name);
        wl_output_add_listener(output, &output_listener, h);
        break;
      }
  }
}
static void global_remove(void *d, struct wl_registry *r, uint32_t name) {
  UNUSED(r);
  struct host *h = d;
  if (name == h->compositor_name || name == h->shell_name)
    (void)input_failure(h, GPUI_NATIVE);
  if (name == h->shm_name) {
    h->shm_name = 0;
  }
  if (name == h->data_manager_name) {
    h->data_manager_name = 0;
  }
  if (h->ime.manager_name && name == h->ime.manager_name) {
    ime_drop_proxy(h);
    zwp_text_input_manager_v1_destroy(h->ime.manager);
    h->ime.manager = NULL;
    h->ime.manager_name = 0;
  }
  if (h->seat_name && name == h->seat_name) {
    detach_seat_data_device(h);
    /* Remove the proxies before a later seat can bind. Their callbacks must
     * not repopulate focus/key state or re-arm this removed input device. */
    seat_caps(h, h->seat, 0);
    if (h->seat)
      wl_seat_destroy(h->seat);
    h->seat = NULL;
    h->seat_name = h->seat_version = 0;
    invalidate_input_serial(h, INPUT_SERIAL_NONE);
    h->pointer_inside = 0;
    h->pointer_focus_current = 0;
    h->keyboard_focus_current = 0;
    h->pointer_focus_window = 0;
    h->keyboard_focus_window = 0;
  }
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].name == name) {
      wl_output_destroy(h->outputs[i].proxy);
      reset_output(&h->outputs[i]);
    }
  update_scale_all(h);
}
static const struct wl_registry_listener registry_listener = {
    .global = global, .global_remove = global_remove};
static void release_window_gpu_slot(struct host *h, struct wl_window *w) {
  if (h->egl != EGL_NO_DISPLAY && w->egl_surface != EGL_NO_SURFACE) {
    if (eglGetCurrentSurface(EGL_DRAW) == w->egl_surface ||
        eglGetCurrentSurface(EGL_READ) == w->egl_surface)
      eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(h->egl, w->egl_surface);
  }
  if (w->egl_window)
    wl_egl_window_destroy(w->egl_window);
  w->egl_window = NULL;
  w->egl_surface = EGL_NO_SURFACE;
  if (h->active_win == w) {
    h->egl_window = NULL;
    h->egl_surface = EGL_NO_SURFACE;
  }
}
static void release_window_gpu(struct host *h) {
  if (h->active_win) {
    sync_active_to_window(h);
    release_window_gpu_slot(h, h->active_win);
    return;
  }
  if (h->egl != EGL_NO_DISPLAY)
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  if (h->egl != EGL_NO_DISPLAY && h->egl_surface != EGL_NO_SURFACE)
    eglDestroySurface(h->egl, h->egl_surface);
  if (h->egl_window)
    wl_egl_window_destroy(h->egl_window);
  h->egl_window = NULL;
  h->egl_surface = EGL_NO_SURFACE;
}
static void release_renderer(struct host *h, int terminate_display) {
  sync_active_to_window(h);
  if (h->egl != EGL_NO_DISPLAY)
    eglMakeCurrent(h->egl, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  int released_slot = 0;
  for (int i = 0; i < MAX_WL_WINDOWS; ++i) {
    if (h->windows[i].egl_surface != EGL_NO_SURFACE || h->windows[i].egl_window) {
      release_window_gpu_slot(h, &h->windows[i]);
      released_slot = 1;
    }
  }
  if (!released_slot)
    release_window_gpu(h);
  if (h->egl != EGL_NO_DISPLAY && h->context != EGL_NO_CONTEXT)
    eglDestroyContext(h->egl, h->context);
  h->context = EGL_NO_CONTEXT;
  h->program = h->mask_program = h->rounded_program = h->image_program = 0;
  h->color_uniform = h->mask_color_uniform = h->mask_sampler_uniform = -1;
  h->rounded_color_uniform = h->rounded_size_uniform =
      h->rounded_shape_uniform = -1;
  h->image_opacity_uniform = h->image_sampler_uniform = -1;
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    h->images[i].texture = 0;
    if (h->images[i].used)
      h->images[i].dirty = 1;
  }
  if (terminate_display && h->egl != EGL_NO_DISPLAY) {
    eglTerminate(h->egl);
    h->egl = EGL_NO_DISPLAY;
    h->config = NULL;
  }
}
/* Renderer recovery resets context/surface state but keeps the EGLDisplay tied
 * to the externally owned wl_display alive for the host lifetime. */
static void release_gpu(struct host *h) { release_renderer(h, 0); }
static void release_window_slot(struct host *h, struct wl_window *w) {
  int win_id = w->id;
  if (h->active_win == w)
    sync_active_to_window(h);
  if (win_id && h->keyboard_focus_window == win_id) {
    ime_invalidate(h, 1, 1);
    h->ime.composition_enabled = h->ime.composition_preview = 0;
    h->ime.composition_stopping = h->ime.composition_direct_pending = 0;
    h->ime.composition_begin_internal = 0;
    memset(&h->ime.composition_cache, 0, sizeof(h->ime.composition_cache));
    memset(h->ime.composition_keys, 0, sizeof(h->ime.composition_keys));
    memset(h->ime.composition_raw_symbols, 0,
           sizeof(h->ime.composition_raw_symbols));
    memset(h->ime.composition_key_consumed, 0,
           sizeof(h->ime.composition_key_consumed));
    memset(h->ime.rect, 0, sizeof(h->ime.rect));
    cancel_key_repeat(h);
    if (h->state == 0)
      reset_direct_text(h, 1, 0);
    else {
      h->direct_enabled = 0;
      reset_compose(h);
    }
    invalidate_input_serial(h, INPUT_SERIAL_KEYBOARD);
    h->keyboard_focus_current = 0;
    h->keyboard_focus_window = 0;
  }
  if (win_id && h->pointer_focus_window == win_id) {
    invalidate_input_serial(h, INPUT_SERIAL_POINTER);
    h->pointer_inside = 0;
    h->pointer_focus_current = 0;
    h->pointer_focus_window = 0;
  }
  if (w->frame) {
    wl_callback_destroy(w->frame);
    w->frame = NULL;
  }
  release_window_gpu_slot(h, w);
  if (w->toplevel)
    xdg_toplevel_destroy(w->toplevel);
  if (w->xdg)
    xdg_surface_destroy(w->xdg);
  if (w->surface)
    wl_surface_destroy(w->surface);
  free(w->frame_pixels);
  free(w->title);
  memset(w, 0, sizeof(*w));
  w->egl_surface = EGL_NO_SURFACE;
  if (h->active_win == w) {
    h->active_win = NULL;
    clear_active_window_fields(h);
  }
}
static void release_window(struct host *h) {
  if (h->active_win) {
    release_window_slot(h, h->active_win);
    return;
  }
  ime_invalidate(h, 1, 1);
  /* Composition opt-in belongs to this window, never its replacement. The
   * already queued cancellation keeps the old captured window identity. */
  h->ime.composition_enabled = h->ime.composition_preview = 0;
  h->ime.composition_stopping = h->ime.composition_direct_pending = 0;
  h->ime.composition_begin_internal = 0;
  memset(&h->ime.composition_cache, 0, sizeof(h->ime.composition_cache));
  memset(h->ime.composition_keys, 0, sizeof(h->ime.composition_keys));
  memset(h->ime.composition_raw_symbols, 0, sizeof(h->ime.composition_raw_symbols));
  memset(h->ime.composition_key_consumed, 0, sizeof(h->ime.composition_key_consumed));
  memset(h->ime.rect, 0, sizeof(h->ime.rect));
  cancel_key_repeat(h);
  if (h->state == 0)
    reset_direct_text(h, 1, 0);
  else {
    h->direct_enabled = 0;
    reset_compose(h);
  }
  invalidate_input_serial(h, INPUT_SERIAL_NONE);
  h->pointer_focus_current = 0;
  h->keyboard_focus_current = 0;
  if (h->frame) {
    wl_callback_destroy(h->frame);
    h->frame = NULL;
  }
  release_window_gpu(h);
  if (h->toplevel)
    xdg_toplevel_destroy(h->toplevel);
  if (h->xdg)
    xdg_surface_destroy(h->xdg);
  if (h->surface)
    wl_surface_destroy(h->surface);
  free(h->frame_pixels);
  h->frame_pixels = NULL;
  h->frame_width = h->frame_height = h->frame_scale = 0;
  h->toplevel = NULL;
  h->xdg = NULL;
  h->surface = NULL;
  h->window = 0;
  h->configured = 0;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    h->outputs[i].entered = 0;
}
static void release_host(struct host *h) {
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i) {
    if (h->windows[i].id || h->windows[i].surface || h->windows[i].title ||
        h->windows[i].frame_pixels)
      release_window_slot(h, &h->windows[i]);
  }
  release_window(h);
  release_renderer(h, 1);
  for (int i = 0; i < GPUI_MAX_HOST_IMAGES; ++i) {
    free(h->images[i].rgba);
    h->images[i].rgba = NULL;
    h->images[i].used = 0;
  }
  ime_drop_proxy(h);
  if (h->ime.manager)
    zwp_text_input_manager_v1_destroy(h->ime.manager);
  for (int i = 0; i < QUEUE_CAPACITY; ++i)
    ime_free_slot(h, i);
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i) {
    if (h->transfers[i].fd >= 0)
      close(h->transfers[i].fd);
    h->transfers[i].fd = -1;
    h->transfers[i].source = NULL;
  }
  while (h->sources) {
    struct clipboard_source *source = h->sources;
    h->sources = source->next;
    if (source->proxy)
      wl_data_source_destroy(source->proxy);
    free(source->bytes);
    free(source);
  }
  free(h->clipboard_result);
  free(h->frame_pixels);
  h->frame_pixels = NULL;
  detach_seat_data_device(h);
  if (h->data_manager)
    wl_data_device_manager_destroy(h->data_manager);
  if (h->cursor_surface)
    wl_surface_destroy(h->cursor_surface);
  if (h->cursor_theme)
    wl_cursor_theme_destroy(h->cursor_theme);
  if (h->shm)
    wl_shm_destroy(h->shm);
  if (h->pointer)
    destroy_pointer(h);
  if (h->keyboard)
    destroy_keyboard(h);
  if (h->seat)
    wl_seat_destroy(h->seat);
  release_compose(h);
  xkb_state_unref(h->keys);
  xkb_keymap_unref(h->keymap);
  xkb_context_unref(h->xkb);
  for (int i = 0; i < OUTPUT_CAPACITY; ++i)
    if (h->outputs[i].proxy)
      wl_output_destroy(h->outputs[i].proxy);
  if (h->shell)
    xdg_wm_base_destroy(h->shell);
  if (h->compositor)
    wl_compositor_destroy(h->compositor);
  if (h->registry)
    wl_registry_destroy(h->registry);
  if (h->display)
    wl_display_disconnect(h->display);
  if (h->wake_fd >= 0)
    close(h->wake_fd);
  free(h);
}
/* Roundtrips are bounded: a connected but unresponsive compositor must not
 * hang initialization. Startup and creation share the dispatch poll path. */
static int display_failure(struct host *h, const char *where) {
  int display_error = wl_display_get_error(h->display);
  const struct wl_interface *interface = NULL;
  uint32_t object_id = 0;
  uint32_t protocol_error =
      display_error == EPROTO
          ? wl_display_get_protocol_error(h->display, &interface, &object_id)
          : 0;
  fprintf(stderr,
          "gpui-wayland: %s failed: display_error=%d protocol_error=%u "
          "object_id=%u interface=%s errno=%d\n",
          where, display_error, protocol_error, object_id,
          interface ? interface->name : "-", errno);
  // Clipboard flush calls this path directly as well as the pump consumers.
  // A verified display failure always revokes the admitted editor target.
  if (!h->error)
    h->error = GPUI_NATIVE;
  quiesce_host(h);
  return h->error;
}
static int pump_impl(struct host *h, int timeout, int repeat_wait) {
  if (h->error)
    return h->error;
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i)
    if (h->transfers[i].fd >= 0 && timeout > 16)
      timeout = 16;
  while (wl_display_prepare_read(h->display) != 0) {
    if (wl_display_dispatch_pending(h->display) < 0)
      return display_failure(h, "dispatch_pending/prepare");
    if (h->error)
      return h->error;
    flush_transfers(h);
  }
  /* Dispatching pending source callbacks above can add a transfer after the
   * initial timeout check. Bound the next wake so nonblocking writes resume. */
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i)
    if (h->transfers[i].fd >= 0 && timeout > 16)
      timeout = 16;
  if (repeat_wait) {
    timeout = key_repeat_wait(h, timeout);
    if (timeout < 0) {
      wl_display_cancel_read(h->display);
      return -timeout;
    }
  }
  int flush = wl_display_flush(h->display);
  if (flush < 0 && errno != EAGAIN) {
    wl_display_cancel_read(h->display);
    return display_failure(h, "flush");
  }
  struct pollfd fds[2] = {
      {wl_display_get_fd(h->display), POLLIN | (flush < 0 ? POLLOUT : 0), 0},
      {h->wake_fd, POLLIN, 0}};
  int result = poll(fds, 2, timeout);
  if (result < 0) {
    int poll_error = errno;
    wl_display_cancel_read(h->display);
    if (poll_error == EINTR)
      return GPUI_OK;
    fprintf(stderr, "gpui-wayland: poll failed: errno=%d\n", poll_error);
    return GPUI_NATIVE;
  }
  short display_revents = fds[0].revents;
  if ((display_revents & POLLOUT) && flush < 0) {
    if (wl_display_flush(h->display) < 0 && errno != EAGAIN) {
      wl_display_cancel_read(h->display);
      return display_failure(h, "flush/pollout");
    }
  }
  if (display_revents & POLLIN) {
    if (wl_display_read_events(h->display) < 0) {
      fprintf(stderr, "gpui-wayland: read after revents=0x%x failed\n",
              (unsigned)display_revents);
      return display_failure(h, "read_events");
    }
  } else {
    wl_display_cancel_read(h->display);
  }
  if (display_revents & (POLLERR | POLLHUP | POLLNVAL)) {
    fprintf(stderr, "gpui-wayland: poll display revents=0x%x\n",
            (unsigned)display_revents);
    return display_failure(h, "poll");
  }
  if (fds[1].revents & POLLIN) {
    uint64_t value;
    UNUSED(read(h->wake_fd, &value, sizeof(value)));
  }
  if (wl_display_dispatch_pending(h->display) < 0)
    return display_failure(h, "dispatch_pending");
  flush_transfers(h);
  return h->error;
}
static int pump_with_repeat_wait(struct host *h, int timeout, int repeat_wait) {
  struct wl_window *prev_win = h->active_win;
  int status = pump_impl(h, timeout, repeat_wait);
  if (prev_win && (prev_win->id || prev_win->surface))
    select_window(h, prev_win);
  if (status) {
    /* Native event-loop failures revoke the target for every consumer,
     * including present, clipboard and teardown/sync paths. Normal no-event
     * timeout is OK; frame preflight/Busy errors do not pass this boundary. */
    if (!h->error)
      h->error = status;
    quiesce_host(h);
    return h->error;
  }
  return GPUI_OK;
}
static int pump(struct host *h, int timeout) {
  return pump_with_repeat_wait(h, timeout, 0);
}
static int settle_frame(struct host *h) {
  int status = GPUI_OK;
  for (int i = 0; i < 10 && h->frame && !status; ++i)
    status = pump(h, 100);
  return status ? status : (h->frame ? GPUI_BUSY : GPUI_OK);
}
static void sync_done(void *d, struct wl_callback *c, uint32_t serial) {
  UNUSED(serial);
  *(int *)d = 1;
  wl_callback_destroy(c);
}
static const struct wl_callback_listener sync_listener = {.done = sync_done};
static int bounded_sync(struct host *h) {
  int done = 0;
  struct wl_callback *c = wl_display_sync(h->display);
  wl_callback_add_listener(c, &sync_listener, &done);
  int status = GPUI_OK;
  for (int i = 0; i < 30 && !done && !status; ++i)
    status = pump(h, 100);
  if (!done) {
    wl_callback_destroy(c);
    return status ? status : GPUI_NATIVE;
  }
  return status;
}
#include "../platform/linux_renderer/programs.inc.c"
static int create_gpu(struct host *h) {
  if (h->egl == EGL_NO_DISPLAY) {
    PFNEGLGETPLATFORMDISPLAYEXTPROC get_display =
        (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress(
            "eglGetPlatformDisplayEXT");
    h->egl =
        get_display ? get_display(EGL_PLATFORM_WAYLAND_EXT, h->display, NULL)
                    : EGL_NO_DISPLAY;
    if (h->egl == EGL_NO_DISPLAY || !eglInitialize(h->egl, NULL, NULL) ||
        !eglBindAPI(EGL_OPENGL_ES_API)) {
      release_renderer(h, 1);
      return GPUI_DEVICE_LOST;
    }
    const EGLint attrs[] = {EGL_SURFACE_TYPE,
                            EGL_WINDOW_BIT,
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
    EGLint n;
    if (!eglChooseConfig(h->egl, attrs, &h->config, 1, &n) || !n) {
      release_renderer(h, 1);
      return GPUI_DEVICE_LOST;
    }
  }
  h->egl_window = wl_egl_window_create(h->surface, h->width * h->scale,
                                       h->height * h->scale);
  if (!h->egl_window)
    return GPUI_RESOURCE;
  if (h->context == EGL_NO_CONTEXT) {
    const EGLint ctx[] = {EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE};
    h->context = eglCreateContext(h->egl, h->config, EGL_NO_CONTEXT, ctx);
    if (h->context == EGL_NO_CONTEXT)
      return GPUI_DEVICE_LOST;
  }
  h->egl_surface = eglCreateWindowSurface(
      h->egl, h->config, (EGLNativeWindowType)h->egl_window, NULL);
  if (h->egl_surface == EGL_NO_SURFACE ||
      !eglMakeCurrent(h->egl, h->egl_surface, h->egl_surface, h->context))
    return GPUI_SURFACE_LOST;
  sync_active_to_window(h);
  if (!h->program)
    return create_programs(h);
  return GPUI_OK;
}
static int32_t start_impl(int32_t abi) {
  if (abi != GPUI_UBUNTU_ABI)
    return -GPUI_INVALID;
  if (active)
    return -GPUI_BUSY;
  const char *display = getenv("WAYLAND_DISPLAY");
  const char *socket = getenv("WAYLAND_SOCKET");
  if ((!display || !*display) && (!socket || !*socket))
    return -GPUI_UNSUPPORTED;
  /* Explicit/nested sockets are authoritative; XDG_SESSION_TYPE describes
   * session preference, not whether this Wayland connection is usable. */
  if (next_host == INT_MAX)
    return -GPUI_RESOURCE;
  struct host *h = calloc(1, sizeof(*h));
  if (!h)
    return -GPUI_RESOURCE;
  h->wake_fd = -1;
  h->owner = pthread_self();
  h->scale = 1;
  h->egl = EGL_NO_DISPLAY;
  h->context = EGL_NO_CONTEXT;
  h->egl_surface = EGL_NO_SURFACE;
  for (int i = 0; i < MAX_WL_WINDOWS; ++i)
    h->windows[i].egl_surface = EGL_NO_SURFACE;
  for (int i = 0; i < SOURCE_TRANSFER_CAPACITY; ++i)
    h->transfers[i].fd = -1;
  h->display = wl_display_connect(NULL);
  h->wake_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
  h->xkb = xkb_context_new(0);
  if (!h->display || h->wake_fd < 0 || !h->xkb) {
    release_host(h);
    return -GPUI_NATIVE;
  }
  h->registry = wl_display_get_registry(h->display);
  wl_registry_add_listener(h->registry, &registry_listener, h);
  int s = bounded_sync(h);
  if (!s)
    s = bounded_sync(h);
  if (s || !h->compositor || !h->shell) {
    release_host(h);
    return -(s ? s : GPUI_UNSUPPORTED);
  }
  /* Cursor assets are optional compositor services. A missing theme does not
   * prevent windows from starting; require_capability reports the absence. */
  (void)load_cursors(h);
  h->token = next_host++;
  active = h;
  return h->token;
}
int32_t gpui_start(int32_t abi) {
  pthread_mutex_lock(&registry_mutex);
  int32_t result = start_impl(abi);
  pthread_mutex_unlock(&registry_mutex);
  return result;
}
int32_t gpui_state(int32_t token) {
  struct host *h;
  return check(token, &h) ? 2 : h->state;
}
int32_t gpui_stop(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s == GPUI_STALE)
    return GPUI_OK;
  if (s)
    return s;
  quiesce_host(h);
  pthread_mutex_lock(&registry_mutex);
  active = NULL;
  pthread_mutex_unlock(&registry_mutex);
  release_host(h);
  return GPUI_OK;
}
int32_t gpui_wake(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  uint64_t value = 1;
  return write(h->wake_fd, &value, sizeof(value)) < 0 && errno != EAGAIN
             ? GPUI_NATIVE
             : GPUI_OK;
}
int32_t gpui_exit(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  quiesce_host(h);
  return gpui_wake(token);
}
static int title_valid(const uint8_t *title, int length) {
  return length >= 0 && length <= 4096 && (title || !length) &&
         !(length && memchr(title, 0, length));
}
static char *copy_title(const uint8_t *title, int length) {
  char *s = malloc((size_t)length + 1);
  if (s) {
    if (length)
      memcpy(s, title, length);
    s[length] = 0;
  }
  return s;
}
int32_t gpui_create_v2(int32_t token, int32_t w, int32_t hh,
                       const uint8_t *title, int32_t length, int32_t visible) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (h->state)
    return -GPUI_STOPPING;
  if (visible != 0 && visible != 1)
    return -GPUI_INVALID;
  if (!valid_size(w, hh, 1) || next_window == INT_MAX)
    return -GPUI_INVALID;
  if (!title_valid(title, length))
    return -GPUI_INVALID;
  struct wl_window *slot = alloc_window_slot(h);
  if (!slot)
    return -GPUI_RESOURCE;
  char *text = copy_title(title, length);
  if (!text)
    return -GPUI_RESOURCE;
  memset(slot, 0, sizeof(*slot));
  slot->egl_surface = EGL_NO_SURFACE;
  slot->width = w;
  slot->height = hh;
  slot->scale = 1;
  slot->visible = visible;
  slot->title = text;
  select_window(h, slot);
  h->surface = wl_compositor_create_surface(h->compositor);
  if (!h->surface) {
    release_window_slot(h, slot);
    select_window(h, any_live_window(h));
    return -GPUI_RESOURCE;
  }
  wl_surface_add_listener(h->surface, &surface_listener, h);
  if (visible) {
    h->xdg = xdg_wm_base_get_xdg_surface(h->shell, h->surface);
    h->toplevel = h->xdg ? xdg_surface_get_toplevel(h->xdg) : NULL;
    if (!h->toplevel) {
      release_window_slot(h, slot);
      select_window(h, any_live_window(h));
      return -GPUI_RESOURCE;
    }
    xdg_surface_add_listener(h->xdg, &xdg_listener, h);
    xdg_toplevel_add_listener(h->toplevel, &toplevel_listener, h);
    xdg_toplevel_set_title(h->toplevel, slot->title);
    xdg_toplevel_set_app_id(h->toplevel, "gpui.mbt");
    sync_active_to_window(h);
    wl_surface_commit(h->surface);
    s = bounded_sync(h);
    for (int i = 0; i < 30 && !h->configured && !s; ++i)
      s = pump(h, 100);
    if (!s && !h->configured)
      s = GPUI_NATIVE;
  } else {
    h->configured = 1;
    sync_active_to_window(h);
  }
  if (!s)
    s = create_gpu(h);
  if (s) {
    release_window_slot(h, slot);
    select_window(h, any_live_window(h));
    return -s;
  }
  h->window = next_window++;
  sync_active_to_window(h);
  event(h, 1, 0, 0, 0);
  return h->window;
}
int32_t gpui_create(int32_t token, int32_t w, int32_t hh, const uint8_t *title,
                    int32_t length) {
  return gpui_create_v2(token, w, hh, title, length, 1);
}
int32_t gpui_set_visible(int32_t token, int32_t window, int32_t visible) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (h->state)
    return GPUI_STOPPING;
  if (visible != 0 && visible != 1)
    return GPUI_INVALID;
  struct wl_window *w = h->active_win;
  if (!w)
    return GPUI_STALE;
  if (w->visible == visible)
    return GPUI_OK;
  if (visible) {
    h->xdg = xdg_wm_base_get_xdg_surface(h->shell, h->surface);
    h->toplevel = h->xdg ? xdg_surface_get_toplevel(h->xdg) : NULL;
    if (!h->toplevel) {
      if (h->xdg) {
        xdg_surface_destroy(h->xdg);
        h->xdg = NULL;
      }
      sync_active_to_window(h);
      return GPUI_RESOURCE;
    }
    h->configured = 0;
    xdg_surface_add_listener(h->xdg, &xdg_listener, h);
    xdg_toplevel_add_listener(h->toplevel, &toplevel_listener, h);
    xdg_toplevel_set_title(h->toplevel, w->title ? w->title : "");
    xdg_toplevel_set_app_id(h->toplevel, "gpui.mbt");
    sync_active_to_window(h);
    wl_surface_commit(h->surface);
    s = bounded_sync(h);
    for (int i = 0; i < 30 && !h->configured && !s; ++i)
      s = pump(h, 100);
    if (!s && !h->configured)
      s = GPUI_NATIVE;
    if (s) {
      if (h->toplevel)
        xdg_toplevel_destroy(h->toplevel);
      if (h->xdg)
        xdg_surface_destroy(h->xdg);
      h->toplevel = NULL;
      h->xdg = NULL;
      h->configured = 1;
      sync_active_to_window(h);
      return s;
    }
    w->visible = 1;
    sync_active_to_window(h);
    event(h, 14, 1, 0, 0);
    return h->error;
  } else {
    s = settle_frame(h);
    if (s)
      return s;
    if (h->keyboard_focus_window == window) {
      ime_invalidate(h, 1, 1);
      h->ime.composition_direct_pending = 0;
      reset_direct_text(h, 1, 0);
      h->modifiers = 0;
      h->keyboard_focus_window = 0;
      h->keyboard_focus_current = 0;
      invalidate_input_serial(h, INPUT_SERIAL_KEYBOARD);
    }
    if (h->pointer_focus_window == window) {
      h->pointer_focus_window = 0;
      h->pointer_focus_current = 0;
      h->pointer_inside = 0;
      invalidate_input_serial(h, INPUT_SERIAL_POINTER);
    }
    if (h->toplevel) {
      xdg_toplevel_destroy(h->toplevel);
      h->toplevel = NULL;
    }
    if (h->xdg) {
      xdg_surface_destroy(h->xdg);
      h->xdg = NULL;
    }
    if (h->surface) {
      wl_surface_attach(h->surface, NULL, 0, 0);
      wl_surface_commit(h->surface);
    }
    w->visible = 0;
    h->configured = 1;
    sync_active_to_window(h);
    event(h, 14, 0, 0, 0);
    return h->error;
  }
}
int32_t gpui_close(int32_t token, int32_t window) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!h->keyboard_focus_window || h->keyboard_focus_window == window) {
    ime_invalidate(h, 1, 1);
    cancel_key_repeat(h);
  }
  event(h, 3, 0, 0, 0);
  return h->error;
}
int32_t gpui_destroy(int32_t token, int32_t window) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  struct wl_window *w = find_window_by_id(h, window);
  if (!w) {
    if (h->window && h->window == window) {
      /* Legacy direct-field fixture path */
    } else if (window > 0 && window < next_window) {
      return GPUI_OK;
    } else {
      return GPUI_STALE;
    }
  } else {
    select_window(h, w);
  }
  /* Do not tear EGL/surface resources out from under a submitted buffer. The
   * callback is compositor readiness, not presentation timing, but it gives the
   * first native slice a bounded ownership handoff before native teardown. */
  s = settle_frame(h);
  if (s)
    return s;
  /* Drop old callbacks with their owned payloads before terminal records. */
  int count = h->count, kept = 0;
  for (int i = 0; i < count; ++i) {
    int source = (h->read + i) % QUEUE_CAPACITY;
    int target = (h->read + kept) % QUEUE_CAPACITY;
    if ((int)h->queue[source][1] == window) {
      ime_free_slot(h, source);
      memset(&h->direct_queue[source], 0, sizeof(h->direct_queue[source]));
    } else {
      if (source != target) {
        memcpy(h->queue[target], h->queue[source], sizeof(h->queue[0]));
        h->direct_queue[target] = h->direct_queue[source];
        h->ime_queue[target] = h->ime_queue[source];
        h->ime_queue[source] = NULL;
        memset(&h->direct_queue[source], 0, sizeof(h->direct_queue[source]));
      }
      ++kept;
    }
  }
  h->count = kept;
  if (!w || h->keyboard_focus_window == window)
    ime_invalidate(h, 1, 1);
  event(h, 4, 0, 0, 0);
  if (w) {
    release_window_slot(h, w);
    select_window(h, any_live_window(h));
  } else {
    release_window(h);
  }
  return h->error;
}
int32_t gpui_title(int32_t token, int32_t window, const uint8_t *title,
                   int32_t length) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!title_valid(title, length))
    return GPUI_INVALID;
  char *text = copy_title(title, length);
  if (!text)
    return GPUI_RESOURCE;
  if (h->active_win) {
    free(h->active_win->title);
    h->active_win->title = text;
    if (h->toplevel)
      xdg_toplevel_set_title(h->toplevel, text);
    return GPUI_OK;
  }
  if (h->toplevel)
    xdg_toplevel_set_title(h->toplevel, text);
  free(text);
  return GPUI_OK;
}
int32_t gpui_size(int32_t token, int32_t window, int32_t w, int32_t hh) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!valid_size(w, hh, h->scale))
    return GPUI_INVALID;
  h->width = w;
  h->height = hh;
  apply_size(h);
  if (h->xdg)
    xdg_surface_set_window_geometry(h->xdg, 0, 0, w, hh);
  sync_active_to_window(h);
  event(h, 1, 0, 0, 0);
  return GPUI_OK;
}
int32_t gpui_metrics(int32_t token, int32_t window, double *metrics) {
  struct host *h;
  int s = window_check(token, window, &h);
  if (s)
    return s;
  if (!metrics)
    return GPUI_INVALID;
  metrics[0] = h->width;
  metrics[1] = h->height;
  metrics[2] = h->scale;
  return GPUI_OK;
}
int32_t gpui_output_snapshot_v1(int32_t abi, int32_t token,
                                double *records, int32_t capacity) {
  if (abi != GPUI_OUTPUT_SNAPSHOT_ABI)
    return -GPUI_UNSUPPORTED;
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (!records ||
      capacity < GPUI_OUTPUT_CAPACITY * GPUI_OUTPUT_INFO_FIELDS)
    return -GPUI_INVALID;

  int count = 0;
  for (int i = 0; i < OUTPUT_CAPACITY; ++i) {
    const struct output *output = &h->outputs[i];
    if (!output->proxy)
      continue;
    const struct output_metadata *metadata = &output->committed;
    int has_current_mode =
        (metadata->mode_flags & WL_OUTPUT_MODE_CURRENT) != 0;
    double *record = records + count * GPUI_OUTPUT_INFO_FIELDS;
    record[0] = output->ready ? 1.0 : 0.0;
    record[1] = metadata->geometry_valid ? 1.0 : 0.0;
    record[2] = has_current_mode ? 1.0 : 0.0;
    record[3] = metadata->scale;
    record[4] = metadata->geometry_valid ? metadata->physical_width : 0;
    record[5] = metadata->geometry_valid ? metadata->physical_height : 0;
    record[6] = metadata->geometry_valid ? metadata->subpixel : 0;
    record[7] = metadata->geometry_valid ? metadata->transform : 0;
    record[8] = has_current_mode ? metadata->mode_width : 0;
    record[9] = has_current_mode ? metadata->mode_height : 0;
    record[10] = has_current_mode ? metadata->mode_refresh : 0;
    record[11] = output->entered ? 1.0 : 0.0;
    ++count;
  }
  return count;
}
int32_t gpui_dispatch(int32_t token, int32_t timeout) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (timeout < 0 || timeout > 60000)
    return GPUI_INVALID;
  s = pump_with_repeat_wait(h, h->count || h->state ? 0 : timeout, 1);
  if (!s) {
    s = service_key_repeat(h);
    if (s)
      quiesce_host(h);
  }
  return s;
}
int32_t gpui_next(int32_t token, double *out) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (!out)
    return -GPUI_INVALID;
  if ((h->ime.exhausted && h->ime.ever_enabled) ||
      (h->direct_exhausted && h->direct_ever_enabled))
    return -GPUI_RESOURCE;
  if (h->direct_enabled)
    return -GPUI_UNSUPPORTED;
  for (int i = 0; i < h->count; ++i) {
    int slot = (h->read + i) % QUEUE_CAPACITY;
    if (h->ime_queue[slot] || h->queue[slot][0] >= 20 ||
        h->queue[slot][0] == 13 || h->direct_queue[slot].direct_origin ||
        h->direct_queue[slot].revoked || h->direct_queue[slot].composition_epoch)
      return -GPUI_UNSUPPORTED;
  }
  if (!h->count)
    return 0;
  memcpy(out, h->queue[h->read], sizeof(h->queue[0]));
  h->read = (h->read + 1) % QUEUE_CAPACITY;
  --h->count;
  return 1;
}
static int stale_direct_record(const struct host *h, int slot) {
  double kind = h->queue[slot][0];
  if (kind != 11 && kind != 12 && kind != 13)
    return 0;
  const struct direct_event_meta *meta = &h->direct_queue[slot];
  if (meta->revoked)
    return 1;
  int focus_win =
      h->keyboard_focus_window ? h->keyboard_focus_window : h->window;
  if (meta->composition_epoch &&
      (meta->composition_epoch != h->ime.epoch || !h->ime.composition_enabled ||
       h->queue[slot][1] != focus_win))
    return 1;
  if (h->state != 0 && (meta->direct_origin || h->ime.ever_enabled))
    return 1;
  if (meta->direct_origin && h->direct_exhausted)
    return 1;
  if ((meta->direct_origin || h->direct_enabled) &&
      meta->epoch != h->direct_epoch)
    return 1;
  return meta->direct_origin &&
         (!h->direct_enabled || !h->keyboard_focus_current);
}
static void consume_event(struct host *h) {
  ime_free_slot(h, h->read);
  memset(&h->direct_queue[h->read], 0, sizeof(h->direct_queue[h->read]));
  h->read = (h->read + 1) % QUEUE_CAPACITY;
  --h->count;
}
int32_t gpui_next_v2(int32_t abi, int32_t token, double *out,
                     int32_t out_capacity, uint8_t *text,
                     int32_t text_capacity) {
  if (abi != GPUI_DIRECT_TEXT_ABI)
    return -GPUI_UNSUPPORTED;
  if (!out || out_capacity < 0 || text_capacity < 0 ||
      (!text && text_capacity > 0))
    return -GPUI_INVALID;
  if (out_capacity < 10)
    return -GPUI_RESOURCE;
  struct host *h;
  int status = check(token, &h);
  if (status)
    return -status;
  if ((h->ime.exhausted && h->ime.ever_enabled) ||
      (h->direct_exhausted && h->direct_ever_enabled))
    return -GPUI_RESOURCE;
  if (h->count && (h->ime_queue[h->read] || h->queue[h->read][0] >= 20))
    return -GPUI_UNSUPPORTED;
  int skipped = 0;
  while (skipped < h->count &&
         stale_direct_record(h, (h->read + skipped) % QUEUE_CAPACITY))
    ++skipped;
  if (skipped == h->count) {
    while (h->count)
      consume_event(h);
    return 0;
  }
  int slot = (h->read + skipped) % QUEUE_CAPACITY;
  if (h->ime_queue[slot] || h->queue[slot][0] >= 20)
    return -GPUI_UNSUPPORTED;
  const struct direct_event_meta *meta = &h->direct_queue[slot];
  if (h->queue[slot][0] == 13) {
    if (meta->text_length <= 0 ||
        meta->text_length > GPUI_DIRECT_TEXT_MAX_BYTES ||
        h->queue[slot][8] != meta->text_length ||
        !direct_utf8_valid(meta->text, meta->text_length))
      return -GPUI_INVALID;
    if (text_capacity < meta->text_length)
      return -GPUI_RESOURCE;
  }
  memcpy(out, h->queue[slot], sizeof(h->queue[slot]));
  if (h->queue[slot][0] == 13)
    memcpy(text, meta->text, (size_t)meta->text_length);
  for (int i = 0; i <= skipped; ++i)
    consume_event(h);
  return 1;
}
#include "ime_reader.inc.c"

int32_t gpui_direct_keyboard_text_mode(int32_t token, int32_t window,
                                      int32_t enabled) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return status;
  if (enabled != 0 && enabled != 1)
    return GPUI_INVALID;
  if (h->direct_exhausted || (h->ime.exhausted && h->ime.ever_enabled))
    return GPUI_RESOURCE;
  if (!enabled) h->ime.composition_direct_pending = 0;
  if (enabled && h->ime.composition_stopping &&
      !h->ime.composition_enabled && !h->ime.requested &&
      h->ime.phase == IME_DEACTIVATING) {
    if (h->state) return GPUI_STOPPING;
    if (!h->keyboard_focus_current ||
        (h->keyboard_focus_window && h->keyboard_focus_window != window))
      return GPUI_UNSUPPORTED;
    status = require_direct_keyboard(h);
    if (status) return status;
    h->ime.composition_direct_pending = 1;
    return GPUI_OK;
  }
  if (enabled) {
    if (h->ime.composition_enabled || h->ime.requested || h->ime.phase != IME_INACTIVE)
      return GPUI_BUSY;
    if (h->state != 0)
      return GPUI_STOPPING;
    if (!h->keyboard_focus_current ||
        (h->keyboard_focus_window && h->keyboard_focus_window != window))
      return GPUI_UNSUPPORTED;
    status = require_direct_keyboard(h);
    if (status)
      return status;
  }
  status = advance_direct_epoch(h);
  if (status)
    return status;
  h->direct_enabled = enabled;
  if (enabled)
    h->direct_ever_enabled = 1;
  return GPUI_OK;
}
int32_t gpui_direct_keyboard_text_epoch(int32_t token, int32_t window) {
  struct host *h;
  int status = window_check(token, window, &h);
  if (status)
    return -status;
  if (h->direct_exhausted)
    return -GPUI_RESOURCE;
  if (h->state != 0)
    return -GPUI_STOPPING;
  if (!h->direct_enabled || !h->keyboard_focus_current ||
      (h->keyboard_focus_window && h->keyboard_focus_window != window))
    return -GPUI_UNSUPPORTED;
  return h->direct_epoch;
}
int32_t gpui_direct_keyboard_text_active(int32_t token) {
  struct host *h;
  int status = check(token, &h);
  return status ? -status : h->state == 0 && h->direct_enabled;
}
static int submit_frame(struct host *h) {
  if (h->active_win && !h->active_win->visible) {
    glFinish();
    event(h, 5, 0, 0, 0);
    return GPUI_OK;
  }
  h->frame = wl_surface_frame(h->surface);
  wl_callback_add_listener(h->frame, &frame_listener, h);
  if (!eglSwapBuffers(h->egl, h->egl_surface)) {
    wl_callback_destroy(h->frame);
    h->frame = NULL;
    return eglGetError() == EGL_CONTEXT_LOST ? GPUI_DEVICE_LOST
                                             : GPUI_SURFACE_LOST;
  }
  sync_active_to_window(h);
  return GPUI_OK;
}
#define GPUI_RENDER_EXPORT(name) gpui_##name
#include "../platform/linux_renderer/frame.inc.c"
#undef GPUI_RENDER_EXPORT
int32_t gpui_recover(int32_t token, int32_t window) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (window <= 0)
    return GPUI_STALE;
  struct wl_window *target = find_window_by_id(h, window);
  if (target)
    (void)select_window(h, target);
  else if (!h->window || h->window != window)
    return GPUI_STALE;
  if (h->state)
    return GPUI_STOPPING;
  target = h->active_win;
  sync_active_to_window(h);
  for (int i = 0; i < MAX_WL_WINDOWS; ++i) {
    if (h->windows[i].frame) {
      wl_callback_destroy(h->windows[i].frame);
      h->windows[i].frame = NULL;
    }
  }
  if (h->frame) {
    if (!target)
      wl_callback_destroy(h->frame);
    h->frame = NULL;
  }
  release_gpu(h);
  int recovered_any = 0;
  for (int i = 0; i < MAX_WL_WINDOWS; ++i) {
    if (h->windows[i].id) {
      recovered_any = 1;
      select_window(h, &h->windows[i]);
      s = create_gpu(h);
      if (s) {
        release_gpu(h);
        if (target)
          select_window(h, target);
        return s;
      }
    }
  }
  if (!recovered_any) {
    s = create_gpu(h);
    if (s)
      release_gpu(h);
    return s;
  }
  if (target)
    return select_window(h, target);
  return GPUI_OK;
}
int32_t gpui_capability(int32_t token, int32_t capability) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (capability == 1)
    return h->data_device && h->data_manager ? GPUI_OK : GPUI_UNSUPPORTED;
  if (capability == 2)
    return h->pointer && h->cursor_surface && h->cursors[0] && h->cursors[1] &&
                   h->cursors[2]
               ? GPUI_OK
               : GPUI_UNSUPPORTED;
  if (capability == 3)
    return require_direct_keyboard(h);
  return GPUI_UNSUPPORTED;
}
int32_t gpui_read_clipboard(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  free(h->clipboard_result);
  h->clipboard_result = NULL;
  h->clipboard_result_length = 0;
  if (!h->window || !h->data_device || !h->selection_offer)
    return GPUI_UNSUPPORTED;
  const char *mime = h->clipboard_has_utf8
                         ? "text/plain;charset=utf-8"
                         : (h->clipboard_has_plain ? "text/plain" : NULL);
  if (!mime)
    return GPUI_UNSUPPORTED;
  int descriptors[2];
  if (pipe(descriptors) != 0)
    return GPUI_RESOURCE;
  if (fcntl(descriptors[0], F_SETFD, FD_CLOEXEC) < 0 ||
      fcntl(descriptors[1], F_SETFD, FD_CLOEXEC) < 0) {
    close(descriptors[0]);
    close(descriptors[1]);
    return GPUI_NATIVE;
  }
  int flags = fcntl(descriptors[0], F_GETFL);
  if (flags < 0 || fcntl(descriptors[0], F_SETFL, flags | O_NONBLOCK) < 0) {
    close(descriptors[0]);
    close(descriptors[1]);
    return GPUI_NATIVE;
  }
  wl_data_offer_receive(h->selection_offer, mime, descriptors[1]);
  close(descriptors[1]);
  if (wl_display_flush(h->display) < 0 && errno != EAGAIN) {
    close(descriptors[0]);
    return display_failure(h, "clipboard_flush");
  }
  uint8_t *bytes = malloc((size_t)CLIPBOARD_LIMIT + 1);
  if (!bytes) {
    close(descriptors[0]);
    return GPUI_RESOURCE;
  }
  int64_t start = monotonic_milliseconds();
  if (start < 0) {
    free(bytes);
    close(descriptors[0]);
    return GPUI_NATIVE;
  }
  size_t length = 0;
  int complete = 0;
  while (!complete) {
    for (;;) {
      ssize_t count = read(descriptors[0], bytes + length,
                           (size_t)CLIPBOARD_LIMIT + 1 - length);
      if (count > 0) {
        length += (size_t)count;
        if (length > CLIPBOARD_LIMIT) {
          close(descriptors[0]);
          free(bytes);
          return GPUI_RESOURCE;
        }
      } else if (count == 0) {
        complete = 1;
        break;
      } else if (errno == EINTR) {
        continue;
      } else if (errno == EAGAIN || errno == EWOULDBLOCK) {
        break;
      } else {
        close(descriptors[0]);
        free(bytes);
        return GPUI_NATIVE;
      }
    }
    if (complete)
      break;
    int64_t now = monotonic_milliseconds();
    if (now < 0 || now - start >= CLIPBOARD_TIMEOUT_MS) {
      close(descriptors[0]);
      free(bytes);
      return GPUI_BUSY;
    }
    s = pump(h, 10);
    if (s) {
      close(descriptors[0]);
      free(bytes);
      return s;
    }
  }
  close(descriptors[0]);
  h->clipboard_result = bytes;
  h->clipboard_result_length = length;
  return GPUI_OK;
}
int32_t gpui_clipboard_length(int32_t token) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return -s;
  if (!h->clipboard_result || h->clipboard_result_length > INT_MAX)
    return -GPUI_STALE;
  return (int32_t)h->clipboard_result_length;
}
int32_t gpui_clipboard_copy(int32_t token, uint8_t *bytes, int32_t capacity) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (!h->clipboard_result || capacity < 0 ||
      (size_t)capacity < h->clipboard_result_length ||
      (h->clipboard_result_length && !bytes))
    return GPUI_INVALID;
  if (h->clipboard_result_length)
    memcpy(bytes, h->clipboard_result, h->clipboard_result_length);
  return GPUI_OK;
}
int32_t gpui_write_clipboard(int32_t token, const uint8_t *bytes,
                             int32_t length) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (h->state)
    return GPUI_STOPPING;
  if (!h->window || !h->data_device || !h->data_manager)
    return GPUI_UNSUPPORTED;
  if (!has_input_serial(h))
    return GPUI_UNSUPPORTED;
  if (length < 0 || length > CLIPBOARD_LIMIT || (length && !bytes) ||
      (length && memchr(bytes, 0, (size_t)length)))
    return length > CLIPBOARD_LIMIT ? GPUI_RESOURCE : GPUI_INVALID;
  size_t source_count = 0;
  for (struct clipboard_source *item = h->sources; item; item = item->next)
    ++source_count;
  if (source_count >= 16)
    return GPUI_BUSY;
  struct clipboard_source *source = calloc(1, sizeof(*source));
  if (!source)
    return GPUI_RESOURCE;
  source->bytes = malloc(length ? (size_t)length : 1);
  if (!source->bytes) {
    free(source);
    return GPUI_RESOURCE;
  }
  if (length)
    memcpy(source->bytes, bytes, (size_t)length);
  source->length = (size_t)length;
  source->host = h;
  source->proxy = wl_data_device_manager_create_data_source(h->data_manager);
  if (!source->proxy) {
    free(source->bytes);
    free(source);
    return GPUI_RESOURCE;
  }
  wl_data_source_add_listener(source->proxy, &source_listener, source);
  wl_data_source_offer(source->proxy, "text/plain;charset=utf-8");
  wl_data_source_offer(source->proxy, "text/plain");
  source->next = h->sources;
  h->sources = source;
  wl_data_device_set_selection(h->data_device, source->proxy, h->input_serial);
  if (wl_display_flush(h->display) < 0 && errno != EAGAIN)
    return display_failure(h, "clipboard_set_selection");
  return GPUI_OK;
}
int32_t gpui_set_cursor(int32_t token, int32_t cursor) {
  struct host *h;
  int s = check(token, &h);
  if (s)
    return s;
  if (!h->window)
    return GPUI_UNSUPPORTED;
  if (cursor < 0 || cursor >= 3)
    return GPUI_INVALID;
  return apply_cursor(h, cursor);
}
#endif
