#ifndef GPUI_HEADLESS_EGL_BACKEND_H
#define GPUI_HEADLESS_EGL_BACKEND_H
#include <stdint.h>
/* Private, versioned ABI for the displayless multi-window Linux EGL/GLES2
 * backend. All buffers are borrowed only for the call. Tokens are monotonic
 * integers resolved internally, never pointers. Owner-thread only. */
#define GPUI_HEADLESS_EGL_ABI 1
#include "../platform/linux_renderer/abi.h"
int32_t gpui_headless_egl_start(int32_t abi);
int32_t gpui_headless_egl_stop(int32_t host);
int32_t gpui_headless_egl_wake(int32_t host);
int32_t gpui_headless_egl_exit(int32_t host);
int32_t gpui_headless_egl_state(int32_t host);
int32_t gpui_headless_egl_create(int32_t host, int32_t width, int32_t height,
                                 const uint8_t *title, int32_t length);
int32_t gpui_headless_egl_create_v2(int32_t host, int32_t width, int32_t height,
                                    const uint8_t *title, int32_t length,
                                    int32_t visible);
int32_t gpui_headless_egl_close(int32_t host, int32_t window);
int32_t gpui_headless_egl_destroy(int32_t host, int32_t window);
int32_t gpui_headless_egl_title(int32_t host, int32_t window,
                                const uint8_t *title, int32_t length);
int32_t gpui_headless_egl_set_visible(int32_t host, int32_t window,
                                      int32_t visible);
int32_t gpui_headless_egl_size(int32_t host, int32_t window, int32_t width,
                               int32_t height);
int32_t gpui_headless_egl_metrics(int32_t host, int32_t window,
                                  double *metrics);
int32_t gpui_headless_egl_dispatch(int32_t host, int32_t timeout_ms);
int32_t gpui_headless_egl_next(int32_t host, double *event);
int32_t gpui_headless_egl_present(int32_t host, int32_t window,
                                  const double *data, int32_t length);
int32_t gpui_headless_egl_present_v2(int32_t abi, int32_t host, int32_t window,
                                     const double *data, int32_t length,
                                     const uint8_t *text, int32_t text_length);
int32_t gpui_headless_egl_present_v3(int32_t abi, int32_t host, int32_t window,
                                     const double *data, int32_t length,
                                     const uint8_t *text, int32_t text_length);
int32_t gpui_headless_egl_present_v4(int32_t abi, int32_t host, int32_t window,
                                     const double *data, int32_t length,
                                     const uint8_t *text, int32_t text_length);
int32_t gpui_headless_egl_present_v5(int32_t abi, int32_t host, int32_t window,
                                     const double *data, int32_t length,
                                     const uint8_t *text, int32_t text_length);
int32_t gpui_headless_egl_present_v6(int32_t abi, int32_t host, int32_t window,
                                     const double *data, int32_t length,
                                     const uint8_t *text, int32_t text_length);
int32_t gpui_headless_egl_present_capture_v6(int32_t abi, int32_t host,
                                             int32_t window, const double *data,
                                             int32_t length,
                                             const uint8_t *text,
                                             int32_t text_length);
int32_t gpui_headless_egl_upload_image_v1(int32_t host, int32_t resource_id_lo,
                                          int32_t resource_id_hi,
                                          int32_t frame_index, int32_t width,
                                          int32_t height, const uint8_t *rgba,
                                          int32_t length);
int32_t gpui_headless_egl_release_image_v1(int32_t host, int32_t resource_id_lo,
                                           int32_t resource_id_hi);
int32_t gpui_headless_egl_capture_frame_metrics_v1(int32_t host, int32_t window,
                                                   double *output);
int32_t gpui_headless_egl_capture_frame_copy_v1(int32_t host, int32_t window,
                                                uint8_t *output,
                                                int32_t capacity);
int32_t gpui_headless_egl_test_frame_metrics_v1(int32_t host, int32_t window,
                                                double *output);
int32_t gpui_headless_egl_test_frame_copy_v1(int32_t host, int32_t window,
                                             uint8_t *output, int32_t capacity);
int32_t gpui_headless_egl_recover(int32_t host, int32_t window);
int32_t gpui_headless_egl_capability(int32_t host, int32_t capability);
#endif
