# Testing and quality contracts

## Test layers
Unit, integration, property-based (`quickcheck`), browser, and native E2E suites.

## Determinism and workload budgets
Portable suites must produce deterministic results across `js`, `native`, `wasm`, and `wasm-gc`.

## Reference-model strategy
Reference models and fixtures live under `tests/conformance/` and `examples/portable_conformance/`.

## Fixture and visual-artifact contract
Visual and binary fixtures are checksum-pinned in `docs/evidence/` and `docs/release-gates.json`.

## Mutation ratchet
Mutation scopes and baselines live under `mutation-scopes/` and `mutation-baselines/`.

## X11 smoke and cross-repo integration evidence

- Interactive / bounded X11 smoke executable: `examples/x11_smoke` supports interactive execution and bounded verification via `--verify --max-ticks <N>`. It tracks in-flight submitted frames `(gen, width, height)` in FIFO order so a delayed pre-resize `FrameCompleted` cannot masquerade as a post-resize frame completion, and treats `Busy` as backpressure rather than a failure.
- Pure MoonBit X11 smoke verifier: `moon run scripts/verify_x11_smoke.mbtx -- --self-test` validates 13 positive/negative log & process-lifecycle cases (including strictly increasing `seq` with gaps from unlogged event types, FIFO `presented`↔`frame` matching, and delayed pre-resize frame rejection). For real runs, pass explicit `--log <path> --exit-code <N> --leftover <N> --sha <40hex>` (the CLI refuses to assume `0` when exit status/leftover is omitted or to omit the target source SHA).
- Isolated Xvfb + Mesa runner and Ubuntu x64 CI job: `scripts/run_x11_smoke_xvfb.sh` allocates a private display via `Xvfb -displayfd`, verifies server readiness (`xdpyinfo`), runs `examples/x11_smoke --verify` inside its own `setsid` process group with line-buffered logs (`stdbuf -oL -eL`), drives bounded `_NET_WM_PID` + `xdotool` actions, counts leftover processes strictly within that process group (distinguishing `procps` `rc=0`, `rc=1` → single `0`, and `rc>=2` counting error), and validates via `scripts/verify_x11_smoke.mbtx` with `--sha`. Its 4 process-group cases are automated via `bash scripts/run_x11_smoke_xvfb.sh --self-test-proc` and `tests/test_x11_smoke_runner.py`.
- X11 RGBA8 readback verifier: `examples/x11_readback` draws an opaque background, an asymmetric rectangle, and a clipped rectangle, then uses `Host::present_and_capture` on an Xvfb + Mesa window: initial 220x140, updated 220x140 (distinct color), resized 280x180, and a second 180x120 window whose stored frame is read back after the first window presents. `scripts/verify_x11_readback.mbtx -- --self-test` validates 16 positive/negative log cases; `scripts/run_x11_readback_xvfb.sh` runs the real window and requires `READBACK_PASS ... exit_code=0 leftover=0 sha=<HEAD>` bound to the exact measured dimensions/bytes/pixel values. The executable runs six negative checks against the same pixel checker: stale/old frame, all-black frame, vertical swap, horizontal swap, wrong dimensions, and wrong window. Only an exit-0 structured `READBACK_PASS` record with matching fields is accepted; failure prose or a different source SHA is rejected.
- Deterministic IME verifier: `scripts/run_ime_verifier.sh` runs `f4ah6o/gpui/text_adapter`, `text`, `text_host`, `text_session`, `ubuntu` (`-f '*IME*'`, protocol bindings generated from system wayland-protocols) and `x11` verbose tests on the current checkout, records `IME_TEST`/`IME_CASE` lines, and calls `scripts/verify_ime.mbtx` (`--self-test` covers 12 positive/negative cases). `IME_VERIFIER_PASS` is emitted only when all 6 packages and 31 required cases (including Japanese preedit candidate rect, re-edit, focus switch, cross-window `StaleWindow`, `StaleEpoch`, and cancel isolation) pass and the result is bound to the expected source SHA with `adapter=PASS`, `ubuntu_protocol=PASS`, `x11_direct_input=PASS`, `os_real_ime=NOT_RUN`, `real_physical_ime=NOT_RUN`, and `x11_ime_session=unsupported` (the X11 backend has no XIM/TextInput ingress, so this verifies deterministic adapter/protocol/UTF-8/UTF-16/cancel/focus-loss/stale-epoch behavior and X11 direct-text wire behavior, never physical-keyboard IME).
- Cross-repo integration evidence generator: `moon run scripts/emit_integration_evidence.mbtx -- --self-test` validates 26 positive/negative `integration-evidence.json` (`schemaVersion=1`) cases including `--artifact-root` confinement, 0-byte/missing artifact rejection, swapped-log proof-marker rejection, failure text quoting markers, modified measurements, different-run SHA rejection, `real_physical_ime=PASS` overclaim rejection, separate machine-readable IME scope checks (`gpui.text.ime.adapter`, `gpui.text.ime.protocol`, `gpui.text.ime.direct_input`, `gpui.text.ime.os_real`) with rejection of `gpui.text.ime.os_real=PASS` backed only by deterministic `IME_VERIFIER_PASS`, `metrics` key-value emission, `toolchain` object, explicit `measured` boolean, `dirty` + `diffDigest`, `amd64` → `x64` arch normalization, real 40-char `sourceSha`, and real artifact byte/SHA-256 hashing.
- `.github/workflows/x11-xvfb-smoke.yml` runs the X11 smoke, readback, and deterministic IME verifiers on Ubuntu 24.04 x64 and uploads raw logs, metadata, verifier outputs, and `integration-evidence.json` (`gpui.window.lifecycle=PASS`, `gpui.scene.readback=PASS`, `gpui.text.ime=PASS` with `real_physical_ime=NOT_RUN`, plus `gpui.text.ime.adapter=PASS`, `gpui.text.ime.protocol=PASS`, `gpui.text.ime.direct_input=PASS`, and `gpui.text.ime.os_real=NOT_RUN`). `tests/x11/run_contract.sh` remains untouched for DISPLAY-unset contract verification.
- External-loop mixed recovery verification: `app/recovery_test.mbt` exercises `MultiWindowRecoveryRuntime::step(..., timeout_ms=0)` under interleaved `Busy` backpressure, `SurfaceLost` backoff, sibling-window input/present, `DeviceLost`, window close during recovery, deadline expiry to `Unavailable`, explicit `restart_device_recovery` with image re-upload, and delayed `FrameCompleted`.

## Clean external consumer verification

- `scripts/test_macos_app_consumer.py` reads the current `f4ah6o/gpui` version dynamically from `moon.mod` (no hardcoded version pin) and builds/runs an isolated consumer against macOS CoreText helpers.
- Portable external consumers can also be verified in an isolated `moon.work` workspace across `wasm`, `wasm-gc`, `js`, and `native` without modifying any dependency files.

## CI split
Workflows are split under `.github/workflows/` and validated by `scripts/check_contracts.py`.
