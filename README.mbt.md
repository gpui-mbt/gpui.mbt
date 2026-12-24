# gpui.mbt

Independent MoonBit implementation of the GPUI programming model: deterministic application/entity state (`core/`), flex/grid layout (`layout/`), element trees & input routing (`element/`), portable scene snapshots (`scene/`), semantic capabilities (`capability/`, `mcp/`), and experimental native/browser hosts (`platform/`, `ubuntu/`, `x11/`, `headless_egl/`, `windows/`, `examples/`).

## Quick Verification

```sh
moon test --target js
moon run scripts/lint_invariants.mbtx
python3 scripts/check_contracts.py
moon run scripts/verify_x11_smoke.mbtx -- --self-test
moon run scripts/verify_x11_readback.mbtx -- --self-test
moon run scripts/verify_ime.mbtx -- --self-test
moon run scripts/emit_integration_evidence.mbtx -- --self-test
bash scripts/run_x11_smoke_xvfb.sh --self-test-proc
bash scripts/run_x11_readback_xvfb.sh _build/x11-readback
bash scripts/run_ime_verifier.sh _build/ime-verifier
```

`run_x11_readback_xvfb.sh` emits a source-SHA-bound `READBACK_PASS` only after real Xvfb/Mesa `present_and_capture` checks succeed. `run_ime_verifier.sh` emits `IME_VERIFIER_PASS` for deterministic adapter/Ubuntu-protocol/X11-wire tests with `real_physical_ime=NOT_RUN`; the X11 backend does not yet implement an OS IME/XIM text-session ingress, so physical-keyboard IME remains unqualified.

## Integration Evidence (`integration-evidence.json` v1)

- **Unmeasured / fixture output**: omit `--measured` (or pass `--unmeasured`). Never use self-tests or manual flags to emit `measured: true` `PASS`.
- **Real backend evidence**: run the target backend verification (for example `bash scripts/run_x11_smoke_xvfb.sh _build/x11-xvfb-smoke` on Linux Xvfb/Mesa, or `./script/test_macos.sh` on Apple Silicon macOS), then pass `--measured`, `--artifact-root <dir>`, `--toolchain-kv <tool>=<version>`, `--profile <effective-backend>`, and `--artifact <real-log-or-image>` to `scripts/emit_integration_evidence.mbtx`. Every `measured: true` `PASS` check is verified against real non-empty hashed artifacts inside `--artifact-root` carrying check-specific proof markers; checks without dedicated verification remain `NOT_RUN`.
- **Version vs. source SHA provenance**: published `f4ah6o/gpui@0.10.11` is the released baseline (including multi-window recovery `MultiWindowRecoveryRuntime`, X11 Xvfb smoke CI, and strict artifact-backed evidence from merged PR `#318`); X11 RGBA8 readback verification and structured IME scope separation (`gpui.text.ime.adapter`, `gpui.text.ime.protocol`, `gpui.text.ime.direct_input`, `gpui.text.ime.os_real`) are verified per commit SHA in CI.

Public APIs are tracked in each package's `pkg.generated.mbti`. Upstream provenance and release gates are machine-validated in [upstream.json](docs/upstream.json) and [release-gates.json](docs/release-gates.json). Platform contracts and testing details are documented in [docs/platform.md](docs/platform.md) and [docs/testing.md](docs/testing.md).
