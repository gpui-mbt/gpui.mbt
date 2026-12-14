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

## CI split
Workflows are split under `.github/workflows/` and validated by `scripts/check_contracts.py`.
