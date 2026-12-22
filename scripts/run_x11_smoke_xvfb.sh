#!/usr/bin/env bash
set -euo pipefail

# Isolated Xvfb + Mesa runner for examples/x11_smoke --verify.
# Keeps tests/x11/run_contract.sh (DISPLAY-unset contract) untouched.
# Allocates an isolated display via Xvfb -displayfd, runs the smoke binary in
# its own process group (setsid + stdbuf line-buffered logs), counts leftover
# processes strictly within that process group (distinguishing procps rc=1 vs
# rc>=2), and validates via scripts/verify_x11_smoke.mbtx.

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

wait_for_log_pattern() {
  local log_file="$1"
  local pattern="$2"
  local max_tenths="$3"
  local pid="$4"
  local i=0
  while [ "$i" -lt "$max_tenths" ]; do
    if grep -Eq "$pattern" "$log_file" 2>/dev/null; then
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      return 1
    fi
    sleep 0.1
    i=$((i + 1))
  done
  return 1
}

run_proc_self_test() {
  local cases=0

  # Case 1: 0 leftover processes in exited process group (procps rc=1 -> single "0").
  setsid bash -c 'exit 0' &
  local p1=$!
  wait "$p1" || true
  local c1=""
  c1="$(count_pgid_processes "$p1")"
  local lines1
  lines1="$(printf '%s\n' "$c1" | wc -l | tr -d ' ')"
  if [ "$c1" != "0" ] || [ "$lines1" != "1" ]; then
    echo "FAIL case 1 (zero leftover): got='$c1' lines=$lines1" >&2
    exit 1
  fi
  cases=$((cases + 1))

  # Case 2: Actual lingering child in dedicated process group (rc=0 -> >=1), then cleanup.
  setsid sleep 30 &
  local p2=$!
  sleep 0.1
  local c2=""
  c2="$(count_pgid_processes "$p2")"
  if ! [[ "$c2" =~ ^[0-9]+$ ]] || [ "$c2" -lt 1 ]; then
    kill -TERM -"$p2" 2>/dev/null || true
    echo "FAIL case 2 (lingering child): expected >=1, got='$c2'" >&2
    exit 1
  fi
  kill -TERM -"$p2" 2>/dev/null || true
  wait "$p2" 2>/dev/null || true
  local c2_after=""
  c2_after="$(count_pgid_processes "$p2")"
  if [ "$c2_after" != "0" ]; then
    kill -KILL -"$p2" 2>/dev/null || true
    echo "FAIL case 2 (after cleanup): expected 0, got='$c2_after'" >&2
    exit 1
  fi
  cases=$((cases + 1))

  # Case 3: Counting error (procps rc>=2) must fail and never return 0.
  local rc3=0
  count_pgid_processes "not-a-valid-pgid" >/dev/null 2>&1 || rc3=$?
  if [ "$rc3" -lt 2 ]; then
    echo "FAIL case 3 (count error): expected rc>=2, got rc=$rc3" >&2
    exit 1
  fi
  cases=$((cases + 1))

  # Case 4: Concurrent sibling process in a different PGID must not interfere or be killed.
  setsid sleep 30 &
  local sib=$!
  setsid bash -c 'exit 0' &
  local tgt=$!
  wait "$tgt" || true
  local c4=""
  c4="$(count_pgid_processes "$tgt")"
  local sib_alive=0
  if kill -0 "$sib" 2>/dev/null; then
    sib_alive=1
  fi
  kill -TERM -"$sib" 2>/dev/null || true
  wait "$sib" 2>/dev/null || true
  if [ "$c4" != "0" ] || [ "$sib_alive" -ne 1 ]; then
    echo "FAIL case 4 (concurrent sibling): count='$c4' sib_alive=$sib_alive" >&2
    exit 1
  fi
  cases=$((cases + 1))

  echo "X11_SMOKE_RUNNER_PROC_SELF_TEST_PASS cases=$cases"
}

if [ "${1:-}" = "--self-test-proc" ]; then
  run_proc_self_test
  exit 0
fi

OUT_DIR="${1:-/tmp/gpui-x11-smoke-xvfb}"
MAX_TICKS="${GPUI_X11_SMOKE_MAX_TICKS:-300}"

mkdir -p "$OUT_DIR"
LOG_FILE="$OUT_DIR/x11-smoke.log"
META_FILE="$OUT_DIR/renderer-meta.txt"
VERIFIER_FILE="$OUT_DIR/verifier-result.txt"
XVFB_LOG="$OUT_DIR/xvfb.log"
DISPLAY_FILE="$OUT_DIR/xvfb-display.txt"

for cmd in Xvfb xdotool moon pgrep setsid stdbuf timeout; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "NOT_RUN: required tool '$cmd' not found in PATH" >&2
    exit 2
  fi
done

XVFB_PID=""
SMOKE_PGID=""
cleanup() {
  if [ -n "$SMOKE_PGID" ]; then
    if kill -0 -"$SMOKE_PGID" 2>/dev/null; then
      kill -TERM -"$SMOKE_PGID" 2>/dev/null || true
      sleep 0.2
      kill -KILL -"$SMOKE_PGID" 2>/dev/null || true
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
  echo "runner_command=bash scripts/run_x11_smoke_xvfb.sh $OUT_DIR"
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
echo "binary=$BIN" >> "$META_FILE"

: > "$LOG_FILE"
setsid stdbuf -oL -eL "$BIN" --verify --max-ticks "$MAX_TICKS" > "$LOG_FILE" 2>&1 &
SMOKE_PID=$!
SMOKE_PGID="$SMOKE_PID"
echo "smoke_pid=$SMOKE_PID" >> "$META_FILE"
echo "smoke_pgid=$SMOKE_PGID" >> "$META_FILE"

# Wait with bounded deadline for initial frame and _NET_WM_PID window match.
WIN_ID=""
for _ in $(seq 1 150); do
  if ! kill -0 "$SMOKE_PID" 2>/dev/null; then
    echo "FAIL: x11_smoke exited prematurely before initial frame" >&2
    cat "$LOG_FILE" >&2 || true
    break
  fi
  if grep -q "GPUI_X11_SMOKE frame " "$LOG_FILE" 2>/dev/null; then
    WIN_ID="$(timeout 5s xdotool search --pid "$SMOKE_PID" 2>/dev/null | head -n 1 || true)"
    if [ -n "$WIN_ID" ]; then
      break
    fi
  fi
  sleep 0.1
done

if [ -z "$WIN_ID" ]; then
  echo "FAIL: could not locate X11 window for pid=$SMOKE_PID before deadline" >&2
  echo "window_lookup=failed" >> "$META_FILE"
  exit 1
fi
echo "x11_window_id=$WIN_ID" >> "$META_FILE"

# Drive focus, pointer click, resize, post-resize frame, character key, and Escape with deadlines.
timeout 5s xdotool windowfocus "$WIN_ID" 2>/dev/null || true
timeout 10s xdotool mousemove --window "$WIN_ID" 80 80 click 1
wait_for_log_pattern "$LOG_FILE" "GPUI_X11_SMOKE pointer_press " 50 "$SMOKE_PID" || true

timeout 10s xdotool windowsize "$WIN_ID" 640 360
wait_for_log_pattern "$LOG_FILE" "GPUI_X11_SMOKE frame .*width=640 height=360" 50 "$SMOKE_PID" || true

timeout 10s xdotool key --window "$WIN_ID" x
wait_for_log_pattern "$LOG_FILE" "GPUI_X11_SMOKE key .*character=" 50 "$SMOKE_PID" || true

# Escape triggers immediate window teardown, so send KeyPress via keydown
# (avoiding a trailing KeyRelease X_SendEvent BadWindow race after exit).
# The subsequent bounded wait and verify_x11_smoke.mbtx strictly verify
# escape=true, clean exit_code=0, and leftover=0.
timeout 10s xdotool keydown --window "$WIN_ID" Escape || true

FORCED_KILL=0
for _ in $(seq 1 150); do
  if ! kill -0 "$SMOKE_PID" 2>/dev/null; then
    break
  fi
  sleep 0.1
done
if kill -0 "$SMOKE_PID" 2>/dev/null; then
  FORCED_KILL=1
  kill -TERM -"$SMOKE_PGID" 2>/dev/null || true
  sleep 0.3
  kill -KILL -"$SMOKE_PGID" 2>/dev/null || true
fi

EXIT_CODE=0
wait "$SMOKE_PID" || EXIT_CODE=$?

sleep 0.2
LEFTOVER="$(count_pgid_processes "$SMOKE_PGID")"
if [ "$FORCED_KILL" -eq 0 ]; then
  SMOKE_PGID=""
fi

echo "forced_kill=$FORCED_KILL" >> "$META_FILE"
echo "exit_code=$EXIT_CODE" >> "$META_FILE"
echo "leftover=$LEFTOVER" >> "$META_FILE"

if [ "$FORCED_KILL" -ne 0 ]; then
  echo "FAIL: x11_smoke did not exit cleanly within deadline and had to be killed" >&2
  exit 1
fi

HEAD_SHA="$(git rev-parse HEAD)"
echo "source_sha=$HEAD_SHA" >> "$META_FILE"
moon run scripts/verify_x11_smoke.mbtx -- \
  --log "$LOG_FILE" \
  --exit-code "$EXIT_CODE" \
  --leftover "$LEFTOVER" \
  --sha "$HEAD_SHA" | tee "$VERIFIER_FILE"
