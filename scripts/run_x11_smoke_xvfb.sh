#!/usr/bin/env bash
set -euo pipefail

# Isolated Xvfb + Mesa runner for examples/x11_smoke --verify.
# Keeps tests/x11/run_contract.sh (DISPLAY-unset contract) untouched.
# Records raw log, renderer metadata, real exit code, and leftover process count,
# then validates via scripts/verify_x11_smoke.mbtx.

OUT_DIR="${1:-/tmp/gpui-x11-smoke-xvfb}"
MAX_TICKS="${GPUI_X11_SMOKE_MAX_TICKS:-300}"
DISPLAY_NUM="${GPUI_X11_SMOKE_DISPLAY:-:99}"

mkdir -p "$OUT_DIR"
LOG_FILE="$OUT_DIR/x11-smoke.log"
META_FILE="$OUT_DIR/renderer-meta.txt"

for cmd in Xvfb xdotool moon; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "NOT_RUN: required tool '$cmd' not found in PATH" >&2
    exit 2
  fi
done

XVFB_PID=""
SMOKE_PID=""
cleanup() {
  if [ -n "$SMOKE_PID" ] && kill -0 "$SMOKE_PID" 2>/dev/null; then
    kill -TERM "$SMOKE_PID" 2>/dev/null || true
    sleep 0.2
    kill -KILL "$SMOKE_PID" 2>/dev/null || true
  fi
  if [ -n "$XVFB_PID" ] && kill -0 "$XVFB_PID" 2>/dev/null; then
    kill -TERM "$XVFB_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

Xvfb "$DISPLAY_NUM" -screen 0 1280x720x24 -ac +extension GLX +render -noreset >/dev/null 2>&1 &
XVFB_PID=$!
sleep 0.5
export DISPLAY="$DISPLAY_NUM"
export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"

{
  echo "display=$DISPLAY"
  echo "virtual_display=Xvfb"
  echo "libgl_always_software=$LIBGL_ALWAYS_SOFTWARE"
  uname -a
  if command -v glxinfo >/dev/null 2>&1; then
    glxinfo -B 2>&1 || true
  else
    echo "glxinfo=unavailable"
  fi
} > "$META_FILE"

moon build --target native examples/x11_smoke
BIN="_build/native/debug/build/examples/x11_smoke/x11_smoke.exe"
if [ ! -x "$BIN" ]; then
  BIN="$(find _build/native -name 'x11_smoke.exe' -type f | head -n 1)"
fi
if [ -z "$BIN" ] || [ ! -x "$BIN" ]; then
  echo "FAIL: could not locate built x11_smoke executable" >&2
  exit 1
fi

: > "$LOG_FILE"
"$BIN" --verify --max-ticks "$MAX_TICKS" > "$LOG_FILE" 2>&1 &
SMOKE_PID=$!

# Wait for window to map and complete initial frame.
WIN_ID=""
for _ in $(seq 1 50); do
  if grep -q "GPUI_X11_SMOKE frame " "$LOG_FILE" 2>/dev/null; then
    WIN_ID="$(xdotool search --pid "$SMOKE_PID" 2>/dev/null | head -n 1 || true)"
    if [ -n "$WIN_ID" ]; then
      break
    fi
  fi
  sleep 0.1
done

if [ -n "$WIN_ID" ]; then
  xdotool windowactivate --sync "$WIN_ID" || true
  xdotool mousemove --window "$WIN_ID" 80 80 click 1
  sleep 0.2
  xdotool windowsize --sync "$WIN_ID" 640 360
  sleep 0.4
  xdotool key --window "$WIN_ID" x
  sleep 0.2
  xdotool key --window "$WIN_ID" Escape
fi

set +e
wait "$SMOKE_PID"
EXIT_CODE=$?
set -e
SMOKE_PID=""

sleep 0.2
LEFTOVER="$(pgrep -fc "x11_smoke.exe --verify" 2>/dev/null || echo 0)"
echo "exit_code=$EXIT_CODE" >> "$META_FILE"
echo "leftover=$LEFTOVER" >> "$META_FILE"

moon run scripts/verify_x11_smoke.mbtx -- \
  --log "$LOG_FILE" \
  --exit-code "$EXIT_CODE" \
  --leftover "$LEFTOVER"
