import re
import subprocess
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]

# Strip comments before scanning so commented-out link/pkgtype entries do not
# count. These manifests only need the simple line/block comment forms.
BLOCK_COMMENT_RE = re.compile(r"/\*.*?\*/", re.DOTALL)
LINE_COMMENT_RE = re.compile(r"//[^\n]*")

# Detect `link` anywhere in the manifest, including `options(link: { ... })`.
LINK_RE = re.compile(r"\blink\s*:")

# `pkgtype` may span lines, carry extra attributes/whitespace and an optional
# trailing comma; the kind is captured for the assertions below.
PKGTYPE_RE = re.compile(r'\bpkgtype\s*\([^)]*?\bkind\s*:\s*"([a-z_]+)"[^)]*\)')

NATIVE_LINK_MANIFESTS = (
    "headless_egl/moon.pkg",
    "platform/linux_text/moon.pkg",
    "platform/macos_text/moon.pkg",
    "ubuntu/moon.pkg",
    "x11/moon.pkg",
)


def strip_comments(text: str) -> str:
    text = BLOCK_COMMENT_RE.sub("", text)
    return LINE_COMMENT_RE.sub("", text)


def tracked_manifests() -> list[str]:
    """Tracked package manifests only; untracked cache trees are ignored."""
    completed = subprocess.run(
        ["git", "ls-files", "-z", "--", "moon.pkg", "*/moon.pkg"],
        cwd=ROOT,
        check=True,
        capture_output=True,
    )
    return [entry for entry in completed.stdout.decode("utf-8").split("\0") if entry]


def manifest_text(rel: str) -> str:
    return strip_comments((ROOT / rel).read_text(encoding="utf-8"))


def pkgtype_kind(text: str) -> str | None:
    match = PKGTYPE_RE.search(text)
    return match.group(1) if match else None


class ManifestPkgtypeTests(unittest.TestCase):
    """Guard the package-kind declarations required on link-configured packages.

    The old `link:` block without `pkgtype` is a deprecated manifest form
    (`E0027`), accepted only for compatibility and scheduled for removal.
    """

    def test_detection_handles_inline_and_multiline_forms(self) -> None:
        self.assertTrue(LINK_RE.search(strip_comments('options(link: { "js": {} })')))
        self.assertFalse(LINK_RE.search(strip_comments("// link: disabled\noptions()")))
        self.assertFalse(LINK_RE.search(strip_comments("/* link: disabled */\noptions()")))
        self.assertEqual(
            pkgtype_kind(strip_comments('pkgtype(kind: "library")')),
            "library",
        )
        self.assertEqual(
            pkgtype_kind(
                strip_comments('pkgtype(\n  kind: "library", // native\n)'),
            ),
            "library",
        )
        self.assertIsNone(pkgtype_kind(strip_comments('// pkgtype(kind: "library")')))

    def test_link_configured_packages_declare_pkgtype(self) -> None:
        offenders = []
        checked = []
        for rel in tracked_manifests():
            text = manifest_text(rel)
            if not LINK_RE.search(text):
                continue
            checked.append(rel)
            if pkgtype_kind(text) is None:
                offenders.append(rel)
        self.assertEqual(offenders, [])
        self.assertTrue(set(NATIVE_LINK_MANIFESTS).issubset(set(checked)), checked)

    def test_native_link_manifests_are_libraries(self) -> None:
        for rel in NATIVE_LINK_MANIFESTS:
            self.assertEqual(pkgtype_kind(manifest_text(rel)), "library", rel)


if __name__ == "__main__":
    unittest.main()
