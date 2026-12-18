#include "abi.h"
#include "accessibility_abi.h"
#ifdef __APPLE__
#include <dlfcn.h>
#include <stdlib.h>
#include <pthread.h>
#include <mach-o/dyld.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
static const GpuiApi *api;
static void *library;
static int load(void) {
  if (!pthread_main_np()) return 18;
  if (api) return 0;
  const char *path = getenv("GPUI_MACOS_LIBRARY");
  char bundled[PATH_MAX];
  if (!path || !*path) {
    uint32_t size = sizeof(bundled);
    if (_NSGetExecutablePath(bundled, &size)) return 14;
    char *slash = strrchr(bundled, '/');
    if (!slash) return 14;
    *slash = '\0';
    size_t used = strlen(bundled);
    if (snprintf(bundled + used, sizeof(bundled)-used, "/../Frameworks/libgpui_macos.dylib") >= (int)(sizeof(bundled)-used)) return 14;
    path = bundled;
  }
  library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
  if (!library) return 14;
  const GpuiApi *(*get_api)(void) = dlsym(library, "gpui_macos_api_v1");
  const GpuiApi *candidate = get_api ? get_api() : NULL;
  if (!candidate || candidate->abi_version != 1 || candidate->struct_size != sizeof(GpuiApi)) {
    dlclose(library); library = NULL; return 20;
  }
  api = candidate;
  return 0;
}
int32_t gpui_call(int32_t op, int64_t token, double x, double y, const uint8_t *bytes, int32_t length) {
  int status = load();
  return status ? status : api->call(op, token, x, y, bytes, length);
}
int32_t gpui_macos_ax_publish(int64_t window, int64_t binding,
                              const uint8_t *bytes, int32_t length,
                              int64_t *output) {
  int status = load();
  if (status) return status;
  int32_t (*publish)(int64_t, int64_t, const uint8_t *, int32_t, int64_t *) =
      dlsym(library, "gpui_macos_ax_publish_v1");
  return publish ? publish(window, binding, bytes, length, output) : 9;
}
int32_t gpui_macos_ax_publish_field(int64_t window, int64_t binding,
                                    const uint8_t *bytes, int32_t length,
                                    int64_t *output) {
  int status = load();
  if (status) return status;
  int32_t (*publish)(int64_t, int64_t, const uint8_t *, int32_t, int64_t *) =
      dlsym(library, "gpui_macos_ax_publish_field_v1");
  return publish ? publish(window, binding, bytes, length, output) : 9;
}
int32_t gpui_macos_ax_publish_dialog(int64_t window, int64_t binding,
                                     const uint8_t *bytes, int32_t length,
                                     int64_t *output) {
  int status = load();
  if (status) return status;
  int32_t (*publish)(int64_t, int64_t, const uint8_t *, int32_t, int64_t *) =
      dlsym(library, "gpui_macos_ax_publish_dialog_v1");
  return publish ? publish(window, binding, bytes, length, output) : 9;
}
int32_t gpui_macos_ax_revoke(int64_t window, int64_t binding) {
  int status = load();
  if (status) return status;
  int32_t (*revoke)(int64_t, int64_t) =
      dlsym(library, "gpui_macos_ax_revoke_v1");
  return revoke ? revoke(window, binding) : 9;
}
int32_t gpui_macos_ax_revoke_field(int64_t window, int64_t binding) {
  int status = load();
  if (status) return status;
  int32_t (*revoke)(int64_t, int64_t) =
      dlsym(library, "gpui_macos_ax_revoke_field_v1");
  return revoke ? revoke(window, binding) : 9;
}
int32_t gpui_macos_ax_revoke_dialog(int64_t window, int64_t binding) {
  int status = load();
  if (status) return status;
  int32_t (*revoke)(int64_t, int64_t) =
      dlsym(library, "gpui_macos_ax_revoke_dialog_v1");
  return revoke ? revoke(window, binding) : 9;
}
int32_t gpui_macos_ax_take_request(int64_t window, int64_t *output) {
  int status = load();
  if (status) return status;
  int32_t (*take)(int64_t, int64_t *) =
      dlsym(library, "gpui_macos_ax_take_request_v1");
  return take ? take(window, output) : 9;
}
int32_t gpui_macos_display_snapshot(int64_t host, double *records,
                                    int32_t capacity) {
  int status = load();
  if (status) return -status;
  int32_t (*read)(int64_t, double *, int32_t) =
      dlsym(library, "gpui_macos_display_snapshot_v1");
  return read ? read(host, records, capacity) : -9;
}
int64_t gpui_integer(int32_t field) { return api && pthread_main_np() ? api->integer(field) : 0; }
double gpui_number(int32_t field) { return api && pthread_main_np() ? api->number(field) : 0; }
int32_t gpui_macos_text_session(int32_t op, int64_t window, int64_t epoch,
                                double *fields, const uint8_t *bytes,
                                int32_t length) {
  int status = load();
  if (status) return status;
  int32_t (*session)(int32_t, int64_t, int64_t, double *, const uint8_t *, int32_t) =
      dlsym(library, "gpui_macos_text_session_v1");
  return session ? session(op, window, epoch, fields, bytes, length) : 9;
}
int32_t gpui_macos_text_next(int64_t window, int64_t epoch, int32_t timeout_ms,
                             double *fields, uint8_t *payload, int32_t capacity) {
  int status = load();
  if (status) return status;
  int32_t (*next)(int64_t, int64_t, int32_t, double *, uint8_t *, int32_t) =
      dlsym(library, "gpui_macos_text_next_v1");
  return next ? next(window, epoch, timeout_ms, fields, payload, capacity) : 9;
}
int32_t gpui_macos_text_available(void) {
  if (load()) return 0;
  return dlsym(library, "gpui_macos_text_session_v1") &&
         dlsym(library, "gpui_macos_text_next_v1") ? 1 : 0;
}
int32_t gpui_macos_frame_metrics(int64_t window, double *output) {
  int status = load();
  if (status) return status;
  int32_t (*read)(int64_t, double *) = dlsym(library, "gpui_macos_test_frame_meta_v1");
  return read ? read(window, output) : 9;
}
int32_t gpui_macos_frame_copy(int64_t window, uint8_t *output, int32_t capacity) {
  int status = load();
  if (status) return status;
  int32_t (*read)(int64_t, uint8_t *, int32_t) = dlsym(library, "gpui_macos_test_frame_copy_v1");
  return read ? read(window, output, capacity) : 9;
}
int32_t gpui_macos_test_post_click(int64_t window, double x, double y) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t, double, double) = dlsym(library, "gpui_macos_test_post_click_v1");
  return post ? post(window, x, y) : 9;
}
int32_t gpui_macos_test_post_click_count(int64_t window, double x, double y,
                                         int32_t click_count) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t, double, double, int32_t) =
      dlsym(library, "gpui_macos_test_post_click_count_v1");
  return post ? post(window, x, y, click_count) : 9;
}
int32_t gpui_macos_test_post_key(int64_t window, int32_t key_code,
                                  int32_t modifiers, const uint8_t *text,
                                  int32_t text_length) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t, int32_t, int32_t, const uint8_t *, int32_t) =
      dlsym(library, "gpui_macos_test_post_key_v1");
  return post ? post(window, key_code, modifiers, text, text_length) : 9;
}
int32_t gpui_macos_test_post_key_event(int64_t window, int32_t is_key_up,
                                        int32_t is_repeat, int32_t key_code,
                                        int32_t modifiers, const uint8_t *text,
                                        int32_t text_length) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t, int32_t, int32_t, int32_t, int32_t, const uint8_t *,
                  int32_t) = dlsym(library, "gpui_macos_test_post_key_event_v1");
  return post ? post(window, is_key_up, is_repeat, key_code, modifiers, text,
                     text_length)
              : 9;
}
int32_t gpui_macos_text_caret_screen(int64_t window, double *output) {
  int status = load();
  if (status) return status;
  int32_t (*read)(int64_t, double *) =
      dlsym(library, "gpui_macos_text_caret_screen_v1");
  return read ? read(window, output) : 9;
}
int32_t gpui_macos_test_post_escape(int64_t window) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t) = dlsym(library, "gpui_macos_test_post_escape_v1");
  return post ? post(window) : 9;
}
int32_t gpui_macos_test_post_composition(int64_t window, int32_t kind,
                                          int32_t cursor, const uint8_t *text,
                                          int32_t text_length) {
  int status = load();
  if (status) return status;
  int32_t (*post)(int64_t, int32_t, int32_t, const uint8_t *, int32_t) =
      dlsym(library, "gpui_macos_test_post_composition_v1");
  return post ? post(window, kind, cursor, text, text_length) : 9;
}
int32_t gpui_macos_present_scene(int64_t host, int64_t window, int32_t abi, int32_t capture, const uint8_t *bytes, int32_t length) {
  int status = load();
  if (status) return status;
  int32_t (*entry)(int64_t host, int64_t window, int32_t abi, int32_t capture, const uint8_t *bytes, int32_t length) = dlsym(library, "gpui_macos_present_scene_v1");
  return entry ? entry(host, window, abi, capture, bytes, length) : 9;
}
int32_t gpui_macos_upload_image(int64_t host, int64_t resource, int32_t index, int32_t width, int32_t height, const uint8_t *bytes, int32_t length) {
  int status = load();
  if (status) return status;
  int32_t (*entry)(int64_t host, int64_t resource, int32_t index, int32_t width, int32_t height, const uint8_t *bytes, int32_t length) = dlsym(library, "gpui_macos_upload_image_v1");
  return entry ? entry(host, resource, index, width, height, bytes, length) : 9;
}
int32_t gpui_macos_release_image(int64_t host, int64_t resource) {
  int status = load();
  if (status) return status;
  int32_t (*entry)(int64_t host, int64_t resource) = dlsym(library, "gpui_macos_release_image_v1");
  return entry ? entry(host, resource) : 9;
}
int32_t gpui_macos_capture_metrics(int64_t host, int64_t window, int32_t *output) {
  int status = load();
  if (status) return status;
  int32_t (*entry)(int64_t host, int64_t window, int32_t *output) = dlsym(library, "gpui_macos_capture_metrics_v1");
  return entry ? entry(host, window, output) : 9;
}
int32_t gpui_macos_capture_copy(int64_t host, int64_t window, uint8_t *output, int32_t capacity) {
  int status = load();
  if (status) return status;
  int32_t (*entry)(int64_t host, int64_t window, uint8_t *output, int32_t capacity) = dlsym(library, "gpui_macos_capture_copy_v1");
  return entry ? entry(host, window, output, capacity) : 9;
}

#else
int32_t gpui_call(int32_t op, int64_t token, double x, double y, const uint8_t *bytes, int32_t length) {
  (void)op; (void)token; (void)x; (void)y; (void)bytes; (void)length; return 9;
}
int64_t gpui_integer(int32_t field) { (void)field; return 0; }
double gpui_number(int32_t field) { (void)field; return 0; }
int32_t gpui_macos_ax_publish(int64_t window, int64_t binding,
                              const uint8_t *bytes, int32_t length,
                              int64_t *output) {
  (void)window; (void)binding; (void)bytes; (void)length; (void)output;
  return 9;
}
int32_t gpui_macos_ax_publish_field(int64_t window, int64_t binding,
                                    const uint8_t *bytes, int32_t length,
                                    int64_t *output) {
  (void)window; (void)binding; (void)bytes; (void)length; (void)output;
  return 9;
}
int32_t gpui_macos_ax_publish_dialog(int64_t window, int64_t binding,
                                     const uint8_t *bytes, int32_t length,
                                     int64_t *output) {
  (void)window; (void)binding; (void)bytes; (void)length; (void)output;
  return 9;
}
int32_t gpui_macos_ax_revoke(int64_t window, int64_t binding) {
  (void)window; (void)binding; return 9;
}
int32_t gpui_macos_ax_revoke_field(int64_t window, int64_t binding) {
  (void)window; (void)binding; return 9;
}
int32_t gpui_macos_ax_revoke_dialog(int64_t window, int64_t binding) {
  (void)window; (void)binding; return 9;
}
int32_t gpui_macos_ax_take_request(int64_t window, int64_t *output) {
  (void)window; (void)output; return 9;
}
int32_t gpui_macos_display_snapshot(int64_t host, double *records,
                                    int32_t capacity) {
  (void)host; (void)records; (void)capacity; return -9;
}
int32_t gpui_macos_frame_metrics(int64_t window, double *output) { (void)window; (void)output; return 9; }
int32_t gpui_macos_frame_copy(int64_t window, uint8_t *output, int32_t capacity) { (void)window; (void)output; (void)capacity; return 9; }
int32_t gpui_macos_test_post_click(int64_t window, double x, double y) { (void)window; (void)x; (void)y; return 9; }
int32_t gpui_macos_test_post_click_count(int64_t window, double x, double y, int32_t click_count) {
  (void)window; (void)x; (void)y; (void)click_count; return 9;
}
int32_t gpui_macos_test_post_key(int64_t window, int32_t key_code,
                                  int32_t modifiers, const uint8_t *text,
                                  int32_t text_length) {
  (void)window; (void)key_code; (void)modifiers; (void)text; (void)text_length;
  return 9;
}
int32_t gpui_macos_test_post_key_event(int64_t window, int32_t is_key_up,
                                        int32_t is_repeat, int32_t key_code,
                                        int32_t modifiers, const uint8_t *text,
                                        int32_t text_length) {
  (void)window; (void)is_key_up; (void)is_repeat; (void)key_code;
  (void)modifiers; (void)text; (void)text_length;
  return 9;
}
int32_t gpui_macos_text_caret_screen(int64_t window, double *output) {
  (void)window; (void)output; return 9;
}
int32_t gpui_macos_test_post_escape(int64_t window) { (void)window; return 9; }
int32_t gpui_macos_test_post_composition(int64_t window, int32_t kind,
                                          int32_t cursor, const uint8_t *text,
                                          int32_t text_length) {
  (void)window; (void)kind; (void)cursor; (void)text; (void)text_length;
  return 9;
}
int32_t gpui_macos_text_session(int32_t op, int64_t window, int64_t epoch,
                                double *fields, const uint8_t *bytes,
                                int32_t length) {
  (void)op; (void)window; (void)epoch; (void)fields; (void)bytes; (void)length;
  return 9;
}
int32_t gpui_macos_text_next(int64_t window, int64_t epoch, int32_t timeout_ms,
                             double *fields, uint8_t *payload,
                             int32_t capacity) {
  (void)window; (void)epoch; (void)timeout_ms; (void)fields; (void)payload;
  (void)capacity;
  return 9;
}
int32_t gpui_macos_text_available(void) { return 0; }
int32_t gpui_macos_present_scene(int64_t host, int64_t window, int32_t abi, int32_t capture, const uint8_t *bytes, int32_t length) {
  (void)host; (void)window; (void)abi; (void)capture; (void)bytes; (void)length; return 9;
}
int32_t gpui_macos_upload_image(int64_t host, int64_t resource, int32_t index, int32_t width, int32_t height, const uint8_t *bytes, int32_t length) {
  (void)host; (void)resource; (void)index; (void)width; (void)height; (void)bytes; (void)length; return 9;
}
int32_t gpui_macos_release_image(int64_t host, int64_t resource) {
  (void)host; (void)resource; return 9;
}
int32_t gpui_macos_capture_metrics(int64_t host, int64_t window, int32_t *output) {
  (void)host; (void)window; (void)output; return 9;
}
int32_t gpui_macos_capture_copy(int64_t host, int64_t window, uint8_t *output, int32_t capacity) {
  (void)host; (void)window; (void)output; (void)capacity; return 9;
}
#endif
