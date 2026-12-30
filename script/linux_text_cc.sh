#!/bin/sh
# Compile Linux text FFI files with distro pkg-config discovery.
#
# Compiler: GPUI_LINUX_TEXT_CC, then CC, then cc. A value that names an
# existing file is one word, so paths with spaces keep working; any other value
# is split on whitespace, which keeps the conventional `ccache cc` form.
# Discovery: PKG_CONFIG, then pkg-config. Same word rules.
set -u
set -f

compiler=${GPUI_LINUX_TEXT_CC-${CC-cc}}
discovery=${PKG_CONFIG-pkg-config}
host_os=${GPUI_LINUX_TEXT_HOST_OS-$(uname -s)}

if [ -z "$compiler" ]; then
  printf '%s\n' "GPUI_LINUX_TEXT_CC must name a compiler" >&2
  exit 2
fi

if [ "$host_os" = "Darwin" ]; then
  # On macOS, Linux-only Wayland/EGL/xkb/Pango flags must not leak into the
  # linker when compiling or linking packages that depend on Linux stubs.
  exec_darwin() {
    set -- ${CPPFLAGS:-} "$@" ${CFLAGS:-} ${LDFLAGS:-}
    if [ -f "$compiler" ]; then
      exec "$compiler" "$@"
    else
      exec $compiler "$@"
    fi
  }
  n=$#
  while [ "$n" -gt 0 ]; do
    arg=$1
    shift
    case "$arg" in
      -lwayland-client|-lwayland-cursor|-lwayland-egl|-lEGL|-lGLESv2|-lxkbcommon)
        ;;
      *)
        set -- "$@" "$arg"
        ;;
    esac
    n=$((n - 1))
  done
  exec_darwin "$@"
fi

discovery_missing() {
  printf '%s\n' "Linux text measurement requires pkg-config metadata for pangoft2 and fontconfig. Install the development packages first." >&2
  exit 2
}

if [ -z "$discovery" ]; then
  discovery_missing
fi

command_exists() {
  if [ -f "$1" ]; then
    return 0
  fi
  command -v "${1%% *}" >/dev/null 2>&1
}

run_discovery() {
  if [ -f "$discovery" ]; then
    "$discovery" "$@"
  else
    $discovery "$@"
  fi
}

command_exists "$discovery" || discovery_missing

version_stderr=$(run_discovery --atleast-version=1.50 pangoft2 2>&1 >/dev/null)
version_status=$?
if [ "$version_status" -ne 0 ]; then
  printf '%s\n' "Linux grayscale text requires PangoFT2 1.50 or newer (for shaped glyph color metadata)." >&2
  if [ -n "$version_stderr" ]; then
    printf '%s\n' "$version_stderr" >&2
  fi
  exit 2
fi

cflags=$(run_discovery --cflags pangoft2 fontconfig)
cflags_status=$?
if [ "$cflags_status" -ne 0 ]; then
  printf '%s\n' "Linux text measurement requires pkg-config metadata for pangoft2 and fontconfig. Install the development packages first." >&2
  run_discovery --cflags pangoft2 fontconfig >/dev/null
  exit 2
fi
libs=$(run_discovery --libs pangoft2 fontconfig)

# Discover optional Wayland/EGL/GLES2/xkbcommon libraries only when linking
# Ubuntu targets on Linux where libwayland-dev is installed. Never fail on
# Linux environments without libwayland-dev, and strip -lwayland-* when absent.
is_compile_only=0
wants_ubuntu_wayland=0
has_wayland_flag=0
for arg in "$@"; do
  case "$arg" in
    -c|-E|-S|-M|-MM) is_compile_only=1 ;;
    -lwayland-client|-lwayland-cursor|-lwayland-egl|-lEGL|-lGLESv2|-lxkbcommon) has_wayland_flag=1 ;;
    */_build/*/ubuntu/*|_build/*/ubuntu/*|ubuntu/*.o|*/ubuntu.o|*/ubuntu_*.o|ubuntu.o|ubuntu_*.o) wants_ubuntu_wayland=1 ;;
  esac
done

wayland_libs=""
wayland_available=0
if [ "$is_compile_only" -eq 0 ] && [ "$wants_ubuntu_wayland" -eq 1 -o "$has_wayland_flag" -eq 1 ]; then
  if run_discovery --exists wayland-client wayland-cursor wayland-egl egl glesv2 xkbcommon 2>/dev/null; then
    wayland_available=1
    if [ "$has_wayland_flag" -eq 0 ]; then
      wayland_libs=$(run_discovery --libs wayland-client wayland-cursor wayland-egl egl glesv2 xkbcommon)
    fi
  fi
fi

# Keep the argument order the previous wrapper used: discovered cflags, the
# caller's flags, then the project's CFLAGS/LDFLAGS and the discovered libs.
main() {
  if [ "$is_compile_only" -eq 0 ] && [ "$has_wayland_flag" -eq 1 ] && [ "$wayland_available" -eq 0 ]; then
    n=$#
    while [ "$n" -gt 0 ]; do
      arg=$1
      shift
      case "$arg" in
        -lwayland-client|-lwayland-cursor|-lwayland-egl|-lEGL|-lGLESv2|-lxkbcommon) ;;
        *) set -- "$@" "$arg" ;;
      esac
      n=$((n - 1))
    done
    set -- $cflags ${CPPFLAGS:-} "$@" ${CFLAGS:-} ${LDFLAGS:-} $libs
  else
    set -- $cflags ${CPPFLAGS:-} "$@" ${CFLAGS:-} ${LDFLAGS:-} $libs $wayland_libs
  fi
  if [ -f "$compiler" ]; then
    exec "$compiler" "$@"
  else
    exec $compiler "$@"
  fi
}

main "$@"
