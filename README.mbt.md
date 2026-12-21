# gpui.mbt

Independent MoonBit implementation of the GPUI programming model: deterministic application/entity state (`core/`), flex/grid layout (`layout/`), element trees & input routing (`element/`), portable scene snapshots (`scene/`), semantic capabilities (`capability/`, `mcp/`), and experimental native/browser hosts (`platform/`, `ubuntu/`, `x11/`, `headless_egl/`, `windows/`, `examples/`).

## Quick Verification

```sh
moon test --target js
moon run scripts/lint_invariants.mbtx
python3 scripts/check_contracts.py
moon run scripts/verify_x11_smoke.mbtx -- --self-test
moon run scripts/emit_integration_evidence.mbtx -- --self-test
bash scripts/run_x11_smoke_xvfb.sh --self-test-proc
```

## Integration Evidence (`integration-evidence.json` v1)

- **Unmeasured / fixture output**: omit `--measured` (or pass `--unmeasured`). Never use self-tests or manual flags to emit `measured: true` `PASS`.
- **Real backend evidence**: run the target backend verification (for example `bash scripts/run_x11_smoke_xvfb.sh _build/x11-xvfb-smoke` on Linux Xvfb/Mesa, or `./script/test_macos.sh` on Apple Silicon macOS), then pass `--measured`, `--artifact-root <dir>`, `--toolchain-kv <tool>=<version>`, `--profile <effective-backend>`, and `--artifact <real-log-or-image>` to `scripts/emit_integration_evidence.mbtx`. Every `measured: true` `PASS` check is verified against real non-empty hashed artifacts inside `--artifact-root` carrying check-specific proof markers; checks without dedicated verification remain `NOT_RUN`.
- **Version vs. source SHA provenance**: published `f4ah6o/gpui@0.10.10` is the released baseline; multi-window recovery (`MultiWindowRecoveryRuntime`), X11 Xvfb smoke CI, and strict artifact-backed evidence live on PR `#318` (`gemini/g0-g1-runtime-busy-multiwindow-recovery`) until merged and published as a new version.

Public APIs are tracked in each package's `pkg.generated.mbti`. Upstream provenance and release gates are machine-validated in [upstream.json](docs/upstream.json) and [release-gates.json](docs/release-gates.json). Platform contracts and testing details are documented in [docs/platform.md](docs/platform.md) and [docs/testing.md](docs/testing.md).
