"""Unit tests for headless benchmark statistics and baseline comparison."""

import contextlib
import copy
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "scripts_run_benchmarks",
    ROOT / "scripts/run_benchmarks.py",
)
MOD = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
sys.modules[SPEC.name] = MOD
SPEC.loader.exec_module(MOD)


def _sample_report(
    *,
    sample_values: dict[str, list[int]] | None = None,
    checksums: dict[str, int] | None = None,
    workloads_subset: tuple[str, ...] | None = None,
    platform_name: str = "darwin",
    machine: str = "arm64",
    moon_version: str = "moon 0.1.20261126",
    warmup: int = 5,
) -> dict:
    selected = workloads_subset if workloads_subset is not None else MOD.EXPECTED_WORKLOADS
    workloads = {}
    for index, name in enumerate(selected):
        samples = (
            sample_values[name]
            if sample_values and name in sample_values
            else [1000 + i for i in range(30)]
        )
        checksum = (
            checksums[name]
            if checksums and name in checksums
            else (100 + index)
        )
        workloads[name] = MOD.summarize_workload(
            {
                "workload": name,
                "warmup": warmup,
                "samples_ns": samples,
                "checksum": checksum,
            }
        )
    return {
        "schema_version": 1,
        "generated_at": "2026-11-29T00:00:00+00:00",
        "git_revision": "0" * 40,
        "platform": platform_name,
        "machine": machine,
        "moon_version": moon_version,
        "target": "native",
        "samples": 30,
        "warmup": warmup,
        "measurement_status": MOD._compute_measurement_status(
            workloads, samples=30, warmup=warmup
        ),
        "workloads": workloads,
    }


def _stdout_for_report(report: dict) -> str:
    lines = []
    for name, entry in report["workloads"].items():
        lines.append(
            json.dumps(
                {
                    "workload": name,
                    "warmup": entry["warmup"],
                    "samples_ns": entry["samples_ns"],
                    "checksum": entry["checksum"],
                }
            )
        )
    return "\n".join(lines)


class RunBenchmarksTest(unittest.TestCase):
    def test_nearest_rank_percentile_and_summary(self):
        samples = [100 + i for i in range(30)]
        self.assertEqual(MOD.nearest_rank_percentile(samples, 0.50), 114)
        self.assertEqual(MOD.nearest_rank_percentile(samples, 0.95), 128)
        summary = MOD.summarize_workload(
            {
                "workload": "layout.large_tree",
                "warmup": 5,
                "samples_ns": list(reversed(samples)),
                "checksum": 42,
            }
        )
        self.assertEqual(summary["min_ns"], 100)
        self.assertEqual(summary["p50_ns"], 114)
        self.assertEqual(summary["p95_ns"], 128)
        self.assertEqual(summary["max_ns"], 129)
        self.assertEqual(summary["sample_count"], 30)

    def test_parse_benchmark_output_ignores_prelude_logs(self):
        stdout = "\n".join(
            [
                "Warning: some build note",
                '{"workload":"layout.large_tree","warmup":5,"samples_ns":[10,20,30],"checksum":7}',
                '{"workload":"scene.steady_frame","warmup":5,"samples_ns":[40,50,60],"checksum":9}',
            ]
        )
        parsed = MOD.parse_benchmark_output(stdout)
        self.assertEqual(sorted(parsed.keys()), ["layout.large_tree", "scene.steady_frame"])
        self.assertEqual(parsed["scene.steady_frame"]["p50_ns"], 50)

    def test_baseline_comparison_10_percent_boundary(self):
        base = _sample_report(
            sample_values={
                name: [1000] * 28 + [2000, 2000]
                for name in MOD.EXPECTED_WORKLOADS
            }
        )
        curr_ok = _sample_report(
            sample_values={
                name: [1100] * 28 + [2200, 2200]
                for name in MOD.EXPECTED_WORKLOADS
            }
        )
        status_ok, rows_ok, errs_ok = MOD.compare_against_baseline(curr_ok, base)
        self.assertEqual(status_ok, "pass")
        self.assertEqual(errs_ok, [])
        self.assertEqual(len(rows_ok), len(MOD.EXPECTED_WORKLOADS))
        self.assertTrue(all(row["status"] == "pass" for row in rows_ok))

        curr_regressed = copy.deepcopy(curr_ok)
        curr_regressed["workloads"]["layout.large_tree"] = MOD.summarize_workload(
            {
                "workload": "layout.large_tree",
                "warmup": 5,
                "samples_ns": [1101] * 28 + [2200, 2200],
                "checksum": base["workloads"]["layout.large_tree"]["checksum"],
            }
        )
        status_bad, rows_bad, errs_bad = MOD.compare_against_baseline(curr_regressed, base)
        self.assertEqual(status_bad, "regressed")
        self.assertEqual(errs_bad, [])
        by_name = {row["workload"]: row for row in rows_bad}
        self.assertEqual(by_name["layout.large_tree"]["status"], "regressed")

    def test_compare_rejects_missing_workload_sample_shortfall_checksum_and_env(self):
        base = _sample_report()

        # Missing 5 of 6 workloads even if the single present workload is faster.
        partial_curr = _sample_report(
            workloads_subset=("layout.large_tree",),
            sample_values={"layout.large_tree": [500] * 30},
        )
        status, rows, errs = MOD.compare_against_baseline(partial_curr, base)
        self.assertEqual(status, "incomparable")
        self.assertTrue(any("missing expected workloads" in e for e in errs))
        by_name = {row["workload"]: row for row in rows}
        self.assertEqual(by_name["core.entity_churn"]["status"], "missing_in_current")

        # Baseline missing a workload -> incomparable.
        partial_base = _sample_report(workloads_subset=MOD.EXPECTED_WORKLOADS[:-1])
        curr = _sample_report()
        status_mb, rows_mb, errs_mb = MOD.compare_against_baseline(curr, partial_base)
        self.assertEqual(status_mb, "incomparable")
        self.assertTrue(any("baseline missing expected workloads" in e for e in errs_mb))
        self.assertEqual(
            {r["workload"]: r for r in rows_mb}[MOD.EXPECTED_WORKLOADS[-1]]["status"],
            "missing_in_baseline",
        )

        # Sample count < 30 -> incomparable.
        short_curr = _sample_report(
            sample_values={"layout.large_tree": [1000] * 10}
        )
        status_sc, _, errs_sc = MOD.compare_against_baseline(short_curr, base)
        self.assertEqual(status_sc, "incomparable")
        self.assertTrue(any("insufficient samples" in e for e in errs_sc))

        # Summary mismatch vs raw samples_ns -> incomparable.
        tampered_curr = _sample_report()
        tampered_curr["workloads"]["layout.large_tree"]["p50_ns"] = 1
        status_tampered, _, errs_tampered = MOD.compare_against_baseline(tampered_curr, base)
        self.assertEqual(status_tampered, "incomparable")
        self.assertTrue(any("p50_ns mismatch" in e for e in errs_tampered))

        # Checksum mismatch -> incomparable.
        diff_checksum = _sample_report(checksums={"scene.steady_frame": 999999})
        status_cs, rows_cs, errs_cs = MOD.compare_against_baseline(diff_checksum, base)
        self.assertEqual(status_cs, "incomparable")
        self.assertTrue(any("checksum mismatch" in e for e in errs_cs))
        self.assertEqual(
            {r["workload"]: r for r in rows_cs}["scene.steady_frame"]["status"],
            "checksum_mismatch",
        )

        # Environment/toolchain mismatch -> incomparable.
        diff_env = _sample_report(moon_version="moon 9.9.9")
        status_env, _, errs_env = MOD.compare_against_baseline(diff_env, base)
        self.assertEqual(status_env, "incomparable")
        self.assertTrue(any("moon_version" in e for e in errs_env))

        # Unknown provenance field -> incomparable.
        unknown_env = _sample_report(machine="unknown")
        status_unk, _, errs_unk = MOD.compare_against_baseline(unknown_env, unknown_env)
        self.assertEqual(status_unk, "incomparable")
        self.assertTrue(any("unusable environment field" in e for e in errs_unk))

    def test_main_enforces_sample_floor_and_reports_complete_vs_incomplete(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as ctx:
            MOD.main(["--samples", "10"])
        self.assertNotEqual(ctx.exception.code, 0)

        full_report = _sample_report()
        full_stdout = _stdout_for_report(full_report)
        with tempfile.TemporaryDirectory() as tmp:
            out_path = Path(tmp) / "report.json"
            with mock.patch.object(MOD, "invoke_benchmark_binary", return_value=full_stdout):
                rc = MOD.main(["--output", str(out_path)])
            self.assertEqual(rc, 0)
            report = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(report["measurement_status"], "complete")
            self.assertEqual(report["baseline_status"], "no_baseline")
            self.assertEqual(report["comparison_errors"], [])
            self.assertEqual(report["samples"], 30)

        # Single-workload run has incomplete measurement_status and fails comparison if --baseline is given.
        partial_stdout = _stdout_for_report(
            _sample_report(
                workloads_subset=("layout.large_tree",),
                sample_values={"layout.large_tree": [500] * 30},
            )
        )
        with tempfile.TemporaryDirectory() as tmp:
            base_path = Path(tmp) / "baseline.json"
            out_path = Path(tmp) / "out.json"
            base_path.write_text(json.dumps(full_report), encoding="utf-8")
            with (
                mock.patch.object(MOD, "invoke_benchmark_binary", return_value=partial_stdout),
                mock.patch.object(MOD, "_capture_command", side_effect=["0" * 40, "moon 0.1.20261126"]),
                mock.patch.object(MOD.platform, "system", return_value="Darwin"),
                mock.patch.object(MOD.platform, "machine", return_value="arm64"),
            ):
                rc = MOD.main(
                    [
                        "--workload",
                        "layout.large_tree",
                        "--baseline",
                        str(base_path),
                        "--output",
                        str(out_path),
                    ]
                )
            self.assertEqual(rc, 1)
            report = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(report["measurement_status"], "incomplete")
            self.assertEqual(report["baseline_status"], "incomparable")
            self.assertTrue(len(report["comparison_errors"]) > 0)

    def test_summarize_requires_checksum_and_warmup(self):
        base = {
            "workload": "layout.large_tree",
            "warmup": 5,
            "samples_ns": [100 + i for i in range(30)],
            "checksum": 7,
        }
        missing_checksum = dict(base)
        del missing_checksum["checksum"]
        with self.assertRaisesRegex(ValueError, "missing integer checksum"):
            MOD.summarize_workload(missing_checksum)
        missing_warmup = dict(base)
        del missing_warmup["warmup"]
        with self.assertRaisesRegex(ValueError, "missing warmup count"):
            MOD.summarize_workload(missing_warmup)
        for bad in (None, True, "7"):
            invalid = dict(base)
            invalid["checksum"] = bad
            with self.assertRaisesRegex(ValueError, "invalid checksum"):
                MOD.summarize_workload(invalid)

    def test_build_report_checks_requested_samples_warmup_and_positive_samples(self):
        def raw_workloads(count, warmup, zero=False, omit_checksum=False):
            workloads = {}
            for index, name in enumerate(MOD.EXPECTED_WORKLOADS):
                samples = [0] * count if zero else [1000 + i for i in range(count)]
                payload = {
                    "workload": name,
                    "warmup": warmup,
                    "samples_ns": samples,
                }
                if not omit_checksum:
                    payload["checksum"] = 100 + index
                workloads[name] = MOD.summarize_workload(payload)
            return workloads

        # 30 actual samples with warmup=1 cannot satisfy a 40-sample, 5-warmup request.
        mismatch = MOD.build_report(
            raw_workloads(30, 1), samples=40, warmup=5
        )
        self.assertEqual(mismatch["measurement_status"], "incomplete")

        # Sample count matches, but the recorded warmup does not match the request.
        warmup_mismatch = MOD.build_report(
            raw_workloads(30, 1), samples=30, warmup=5
        )
        self.assertEqual(warmup_mismatch["measurement_status"], "incomplete")

        # A correct measured report is complete.
        correct = MOD.build_report(raw_workloads(30, 5), samples=30, warmup=5)
        self.assertEqual(correct["measurement_status"], "complete")
        forty = MOD.build_report(raw_workloads(40, 5), samples=40, warmup=5)
        self.assertEqual(forty["measurement_status"], "complete")

        # All-zero durations (zero clock resolution) are not a complete measurement.
        zero = MOD.build_report(raw_workloads(30, 5, zero=True), samples=30, warmup=5)
        self.assertEqual(zero["measurement_status"], "incomplete")

        # Missing checksum is rejected as an input error before building a report.
        with self.assertRaisesRegex(ValueError, "missing integer checksum"):
            raw_workloads(30, 5, omit_checksum=True)
        no_checksum = raw_workloads(30, 5)
        del no_checksum["layout.large_tree"]["checksum"]
        missing = MOD.build_report(no_checksum, samples=30, warmup=5)
        self.assertEqual(missing["measurement_status"], "incomplete")

        # Short diagnostic runs remain possible but stay visibly incomplete.
        short = MOD.build_report(raw_workloads(10, 5), samples=10, warmup=5)
        self.assertEqual(short["measurement_status"], "incomplete")

    def test_zero_resolution_current_never_counts_as_improvement(self):
        base = _sample_report()
        base["workloads"]["layout.large_tree"] = MOD.summarize_workload(
            {
                "workload": "layout.large_tree",
                "warmup": 5,
                "samples_ns": [1000] * 30,
                "checksum": base["workloads"]["layout.large_tree"]["checksum"],
            }
        )
        current = copy.deepcopy(base)
        for name in MOD.EXPECTED_WORKLOADS:
            current["workloads"][name] = MOD.summarize_workload(
                {
                    "workload": name,
                    "warmup": 5,
                    "samples_ns": [0] * 30,
                    "checksum": base["workloads"][name]["checksum"],
                }
            )
        current["measurement_status"] = "complete"
        status, rows, errs = MOD.compare_against_baseline(current, base)
        self.assertEqual(status, "incomparable")
        self.assertFalse(any(row.get("status") == "pass" for row in rows))
        self.assertTrue(
            any("positive p50_ns and p95_ns" in e for e in errs)
        )
        self.assertTrue(any(row["status"] == "invalid_samples" for row in rows))

        # Baseline zero resolution is equally incomparable.
        zero_base = copy.deepcopy(base)
        for name in MOD.EXPECTED_WORKLOADS:
            zero_base["workloads"][name] = MOD.summarize_workload(
                {
                    "workload": name,
                    "warmup": 5,
                    "samples_ns": [0] * 30,
                    "checksum": base["workloads"][name]["checksum"],
                }
            )
        status_base, _, errs_base = MOD.compare_against_baseline(base, zero_base)
        self.assertEqual(status_base, "incomparable")
        self.assertTrue(any("positive p50_ns and p95_ns" in e for e in errs_base))

    def test_baseline_side_parameter_and_missing_checksum_mismatches(self):
        base = _sample_report()
        current = _sample_report()

        # Baseline report claims 40 samples while each workload has 30.
        wrong_count = copy.deepcopy(base)
        wrong_count["samples"] = 40
        status, _, errs = MOD.compare_against_baseline(current, wrong_count)
        self.assertEqual(status, "incomparable")
        self.assertTrue(any("sample count mismatch" in e for e in errs))

        # Baseline report claims warmup=5 while workloads recorded warmup=1.
        wrong_warmup = copy.deepcopy(base)
        for entry in wrong_warmup["workloads"].values():
            entry["warmup"] = 1
        status_w, _, errs_w = MOD.compare_against_baseline(current, wrong_warmup)
        self.assertEqual(status_w, "incomparable")
        self.assertTrue(any("warmup mismatch" in e for e in errs_w))

        # Baseline workload missing its checksum cannot compare.
        missing_checksum = copy.deepcopy(base)
        del missing_checksum["workloads"]["layout.large_tree"]["checksum"]
        status_c, _, errs_c = MOD.compare_against_baseline(current, missing_checksum)
        self.assertEqual(status_c, "incomparable")
        self.assertTrue(any("missing valid integer checksum" in e for e in errs_c))

        # Baseline all-zero sample data cannot compare.
        zero_base = copy.deepcopy(base)
        for name in MOD.EXPECTED_WORKLOADS:
            zero_base["workloads"][name] = MOD.summarize_workload(
                {
                    "workload": name,
                    "warmup": 5,
                    "samples_ns": [0] * 30,
                    "checksum": base["workloads"][name]["checksum"],
                }
            )
        status_z, _, errs_z = MOD.compare_against_baseline(current, zero_base)
        self.assertEqual(status_z, "incomparable")
        self.assertTrue(any("positive p50_ns and p95_ns" in e for e in errs_z))

    def test_main_reports_missing_checksum_and_malformed_output_as_input_error(self):
        report = _sample_report()
        lines = []
        for name, entry in report["workloads"].items():
            payload = {
                "workload": name,
                "warmup": entry["warmup"],
                "samples_ns": entry["samples_ns"],
            }
            if name != "layout.large_tree":
                payload["checksum"] = entry["checksum"]
            lines.append(json.dumps(payload))
        with tempfile.TemporaryDirectory() as tmp:
            out_path = Path(tmp) / "out.json"
            stderr = io.StringIO()
            with (
                mock.patch.object(
                    MOD, "invoke_benchmark_binary", return_value="\n".join(lines)
                ),
                contextlib.redirect_stderr(stderr),
            ):
                rc = MOD.main(["--output", str(out_path)])
            self.assertEqual(rc, 2)
            self.assertIn("missing integer checksum", stderr.getvalue())
            self.assertFalse(out_path.exists())

            stderr2 = io.StringIO()
            with (
                mock.patch.object(
                    MOD,
                    "invoke_benchmark_binary",
                    return_value='{"workload":"layout.large_tree", bad json}',
                ),
                contextlib.redirect_stderr(stderr2),
            ):
                rc2 = MOD.main(["--output", str(out_path)])
            self.assertEqual(rc2, 2)
            self.assertIn("benchmark output error", stderr2.getvalue())

    def test_main_returns_zero_on_pass_and_nonzero_on_regression(self):
        base = _sample_report()
        pass_report = _sample_report()
        bad_report = _sample_report(
            sample_values={
                name: [1200] * 30 for name in MOD.EXPECTED_WORKLOADS
            }
        )
        with tempfile.TemporaryDirectory() as tmp:
            base_path = Path(tmp) / "baseline.json"
            pass_out = Path(tmp) / "pass.json"
            bad_out = Path(tmp) / "bad.json"
            base_path.write_text(json.dumps(base), encoding="utf-8")

            with (
                mock.patch.object(MOD, "invoke_benchmark_binary", return_value=_stdout_for_report(pass_report)),
                mock.patch.object(MOD, "_capture_command", side_effect=["0" * 40, "moon 0.1.20261126"]),
                mock.patch.object(MOD.platform, "system", return_value="Darwin"),
                mock.patch.object(MOD.platform, "machine", return_value="arm64"),
            ):
                rc_pass = MOD.main(["--baseline", str(base_path), "--output", str(pass_out)])
            self.assertEqual(rc_pass, 0)
            self.assertEqual(
                json.loads(pass_out.read_text(encoding="utf-8"))["baseline_status"],
                "pass",
            )

            with (
                mock.patch.object(MOD, "invoke_benchmark_binary", return_value=_stdout_for_report(bad_report)),
                mock.patch.object(MOD, "_capture_command", side_effect=["0" * 40, "moon 0.1.20261126"]),
                mock.patch.object(MOD.platform, "system", return_value="Darwin"),
                mock.patch.object(MOD.platform, "machine", return_value="arm64"),
            ):
                rc_bad = MOD.main(["--baseline", str(base_path), "--output", str(bad_out)])
            self.assertEqual(rc_bad, 1)
            self.assertEqual(
                json.loads(bad_out.read_text(encoding="utf-8"))["baseline_status"],
                "regressed",
            )
