#!/usr/bin/env bash
set -euo pipefail

# Dedicated IME verifier for gpui.mbt.
# Runs deterministic adapter/text/text_host/text_session tests, Ubuntu
# text-input-v1 IME decoder/transport tests, and X11 direct-keyboard-text wire
# tests on the current checkout, records structured results, then invokes
# scripts/verify_ime.mbtx. IME_VERIFIER_PASS is emitted only after the verifier
# accepts every required package/case and the scope line marks real physical
# IME as NOT_RUN (the X11 backend has no OS IME/XIM text-session ingress).

OUT_DIR="${1:-/tmp/gpui-ime-verifier}"
mkdir -p "$OUT_DIR"
RESULTS_FILE="$OUT_DIR/ime-results.txt"
VERIFIER_FILE="$OUT_DIR/ime-verifier-result.txt"
COMMANDS_FILE="$OUT_DIR/ime-commands.txt"
: > "$RESULTS_FILE"
: > "$COMMANDS_FILE"
rm -f "$VERIFIER_FILE"

for cmd in moon git sed grep; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "NOT_RUN: required tool '$cmd' not found in PATH" >&2
    exit 2
  fi
done

HEAD_SHA="$(git rev-parse HEAD)"
if [ -z "$(git status --porcelain)" ]; then
  DIRTY="false"
else
  DIRTY="true"
fi
echo "IME_ENV sha=$HEAD_SHA dirty=$DIRTY" >> "$RESULTS_FILE"
echo "IME_SCOPE adapter=deterministic ubuntu_ime=deterministic x11_ime_session=unsupported x11_direct_text=tested real_physical_ime=NOT_RUN" >> "$RESULTS_FILE"

# Ubuntu's Wayland text-input-v1 tests need generated protocol bindings. The
# generated files are gitignored; prepare them from system wayland-protocols.
if [ ! -f ubuntu/text-input-v1-protocol.c ] ||
  [ ! -f ubuntu/xdg-shell-protocol.c ] ||
  [ ! -f ubuntu/text-input-v1-client-protocol.h ] ||
  [ ! -f ubuntu/xdg-shell-client-protocol.h ]; then
  if command -v wayland-scanner >/dev/null 2>&1 &&
    command -v pkg-config >/dev/null 2>&1 &&
    pkg-config --exists wayland-protocols 2>/dev/null; then
    sh scripts/prepare_ubuntu.sh >> "$COMMANDS_FILE" 2>&1 || true
  fi
fi

run_package() {
  local pkg="$1"
  local filter="${2:-}"
  local log_file="$OUT_DIR/${pkg//\//_}.log"
  local args=(test --target native -p "$pkg" -v)
  if [ -n "$filter" ]; then
    args+=(-f "$filter")
  fi
  local rc=0
  moon "${args[@]}" > "$log_file" 2>&1 || rc=$?
  echo "command=moon ${args[*]} package=$pkg exit_code=$rc log=$log_file" >> "$COMMANDS_FILE"

  local totals=""
  totals="$(sed -n 's/^Total tests: \([0-9]*\), passed: \([0-9]*\), failed: \([0-9]*\)\..*/\1 \2 \3/p' "$log_file" | tail -n 1)"
  local total=0 passed=0 failed=0
  if [ -n "$totals" ]; then
    read -r total passed failed <<< "$totals"
  fi
  local status="PASS"
  if [ "$rc" -ne 0 ] || [ "$total" -le 0 ] || [ "$passed" -ne "$total" ] || [ "$failed" -ne 0 ]; then
    status="FAIL"
  fi
  echo "IME_TEST package=$pkg exit_code=$rc total=$total passed=$passed failed=$failed status=$status" >> "$RESULTS_FILE"

  # Structured per-case lines from verbose moon test output.
  sed -n 's/^\[f4ah6o\/gpui\] test .* ("\(.*\)") ok$/\1/p' "$log_file" | while IFS= read -r name; do
    echo "IME_CASE package=$pkg name=\"$name\" status=PASS" >> "$RESULTS_FILE"
  done
  sed -n 's/^\[f4ah6o\/gpui\] test .* ("\(.*\)") failed.*$/\1/p' "$log_file" | while IFS= read -r name; do
    echo "IME_CASE package=$pkg name=\"$name\" status=FAIL" >> "$RESULTS_FILE"
  done
}

run_package "f4ah6o/gpui/text_adapter" ""
run_package "f4ah6o/gpui/text" ""
run_package "f4ah6o/gpui/text_host" ""
run_package "f4ah6o/gpui/text_session" ""
run_package "f4ah6o/gpui/ubuntu" "*IME*"
run_package "f4ah6o/gpui/x11" ""

moon run scripts/verify_ime.mbtx -- \
  --results "$RESULTS_FILE" \
  --sha "$HEAD_SHA" \
  --dirty "$DIRTY" \
  --output "$VERIFIER_FILE" | tee "$OUT_DIR/ime-verifier.log"
