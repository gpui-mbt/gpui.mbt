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

- Interactive / bounded X11 smoke executable: `examples/x11_smoke` supports interactive execution and bounded verification via `--verify --max-ticks <N>` (logging window ID, monotonic sequence, logical/physical dimensions, and handling `Busy` backpressure).
- Pure MoonBit X11 smoke verifier: `moon run scripts/verify_x11_smoke.mbtx -- --self-test` validates log-parsing invariants (or pass `--log <path>` to verify a captured `x11_smoke --verify` run).
- Cross-repo integration evidence generator: `moon run scripts/emit_integration_evidence.mbtx -- --self-test` verifies `integration-evidence.json` (`schemaVersion=1`) generation for `gpui.window.lifecycle`, `gpui.scene.readback`, and `gpui.text.ime`.

## Clean external consumer verification

- `scripts/test_macos_app_consumer.py` reads the current `f4ah6o/gpui` version dynamically from `moon.mod` (no hardcoded version pin) and builds/runs an isolated consumer against macOS CoreText helpers.
- Portable external consumers can also be verified in an isolated `moon.work` workspace across `wasm`, `wasm-gc`, `js`, and `native` without modifying any dependency files.

## CI split
Workflows are split under `.github/workflows/` and validated by `scripts/check_contracts.py`.
