#!/bin/sh
# Ensure bundled Wayland protocol bindings exist; pass --force to regenerate
# from the installed system wayland-protocols package.
set -eu
cd "$(dirname "$0")/.."

force=0
for arg in "$@"; do
  case "$arg" in
    --force) force=1 ;;
    *)
      printf '%s\n' "usage: $0 [--force]" >&2
      exit 2
      ;;
  esac
done

if [ "$force" -eq 0 ] &&
   [ -r ubuntu/xdg-shell-client-protocol.h ] &&
   [ -r ubuntu/xdg-shell-protocol.c ] &&
   [ -r ubuntu/text-input-v1-client-protocol.h ] &&
   [ -r ubuntu/text-input-v1-protocol.c ]; then
  exit 0
fi

wrap_protocol_c() {
  target=$1
  symbol=$2
  tmp="${target}.tmp"
  {
    printf '%s\n' "#if defined(__linux__) && defined(__has_include)"
    printf '%s\n' "#if __has_include(<wayland-util.h>)"
    cat "$target"
    printf '%s\n' "#else"
    printf 'typedef int %s;\n' "$symbol"
    printf '%s\n' "#endif"
    printf '%s\n' "#else"
    printf 'typedef int %s;\n' "$symbol"
    printf '%s\n' "#endif"
  } > "$tmp"
  mv "$tmp" "$target"
}

protocol_dir=${WAYLAND_PROTOCOLS_DIR:-$(pkg-config --variable=pkgdatadir wayland-protocols)}
wayland-scanner client-header "$protocol_dir/stable/xdg-shell/xdg-shell.xml" ubuntu/xdg-shell-client-protocol.h
wayland-scanner private-code "$protocol_dir/stable/xdg-shell/xdg-shell.xml" ubuntu/xdg-shell-protocol.c
wrap_protocol_c ubuntu/xdg-shell-protocol.c gpui_xdg_shell_protocol_unused
wayland-scanner client-header "$protocol_dir/unstable/text-input/text-input-unstable-v1.xml" ubuntu/text-input-v1-client-protocol.h
wayland-scanner private-code "$protocol_dir/unstable/text-input/text-input-unstable-v1.xml" ubuntu/text-input-v1-protocol.c
wrap_protocol_c ubuntu/text-input-v1-protocol.c gpui_text_input_v1_protocol_unused
