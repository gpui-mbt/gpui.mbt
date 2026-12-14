# Platform boundary contract

Portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `app/`, `capability/`, `mcp/`) must remain free of OS handles and FFI (`scripts/lint_invariants.mbtx`). Native backends live in `platform/*`, `ubuntu/`, `x11/`, and `windows/`.
