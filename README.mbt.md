# gpui.mbt

Independent MoonBit implementation of the GPUI programming model: deterministic application/entity state (`core/`), flex/grid layout (`layout/`), element trees & input routing (`element/`), portable scene snapshots (`scene/`), semantic capabilities (`capability/`, `mcp/`), and experimental native/browser hosts (`platform/`, `ubuntu/`, `x11/`, `windows/`, `examples/`).

## Quick Verification

```sh
moon test --target js
moon run scripts/lint_invariants.mbtx
python3 scripts/check_contracts.py
```

Public APIs are tracked in each package's `pkg.generated.mbti`. Upstream provenance and release gates are machine-validated in [upstream.json](docs/upstream.json) and [release-gates.json](docs/release-gates.json).
