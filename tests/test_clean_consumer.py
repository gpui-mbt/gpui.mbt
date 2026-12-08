"""Unit tests for the clean external consumer fixture generator."""

import importlib.util
import re
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "scripts_test_clean_consumer",
    ROOT / "scripts/test_clean_consumer.py",
)
MOD = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
sys.modules[SPEC.name] = MOD
SPEC.loader.exec_module(MOD)


class CleanConsumerFixtureTest(unittest.TestCase):
    def test_prepare_fixture_syncs_version_prebuild_and_all_portable_imports(self):
        version_match = re.search(
            r'(?m)^version\s*=\s*"([^"]+)"',
            (ROOT / "moon.mod").read_text(encoding="utf-8"),
        )
        self.assertIsNotNone(version_match)
        assert version_match is not None
        expected_version = version_match.group(1)

        with tempfile.TemporaryDirectory(prefix="gpui-clean-consumer-unit-") as tmp:
            ws = Path(tmp)
            module = MOD.prepare_fixture(ws, ROOT)
            self.assertEqual(
                (ws / "script/macos_text_prebuild.mbtx").read_bytes(),
                (ROOT / "script/macos_text_prebuild.mbtx").read_bytes(),
            )
            moon_mod = (module / "moon.mod").read_text(encoding="utf-8")
            self.assertIn(f'"f4ah6o/gpui@{expected_version}"', moon_mod)
            moon_pkg = (module / "moon.pkg").read_text(encoding="utf-8")
            self.assertEqual(len(MOD.PORTABLE_PUBLIC_IMPORTS), 21)
            for pkg, _alias in MOD.PORTABLE_PUBLIC_IMPORTS:
                self.assertIn(f'"{pkg}"', moon_pkg)
            self.assertTrue((module / "consumer_test.mbt").is_file())

    def test_parse_targets_rejects_unknown_and_empty(self):
        self.assertEqual(
            MOD.parse_targets("wasm, js , native"),
            ["wasm", "js", "native"],
        )
        with self.assertRaises(ValueError):
            MOD.parse_targets(" , ")
        with self.assertRaises(ValueError):
            MOD.parse_targets("llvm")
