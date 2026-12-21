# Performance measurement contract

## Representative workloads
Benchmarked via `scripts/benchmark_ubuntu.py` and `infra/linux-desktop/`.

### Headless microbenchmark suite

To track scaling and hot-path regressions independently of native GUI compositors,
[testing/benchmarks/main.mbt](../testing/benchmarks/main.mbt) provides six
deterministic headless workloads (`layout.large_tree`, `layout.auto_nested`,
`scene.steady_frame`, `core.entity_churn`, `core.scheduler_churn`, and
`text.multilingual_edit`) timed with a portable monotonic nanosecond clock
([testing/benchmarks/clock.c](../testing/benchmarks/clock.c)).

[scripts/run_benchmarks.py](../scripts/run_benchmarks.py) runs the suite with
at least 30 measured samples after 5 warmups, records all raw durations and
`measurement_status` (`complete` only when all six workloads have at least 30
valid samples), computes nearest-rank `p50_ns` / `p95_ns` / `min_ns` / `max_ns`
alongside host/toolchain provenance, defaults `baseline_status` to `no_baseline`,
marks incomplete/mismatched reports (`missing` workloads, `< 30` samples,
summary/checksum mismatches, or host/toolchain drift) as `incomparable`
(exiting non-zero), and fails with `regressed` when a complete comparable run
exceeds a 10% slowdown on median or p95 latency.

## Baseline and regression policy
Compare revisions with `scripts/compare_ubuntu_revisions.py` (Ubuntu native) and
`scripts/run_benchmarks.py --baseline <report.json>` (headless microbenchmarks).

## Reporting and release evidence
Attach benchmark JSON artifacts to `docs/release-gates.json`.
