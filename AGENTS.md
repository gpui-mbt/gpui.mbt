# gpui.mbt

Independent MoonBit implementation of the GPUI programming model.

## Engineering Judgment Rules
- Design APIs idiomatically for MoonBit; do not mirror Rust GPUI quirks or add third-party runtime dependencies.
- Prefer total functions returning typed `Result` errors over panics on invalid user/numeric inputs (`NaN`, `Inf`, out-of-range).
- Keep portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `controls/`, `text*`, `capability/`, `mcp/`) free of OS/JS handles and FFI.
- Verify changes with `moon fmt --check`, `moon check --target js --deny-warn`, `moon test`, `moon run scripts/lint_invariants.mbtx`, and `python3 scripts/check_contracts.py`.
