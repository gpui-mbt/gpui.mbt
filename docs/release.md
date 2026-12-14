# Production readiness and release gates

## Gate states and evidence
Machine-validated in [release-gates.json](release-gates.json) via `scripts/check_contracts.py`.

## Required 1.0 gates
All gates in `release-gates.json` must reach `pass` with SHA-256 verified evidence.

## Release-candidate sequence
Run `python3 scripts/check_contracts.py --require-ready` and `moon run scripts/lint_invariants.mbtx`.

## Post-1.0 maintenance
Keep `pkg.generated.mbti` snapshots and `release-gates.json` synchronized in CI.
