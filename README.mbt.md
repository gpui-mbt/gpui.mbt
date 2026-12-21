# gpui.mbt

Independent MoonBit implementation of the GPUI programming model: deterministic application/entity state (`core/`), flex/grid layout (`layout/`), element trees & input routing (`element/`), portable scene snapshots (`scene/`), semantic capabilities (`capability/`, `mcp/`), and experimental native/browser hosts (`platform/`, `ubuntu/`, `x11/`, `headless_egl/`, `windows/`, `examples/`).

## Quick Verification

```sh
moon test --target js
moon run scripts/lint_invariants.mbtx
python3 scripts/check_contracts.py
moon run scripts/verify_x11_smoke.mbtx -- --self-test
moon run scripts/emit_integration_evidence.mbtx -- --self-test
```

## Integration Evidence (`integration-evidence.json` v1)

- **Unmeasured / fixture output**: omit `--measured` (or pass `--unmeasured`). Never use self-tests or manual flags to emit `measured: true` `PASS`.
- **Real backend evidence**: run the target backend verification (for example `scripts/run_x11_smoke_xvfb.sh` on Linux Xvfb/Mesa, or `./script/test_macos.sh` on Apple Silicon macOS), then pass `--measured`, `--toolchain-kv <tool>=<version>`, `--profile <effective-backend>`, and `--artifact <real-log-or-image>` to `scripts/emit_integration_evidence.mbtx` so byte sizes and SHA-256 digests are computed from the actual output files.

Public APIs are tracked in each package's `pkg.generated.mbti`. Upstream provenance and release gates are machine-validated in [upstream.json](docs/upstream.json) and [release-gates.json](docs/release-gates.json). Platform contracts and testing details are documented in [docs/platform.md](docs/platform.md) and [docs/testing.md](docs/testing.md).
