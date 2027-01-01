import os
import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
PRUNE_DIRS = {"_build", ".git", ".moon", ".mooncakes", "node_modules", "target"}
PKGTYPE_RE = re.compile(r'^\s*pkgtype\(kind:\s*"[a-z_]+"\s*\)\s*$', re.MULTILINE)
LINK_RE = re.compile(r'^\s*link\s*:', re.MULTILINE)


def tracked_manifests():
    for current, dirs, files in os.walk(ROOT):
        dirs[:] = sorted(d for d in dirs if d not in PRUNE_DIRS)
        if "moon.pkg" in files:
            yield Path(current) / "moon.pkg"


class ManifestPkgtypeTests(unittest.TestCase):
    """Guard the package-kind declarations required on link-configured packages.

    The old `link:` block without `pkgtype` is a deprecated manifest form
    (`E0027`), accepted only for compatibility and scheduled for removal.
    """

    def test_link_configured_packages_declare_pkgtype(self) -> None:
        offenders = []
        checked = []
        for manifest in tracked_manifests():
            text = manifest.read_text(encoding="utf-8")
            if not LINK_RE.search(text):
                continue
            rel = manifest.relative_to(ROOT).as_posix()
            checked.append(rel)
            if not PKGTYPE_RE.search(text):
                offenders.append(rel)
        self.assertEqual(offenders, [])
        expected = {
            "headless_egl/moon.pkg",
            "platform/linux_text/moon.pkg",
            "platform/macos_text/moon.pkg",
            "ubuntu/moon.pkg",
            "x11/moon.pkg",
        }
        self.assertTrue(expected.issubset(set(checked)), checked)

    def test_native_link_manifests_are_libraries(self) -> None:
        for rel in (
            "platform/macos_text/moon.pkg",
            "platform/linux_text/moon.pkg",
            "ubuntu/moon.pkg",
            "x11/moon.pkg",
            "headless_egl/moon.pkg",
        ):
            text = (ROOT / rel).read_text(encoding="utf-8")
            self.assertIn('pkgtype(kind: "library")', text, rel)


if __name__ == "__main__":
    unittest.main()
