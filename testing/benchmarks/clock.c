#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>

int64_t gpui_bench_now_ns(void) {
  static LARGE_INTEGER freq;
  if (freq.QuadPart == 0) {
    if (!QueryPerformanceFrequency(&freq) || freq.QuadPart <= 0) {
      return -1;
    }
  }
  LARGE_INTEGER count;
  if (!QueryPerformanceCounter(&count)) {
    return -1;
  }
  uint64_t ticks = (uint64_t)count.QuadPart;
  uint64_t hz = (uint64_t)freq.QuadPart;
  uint64_t secs = ticks / hz;
  uint64_t rem = ticks % hz;
  uint64_t ns = secs * 1000000000ULL + (rem * 1000000000ULL) / hz;
  return ns > (uint64_t)INT64_MAX ? -1 : (int64_t)ns;
}
#else
#define _POSIX_C_SOURCE 200809L
#include <limits.h>
#include <stdint.h>
#include <time.h>

static int64_t bench_checked_ns(struct timespec value) {
  if (value.tv_sec < 0 || value.tv_nsec < 0 || value.tv_nsec >= 1000000000L ||
      (uint64_t)value.tv_sec >
          (uint64_t)(INT64_MAX - value.tv_nsec) / 1000000000ULL) {
    return -1;
  }
  return (int64_t)value.tv_sec * 1000000000LL + value.tv_nsec;
}

int64_t gpui_bench_now_ns(void) {
  struct timespec value;
  return clock_gettime(CLOCK_MONOTONIC, &value) == 0 ? bench_checked_ns(value)
                                                     : -1;
}
#endif
