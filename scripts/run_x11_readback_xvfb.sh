#!/usr/bin/env bash
set -euo pipefail

# Isolated Xvfb + Mesa runner for examples/x11_readback. Allocates its own
# display via Xvfb -displayfd, runs the readback binary in its own process
# group, and validates the structured log via scripts/verify_x11_readback.mbtx.

count_pgid_processes() {
  local pgid="$1"
  local out=""
  local rc=0
  out="$(pgrep -c -g "$pgid" 2>&1)" || rc=$?
  if [ "$rc" -eq 0 ]; then
    if [[ "$out" =~ ^[0-9]+$ ]]; then
      printf '%s\n' "$out"
      return 0
    fi
    echo "FAIL: unexpected pgrep output for pgid=$pgid: $out" >&2
    return 2
  elif [ "$rc" -eq 1 ]; then
    printf '0\n'
    return 0
  else
    echo "FAIL: pgrep failed for pgid=$pgid (rc=$rc): $out" >&2
    return 2
  fi
}

OUT_DIR="${1:-/tmp/gpui-x11-readback-xvfb}"
MAX_TICKS="${GPUI_X11_READBACK_MAX_TICKS:-600}"

mkdir -p "$OUT_DIR"
LOG_FILE="$OUT_DIR/x11-readback.log"
META_FILE="$OUT_DIR/readback-meta.txt"
VERIFIER_FILE="$OUT_DIR/readback-verifier-result.txt"
XVFB_LOG="$OUT_DIR/xvfb-readback.log"
DISPLAY_FILE="$OUT_DIR/xvfb-readback-display.txt"

for cmd in Xvfb moon pgrep setsid stdbuf timeout; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "NOT_RUN: required tool '$cmd' not found in PATH" >&2
    exit 2
  fi
done

XVFB_PID=""
READBACK_PGID=""
cleanup() {
  if [ -n "$READBACK_PGID" ]; then
    if kill -0 -"$READBACK_PGID" 2>/dev/null; then
      kill -TERM -"$READBACK_PGID" 2>/dev/null || true
      sleep 0.2
      kill -KILL -"$READBACK_PGID" 2>/dev/null || true
    fi
  fi
  if [ -n "$XVFB_PID" ] && kill -0 "$XVFB_PID" 2>/dev/null; then
    kill -TERM "$XVFB_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

: > "$DISPLAY_FILE"
Xvfb -displayfd 3 -screen 0 1280x720x24 -ac +extension GLX +render -noreset 3>"$DISPLAY_FILE" >"$XVFB_LOG" 2>&1 &
XVFB_PID=$!

DISPLAY_NUM=""
for _ in $(seq 1 100); do
  if ! kill -0 "$XVFB_PID" 2>/dev/null; then
    echo "FAIL: Xvfb exited before advertising display number" >&2
    cat "$XVFB_LOG" >&2 || true
    exit 1
  fi
  if [ -s "$DISPLAY_FILE" ]; then
    DISPLAY_NUM="$(tr -d ' \r\n' < "$DISPLAY_FILE")"
    if [[ "$DISPLAY_NUM" =~ ^[0-9]+$ ]]; then
      break
    fi
  fi
  sleep 0.1
done
if ! [[ "$DISPLAY_NUM" =~ ^[0-9]+$ ]]; then
  echo "FAIL: timed out waiting for Xvfb display allocation" >&2
  exit 1
fi

export DISPLAY=":$DISPLAY_NUM"
export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"
# Unconditional frame readback (`copy_frame`) is gated by this opt-in in the
# x11 testing extension; present_and_capture itself is not gated.
export GPUI_NATIVE_E2E=1

if command -v xdpyinfo >/dev/null 2>&1; then
  X_READY=0
  for _ in $(seq 1 30); do
    if xdpyinfo -display "$DISPLAY" >/dev/null 2>&1; then
      X_READY=1
      break
    fi
    sleep 0.1
  done
  if [ "$X_READY" -ne 1 ]; then
    echo "FAIL: Xvfb display $DISPLAY did not accept connections" >&2
    exit 1
  fi
fi

{
  echo "display=$DISPLAY"
  echo "virtual_display=Xvfb"
  echo "libgl_always_software=$LIBGL_ALWAYS_SOFTWARE"
  echo "gpui_native_e2e=$GPUI_NATIVE_E2E"
  echo "runner_command=bash scripts/run_x11_readback_xvfb.sh $OUT_DIR"
  uname -a
  if command -v glxinfo >/dev/null 2>&1; then
    glxinfo -B 2>&1 || true
  else
    echo "glxinfo=unavailable"
  fi
} > "$META_FILE"

moon build --target native examples/x11_readback
BIN="_build/native/debug/build/examples/x11_readback/x11_readback.exe"
if [ ! -x "$BIN" ]; then
  BIN="$(find _build ../_build -name 'x11_readback.exe' -type f 2>/dev/null | head -n 1 || true)"
fi
if [ -z "$BIN" ] || [ ! -x "$BIN" ]; then
  echo "FAIL: could not locate built x11_readback executable" >&2
  exit 1
fi
echo "binary=$BIN" >> "$META_FILE"

: > "$LOG_FILE"
setsid stdbuf -oL -eL "$BIN" > "$LOG_FILE" 2>&1 &
READBACK_PID=$!
READBACK_PGID="$READBACK_PID"
echo "readback_pid=$READBACK_PID" >> "$META_FILE"
echo "readback_pgid=$READBACK_PGID" >> "$META_FILE"

DEADLINE=$((MAX_TICKS / 10))
FORCED_KILL=0
for _ in $(seq 1 "$DEADLINE"); do
  if ! kill -0 "$READBACK_PID" 2>/dev/null; then
    break
  fi
  sleep 0.1
done
if kill -0 "$READBACK_PID" 2>/dev/null; then
  FORCED_KILL=1
  kill -TERM -"$READBACK_PGID" 2>/dev/null || true
  sleep 0.3
  kill -KILL -"$READBACK_PGID" 2>/dev/null || true
fi

EXIT_CODE=0
wait "$READBACK_PID" || EXIT_CODE=$?
sleep 0.2
LEFTOVER="$(count_pgid_processes "$READBACK_PGID")"
if [ "$FORCED_KILL" -eq 0 ]; then
  READBACK_PGID=""
fi

echo "forced_kill=$FORCED_KILL" >> "$META_FILE"
echo "exit_code=$EXIT_CODE" >> "$META_FILE"
echo "leftover=$LEFTOVER" >> "$META_FILE"

if [ "$FORCED_KILL" -ne 0 ]; then
  echo "FAIL: x11_readback did not exit cleanly within deadline and had to be killed" >&2
  exit 1
fi

HEAD_SHA="$(git rev-parse HEAD)"
echo "source_sha=$HEAD_SHA" >> "$META_FILE"
moon run scripts/verify_x11_readback.mbtx -- \
  --log "$LOG_FILE" \
  --exit-code "$EXIT_CODE" \
  --leftover "$LEFTOVER" \
  --sha "$HEAD_SHA" | tee "$VERIFIER_FILE"
