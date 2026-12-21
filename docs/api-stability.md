# API Stability, SemVer, and Boundary Policy

## Versioning Policy

- **Pre-1.0 (`0.x`, currently `0.10.11` in [moon.mod](../moon.mod))**:
  - `gpui.mbt` is in active pre-1.0 development ([release ledger](release-gates.json)
    is `pending`).
  - Minor bumps (`0.x -> 0.(x+1)`) may adjust portable signatures, error enums,
    or experimental platform packages when closing [1.0 readiness gaps](production-readiness-gaps.md).
  - Patch bumps (`0.x.y -> 0.x.(y+1)`) are reserved for bug fixes, test/harness
    hardening, and non-breaking improvements.
- **1.0 and beyond**:
  - Public MoonBit signatures recorded in checked-in `pkg.generated.mbti` snapshots
    will follow semantic versioning (`MAJOR.MINOR.PATCH`).
  - Removing or incompatibly changing any 1.x public API requires bumping `MAJOR`.

## Deprecation Policy (for 1.x Releases)

- Public APIs slated for removal in a future `MAJOR` release must be marked
  deprecated first in at least one `MINOR` release, with docstrings naming the
  replacement symbol or migration path.
- Experimental or platform-preview adapters (`ubuntu/`, `windows/`, `x11/`,
  `platform/windows*`, `platform/linux_text`, `platform/macos*`) must state their
  support tier explicitly until promoted in [platform.md](platform.md).

## `.mbti` Interface Snapshot Discipline

- Every public MoonBit signature change must regenerate the affected package's
  `pkg.generated.mbti` snapshot via `moon info --package <pkg>`.
- Never regenerate platform-locked snapshots (`ubuntu/pkg.generated.mbti`,
  `x11/pkg.generated.mbti`) outside their host environment checks in CI; both
  are verified against `git diff --exit-code` on CI.

## Public Core vs. Backend Isolation

- Portable public packages (`primitives`, `diagnostics`, `core`, `layout`,
  `element`, `keymap`, `scene`, `text`, `text_layout`, `text_session`,
  `text_host`, `text_adapter`, `controls/*`, `accessibility`, `platform`,
  `app`, `capability`, `mcp`, `migration/host_services`) must never import
  native OS backends, C FFI, or test tooling (`QuickCheck`, `testing/*`).
- Layer dependencies and FFI purity are verified on every change by
  [scripts/check_contracts.py](../scripts/check_contracts.py) and
  [scripts/lint_invariants.mbtx](../scripts/lint_invariants.mbtx).
- Multi-target compilation and public consumption across `wasm`, `wasm-gc`, `js`,
  and `native` (both local `moon.work` workspace and published Mooncakes modes)
  are verified by [scripts/test_clean_consumer.py](../scripts/test_clean_consumer.py).
