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
- Pure MoonBit X11 smoke verifier: `moon run scripts/verify_x11_smoke.mbtx -- --self-test` validates 13 positive/negative log & process-lifecycle cases (including strictly increasing `seq` with gaps from unlogged event types, FIFO `presented`↔`frame` matching, and delayed pre-resize frame rejection). For real runs, pass explicit `--log <path> --exit-code <N> --leftover <N>` (the CLI refuses to assume `0` when exit status or leftover process count is omitted).
- Isolated Xvfb + Mesa runner and Ubuntu x64 CI job: `scripts/run_x11_smoke_xvfb.sh` allocates a private display via `Xvfb -displayfd`, verifies server readiness (`xdpyinfo`), runs `examples/x11_smoke --verify` inside its own `setsid` process group with line-buffered logs (`stdbuf -oL -eL`), drives bounded `_NET_WM_PID` + `xdotool` actions, counts leftover processes strictly within that process group (distinguishing `procps` `rc=0`, `rc=1` → single `0`, and `rc>=2` counting error), and validates via `scripts/verify_x11_smoke.mbtx`. Its 4 process-group cases are automated via `bash scripts/run_x11_smoke_xvfb.sh --self-test-proc` and `tests/test_x11_smoke_runner.py`. `.github/workflows/x11-xvfb-smoke.yml` runs this suite on Ubuntu 24.04 x64 and uploads raw logs, renderer metadata, verifier output, and `integration-evidence.json` (`gpui.window.lifecycle=PASS`, `gpui.scene.readback=NOT_RUN`, `gpui.text.ime=NOT_RUN`). `tests/x11/run_contract.sh` remains untouched for DISPLAY-unset contract verification.
- Cross-repo integration evidence generator: `moon run scripts/emit_integration_evidence.mbtx -- --self-test` validates 11 positive/negative `integration-evidence.json` (`schemaVersion=1`) cases including `--artifact-root` confinement, 0-byte/missing artifact rejection, swapped-log proof-marker rejection, `toolchain` object, explicit `measured` boolean, `dirty` + `diffDigest`, `amd64` → `x64` arch normalization, real 40-char `sourceSha`, and real artifact byte/SHA-256 hashing for `gpui.window.lifecycle`, `gpui.scene.readback`, and `gpui.text.ime`.
- External-loop mixed recovery verification: `app/recovery_test.mbt` exercises `MultiWindowRecoveryRuntime::step(..., timeout_ms=0)` under interleaved `Busy` backpressure, `SurfaceLost` backoff, sibling-window input/present, `DeviceLost`, window close during recovery, deadline expiry to `Unavailable`, explicit `restart_device_recovery` with image re-upload, and delayed `FrameCompleted`.

## Clean external consumer verification

- `scripts/test_macos_app_consumer.py` reads the current `f4ah6o/gpui` version dynamically from `moon.mod` (no hardcoded version pin) and builds/runs an isolated consumer against macOS CoreText helpers.
- Portable external consumers can also be verified in an isolated `moon.work` workspace across `wasm`, `wasm-gc`, `js`, and `native` without modifying any dependency files.

## CI split
Workflows are split under `.github/workflows/` and validated by `scripts/check_contracts.py`.
