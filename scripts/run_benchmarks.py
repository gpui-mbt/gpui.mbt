#!/usr/bin/env python3
"""Run gpui.mbt's headless MoonBit benchmark suite and emit JSON statistics."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from fractions import Fraction
import json
import math
from pathlib import Path
import platform
import subprocess
import sys
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SAMPLES = 30
DEFAULT_WARMUP = 5
DEFAULT_THRESHOLD_RATIO = 0.10
EXPECTED_WORKLOADS = (
    "layout.large_tree",
    "layout.auto_nested",
    "scene.steady_frame",
    "core.entity_churn",
    "core.scheduler_churn",
    "text.multilingual_edit",
)
ENVIRONMENT_KEYS = (
    "platform",
    "machine",
    "moon_version",
    "target",
    "warmup",
)


def nearest_rank_percentile(samples: list[int], fraction: float) -> int:
    if not samples:
        raise ValueError("samples must not be empty")
    if fraction <= 0.0 or fraction > 1.0:
        raise ValueError(f"fraction out of range (0, 1]: {fraction}")
    ordered = sorted(samples)
    rank = math.ceil(fraction * len(ordered))
    index = max(0, min(len(ordered) - 1, rank - 1))
    return ordered[index]


def summarize_workload(raw: dict[str, Any]) -> dict[str, Any]:
    workload = raw.get("workload")
    if not isinstance(workload, str) or not workload:
        raise ValueError("workload payload missing non-empty 'workload'")
    samples_raw = raw.get("samples_ns")
    if not isinstance(samples_raw, list) or not samples_raw:
        raise ValueError(f"{workload}: 'samples_ns' must be a non-empty list")
    samples: list[int] = []
    for value in samples_raw:
        if isinstance(value, bool) or not isinstance(value, int) or value < 0:
            raise ValueError(f"{workload}: invalid sample duration {value!r}")
        samples.append(value)
    if "warmup" not in raw:
        raise ValueError(f"{workload}: missing warmup count")
    warmup = raw["warmup"]
    if "checksum" not in raw:
        raise ValueError(f"{workload}: missing integer checksum")
    checksum = raw["checksum"]
    if isinstance(warmup, bool) or not isinstance(warmup, int) or warmup < 0:
        raise ValueError(f"{workload}: invalid warmup count {warmup!r}")
    if isinstance(checksum, bool) or not isinstance(checksum, int):
        raise ValueError(f"{workload}: invalid checksum {checksum!r}")
    return {
        "workload": workload,
        "warmup": warmup,
        "sample_count": len(samples),
        "checksum": checksum,
        "min_ns": min(samples),
        "p50_ns": nearest_rank_percentile(samples, 0.50),
        "p95_ns": nearest_rank_percentile(samples, 0.95),
        "max_ns": max(samples),
        "samples_ns": samples,
    }


def parse_benchmark_output(stdout_text: str) -> dict[str, dict[str, Any]]:
    workloads: dict[str, dict[str, Any]] = {}
    for line in stdout_text.splitlines():
        stripped = line.strip()
        if not stripped.startswith("{"):
            continue
        payload = json.loads(stripped)
        if not isinstance(payload, dict) or "workload" not in payload:
            continue
        summary = summarize_workload(payload)
        name = summary["workload"]
        if name in workloads:
            raise ValueError(f"duplicate workload output for {name!r}")
        workloads[name] = summary
    if not workloads:
        raise ValueError("benchmark binary emitted no workload JSON lines")
    return workloads


def _is_valid_int(value: Any, *, minimum: int = 0) -> bool:
    return not isinstance(value, bool) and isinstance(value, int) and value >= minimum


def _validate_workload_entry(
    name: str,
    entry: Any,
    *,
    require_positive_percentiles: bool,
    expected_samples: int | None = None,
    expected_warmup: int | None = None,
) -> list[str]:
    errors: list[str] = []
    if not isinstance(entry, dict):
        return [f"workload {name!r} entry is not an object"]
    samples = entry.get("samples_ns")
    minimum_samples = expected_samples if expected_samples is not None else DEFAULT_SAMPLES
    if not isinstance(samples, list) or len(samples) < minimum_samples:
        count = len(samples) if isinstance(samples, list) else "missing"
        if expected_samples is not None:
            errors.append(
                f"workload {name!r} sample count mismatch: insufficient samples ({count} != requested {expected_samples})"
            )
        else:
            errors.append(
                f"workload {name!r} has insufficient samples ({count} < {minimum_samples})"
            )
        return errors
    if expected_samples is not None and len(samples) != expected_samples:
        errors.append(
            f"workload {name!r} sample count mismatch ({len(samples)} != requested {expected_samples})"
        )
        return errors
    for value in samples:
        if not _is_valid_int(value, minimum=0):
            errors.append(f"workload {name!r} has invalid sample value {value!r}")
            return errors
    if entry.get("sample_count") != len(samples):
        errors.append(
            f"workload {name!r} sample_count mismatch ({entry.get('sample_count')!r} != {len(samples)})"
        )
    if not _is_valid_int(entry.get("checksum"), minimum=-9223372036854775808):
        errors.append(f"workload {name!r} missing valid integer checksum")
    if not _is_valid_int(entry.get("warmup"), minimum=0):
        errors.append(f"workload {name!r} missing valid warmup count")
    elif expected_warmup is not None and entry.get("warmup") != expected_warmup:
        errors.append(
            f"workload {name!r} warmup mismatch ({entry.get('warmup')!r} != requested {expected_warmup})"
        )
    expected_stats = {
        "min_ns": min(samples),
        "max_ns": max(samples),
        "p50_ns": nearest_rank_percentile(samples, 0.50),
        "p95_ns": nearest_rank_percentile(samples, 0.95),
    }
    for key, expected in expected_stats.items():
        actual = entry.get(key)
        if isinstance(actual, bool) or actual != expected:
            errors.append(
                f"workload {name!r} {key} mismatch ({actual!r} != {expected!r})"
            )
    if require_positive_percentiles and (
        expected_stats["p50_ns"] <= 0 or expected_stats["p95_ns"] <= 0
    ):
        errors.append(f"workload {name!r} must have positive p50_ns and p95_ns")
    return errors


def _compute_measurement_status(
    workloads: dict[str, dict[str, Any]],
    *,
    samples: int = DEFAULT_SAMPLES,
    warmup: int = DEFAULT_WARMUP,
) -> str:
    if set(workloads.keys()) != set(EXPECTED_WORKLOADS):
        return "incomplete"
    if samples < DEFAULT_SAMPLES or warmup < 1:
        return "incomplete"
    for name in EXPECTED_WORKLOADS:
        if _validate_workload_entry(
            name,
            workloads[name],
            require_positive_percentiles=True,
            expected_samples=samples,
            expected_warmup=warmup,
        ):
            return "incomplete"
    return "complete"


def _validate_report_for_comparison(report: Any, label: str) -> list[str]:
    if not isinstance(report, dict):
        return [f"{label} report is not a JSON object"]
    errors: list[str] = []
    if report.get("schema_version") != 1:
        errors.append(f"{label} report has unsupported schema_version {report.get('schema_version')!r}")
    if report.get("measurement_status") != "complete":
        errors.append(f"{label} measurement_status is {report.get('measurement_status')!r}, expected 'complete'")
    if report.get("target") != "native":
        errors.append(f"{label} target is {report.get('target')!r}, expected 'native'")
    if not _is_valid_int(report.get("samples"), minimum=DEFAULT_SAMPLES):
        errors.append(f"{label} has invalid samples count {report.get('samples')!r}")
    expected_samples = report.get("samples") if _is_valid_int(report.get("samples"), minimum=1) else None
    for key in ("platform", "machine", "moon_version"):
        val = report.get(key)
        if not isinstance(val, str) or not val.strip():
            errors.append(f"{label} missing environment field {key!r}")
        elif val.strip().lower().startswith(("unknown", "unavailable")):
            errors.append(f"{label} has unusable environment field {key}={val!r}")
    if not _is_valid_int(report.get("warmup"), minimum=1):
        errors.append(f"{label} has invalid warmup {report.get('warmup')!r}")
    expected_warmup = report.get("warmup") if _is_valid_int(report.get("warmup"), minimum=1) else None

    workloads = report.get("workloads")
    if not isinstance(workloads, dict):
        errors.append(f"{label} report missing 'workloads' object")
        return errors
    missing = [name for name in EXPECTED_WORKLOADS if name not in workloads]
    extra = sorted(set(workloads.keys()) - set(EXPECTED_WORKLOADS))
    if missing:
        errors.append(f"{label} missing expected workloads: {', '.join(missing)}")
    if extra:
        errors.append(f"{label} contains unexpected workloads: {', '.join(extra)}")
    for name in EXPECTED_WORKLOADS:
        if name in workloads:
            errors.extend(
                [
                    f"{label} {msg}"
                    for msg in _validate_workload_entry(
                        name,
                        workloads[name],
                        require_positive_percentiles=True,
                        expected_samples=expected_samples,
                        expected_warmup=expected_warmup,
                    )
                ]
            )
    return errors


def compare_against_baseline(
    current_report: dict[str, Any],
    baseline_report: dict[str, Any],
    threshold_ratio: float = DEFAULT_THRESHOLD_RATIO,
) -> tuple[str, list[dict[str, Any]], list[str]]:
    comparison_errors: list[str] = []
    comparison_errors.extend(_validate_report_for_comparison(current_report, "current"))
    comparison_errors.extend(_validate_report_for_comparison(baseline_report, "baseline"))

    for key in ENVIRONMENT_KEYS:
        curr_val = current_report.get(key)
        base_val = baseline_report.get(key)
        if curr_val != base_val:
            comparison_errors.append(
                f"environment/toolchain mismatch for {key!r}: current={curr_val!r}, baseline={base_val!r}"
            )

    current_workloads = current_report.get("workloads") if isinstance(current_report, dict) else None
    baseline_workloads = baseline_report.get("workloads") if isinstance(baseline_report, dict) else None
    curr_map = current_workloads if isinstance(current_workloads, dict) else {}
    base_map = baseline_workloads if isinstance(baseline_workloads, dict) else {}

    max_factor = Fraction(1) + Fraction(str(threshold_ratio))
    comparisons: list[dict[str, Any]] = []
    any_regression = False

    all_names = sorted(set(EXPECTED_WORKLOADS) | set(curr_map.keys()) | set(base_map.keys()))
    for name in all_names:
        current = curr_map.get(name)
        base = base_map.get(name)
        if not isinstance(current, dict) and not isinstance(base, dict):
            comparisons.append({"workload": name, "status": "missing_in_both"})
            continue
        if not isinstance(current, dict):
            comparisons.append({"workload": name, "status": "missing_in_current"})
            continue
        if not isinstance(base, dict):
            comparisons.append({"workload": name, "status": "missing_in_baseline"})
            continue

        curr_err = _validate_workload_entry(
            name,
            current,
            require_positive_percentiles=True,
            expected_samples=current_report.get("samples")
            if _is_valid_int(current_report.get("samples"), minimum=1)
            else None,
            expected_warmup=current_report.get("warmup")
            if _is_valid_int(current_report.get("warmup"), minimum=1)
            else None,
        )
        base_err = _validate_workload_entry(
            name,
            base,
            require_positive_percentiles=True,
            expected_samples=baseline_report.get("samples")
            if _is_valid_int(baseline_report.get("samples"), minimum=1)
            else None,
            expected_warmup=baseline_report.get("warmup")
            if _is_valid_int(baseline_report.get("warmup"), minimum=1)
            else None,
        )
        if curr_err or base_err:
            comparison_errors.extend(f"{name}: {msg}" for msg in curr_err + base_err)
            comparisons.append({"workload": name, "status": "invalid_samples"})
            continue

        if current["checksum"] != base["checksum"]:
            comparison_errors.append(
                f"checksum mismatch for workload {name!r}: current={current['checksum']!r}, baseline={base['checksum']!r}"
            )
            comparisons.append(
                {
                    "workload": name,
                    "status": "checksum_mismatch",
                    "baseline_checksum": base["checksum"],
                    "current_checksum": current["checksum"],
                }
            )
            continue

        p50_regressed = Fraction(current["p50_ns"], base["p50_ns"]) > max_factor
        p95_regressed = Fraction(current["p95_ns"], base["p95_ns"]) > max_factor
        regressed = p50_regressed or p95_regressed
        if regressed:
            any_regression = True
        comparisons.append(
            {
                "workload": name,
                "status": "regressed" if regressed else "pass",
                "baseline_p50_ns": base["p50_ns"],
                "current_p50_ns": current["p50_ns"],
                "p50_ratio": round(current["p50_ns"] / base["p50_ns"], 4),
                "baseline_p95_ns": base["p95_ns"],
                "current_p95_ns": current["p95_ns"],
                "p95_ratio": round(current["p95_ns"] / base["p95_ns"], 4),
                "threshold_ratio": threshold_ratio,
            }
        )

    if comparison_errors:
        return ("incomparable", comparisons, comparison_errors)
    return ("regressed" if any_regression else "pass", comparisons, [])


def _capture_command(cmd: list[str], cwd: Path) -> str:
    try:
        completed = subprocess.run(
            cmd,
            cwd=cwd,
            text=True,
            capture_output=True,
            check=False,
        )
    except OSError:
        return "unknown"
    if completed.returncode != 0:
        return "unknown"
    lines = [line.strip() for line in completed.stdout.splitlines() if line.strip()]
    return lines[0] if lines else "unknown"


def build_report(
    workloads: dict[str, dict[str, Any]],
    *,
    samples: int,
    warmup: int,
    root: Path = ROOT,
    baseline_report: dict[str, Any] | None = None,
    threshold_ratio: float = DEFAULT_THRESHOLD_RATIO,
) -> dict[str, Any]:
    measurement_status = _compute_measurement_status(
        workloads,
        samples=samples,
        warmup=warmup,
    )
    report: dict[str, Any] = {
        "schema_version": 1,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "git_revision": _capture_command(["git", "rev-parse", "HEAD"], root),
        "platform": platform.system().lower(),
        "machine": platform.machine(),
        "moon_version": _capture_command(["moon", "version"], root),
        "target": "native",
        "samples": samples,
        "warmup": warmup,
        "measurement_status": measurement_status,
        "baseline_status": "no_baseline",
        "threshold_ratio": threshold_ratio,
        "comparison_errors": [],
        "comparisons": [],
        "workloads": workloads,
    }
    if baseline_report is not None:
        baseline_status, comparisons, comparison_errors = compare_against_baseline(
            report,
            baseline_report,
            threshold_ratio=threshold_ratio,
        )
        report["baseline_status"] = baseline_status
        report["comparisons"] = comparisons
        report["comparison_errors"] = comparison_errors
    return report


def invoke_benchmark_binary(
    *,
    root: Path = ROOT,
    samples: int = DEFAULT_SAMPLES,
    warmup: int = DEFAULT_WARMUP,
    workload: str | None = None,
) -> str:
    cmd = [
        "moon",
        "run",
        "--target",
        "native",
        "testing/benchmarks",
        "--",
        "--samples",
        str(samples),
        "--warmup",
        str(warmup),
    ]
    if workload is not None:
        cmd.extend(["--workload", workload])
    completed = subprocess.run(
        cmd,
        cwd=root,
        text=True,
        capture_output=True,
        check=False,
    )
    if completed.returncode != 0:
        raise RuntimeError(
            "benchmark command failed "
            f"(exit {completed.returncode}): {completed.stderr.strip() or completed.stdout.strip()}"
        )
    return completed.stdout


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=int, default=DEFAULT_SAMPLES)
    parser.add_argument("--warmup", type=int, default=DEFAULT_WARMUP)
    parser.add_argument("--workload", default=None)
    parser.add_argument("--baseline", type=Path, default=None)
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument(
        "--threshold-ratio",
        type=float,
        default=DEFAULT_THRESHOLD_RATIO,
    )
    parser.add_argument(
        "--allow-short",
        action="store_true",
        help="Allow fewer than 30 samples (for diagnostic/smoke runs only).",
    )
    args = parser.parse_args(argv)

    if args.warmup <= 0:
        parser.error("--warmup must be positive")
    if args.samples <= 0:
        parser.error("--samples must be positive")
    if args.samples < DEFAULT_SAMPLES and not args.allow_short:
        parser.error(
            f"--samples must be >= {DEFAULT_SAMPLES} per docs/performance.md "
            "(pass --allow-short for short diagnostics)"
        )
    if args.threshold_ratio < 0.0:
        parser.error("--threshold-ratio must be non-negative")

    baseline_report: dict[str, Any] | None = None
    if args.baseline is not None:
        baseline_report = json.loads(args.baseline.read_text(encoding="utf-8"))

    stdout_text = invoke_benchmark_binary(
        root=ROOT,
        samples=args.samples,
        warmup=args.warmup,
        workload=args.workload,
    )
    try:
        workloads = parse_benchmark_output(stdout_text)
    except ValueError as exc:
        print(f"benchmark output error: {exc}", file=sys.stderr)
        return 2
    report = build_report(
        workloads,
        samples=args.samples,
        warmup=args.warmup,
        root=ROOT,
        baseline_report=baseline_report,
        threshold_ratio=args.threshold_ratio,
    )
    rendered = json.dumps(report, indent=2, sort_keys=False) + "\n"
    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    else:
        sys.stdout.write(rendered)

    if report["baseline_status"] in ("regressed", "incomparable"):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
