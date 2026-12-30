import os
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CC_WRAPPER = ROOT / "script" / "linux_text_cc.sh"
AR_WRAPPER = ROOT / "script" / "ar"
RANLIB_WRAPPER = ROOT / "script" / "ranlib"

FAKE_PKG_CONFIG = """#!/bin/sh
case "$1" in
  --atleast-version=1.50) exit {version_status} ;;
  --cflags)
    printf '%s\\n' "{cflags}"
    exit {cflags_status}
    ;;
  --libs) printf '%s\\n' "{libs}" ;;
  *) exit 9 ;;
esac
"""

FAKE_COMPILER = """#!/bin/sh
printf '%s\\n' "$@" > "$CAPTURE"
"""

FAKE_TOOL = """#!/bin/sh
printf '%s\\n' "$@" > "$CAPTURE"
"""


def write_tool(path: Path, text: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    path.chmod(0o755)
    return path


class LinuxTextCCWrapperTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory(prefix="gpui-linux-text-cc-")
        self.root = Path(self.temp.name)
        self.addCleanup(self.temp.cleanup)
        self.capture = self.root / "capture.txt"
        self.compiler = write_tool(self.root / "fakecc", FAKE_COMPILER)

    def run_wrapper(
        self,
        *args: str,
        env: dict[str, str] | None = None,
    ) -> subprocess.CompletedProcess[str]:
        base = {
            **os.environ,
            "GPUI_LINUX_TEXT_CC": str(self.compiler),
            "CAPTURE": str(self.capture),
            "CPPFLAGS": "",
            "CFLAGS": "",
            "LDFLAGS": "",
        }
        if env:
            base.update(env)
        return subprocess.run(
            ["/bin/sh", str(CC_WRAPPER), *args],
            capture_output=True,
            text=True,
            env=base,
        )

    def captured(self) -> list[str]:
        return self.capture.read_text(encoding="utf-8").splitlines()

    def pkg_config(self, **values: object) -> str:
        defaults = {
            "version_status": 0,
            "cflags_status": 0,
            "cflags": "-I/fake/pango -DPANGO=1",
            "libs": "-lpangoft2 -lfontconfig",
        }
        defaults.update(values)
        return str(write_tool(self.root / "fake-pkg-config", FAKE_PKG_CONFIG.format(**defaults)))

    def test_composes_flags_in_the_legacy_order(self) -> None:
        pkg = self.pkg_config()
        result = self.run_wrapper(
            "-c",
            "foo.c",
            "-o",
            "foo.o",
            env={
                "PKG_CONFIG": pkg,
                "CPPFLAGS": "-DCPP",
                "CFLAGS": "-DCFLAGS",
                "LDFLAGS": "-LLD",
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            self.captured(),
            [
                "-I/fake/pango",
                "-DPANGO=1",
                "-DCPP",
                "-c",
                "foo.c",
                "-o",
                "foo.o",
                "-DCFLAGS",
                "-LLD",
                "-lpangoft2",
                "-lfontconfig",
            ],
        )

    def test_empty_project_flags_do_not_add_arguments(self) -> None:
        result = self.run_wrapper("main.c", env={"PKG_CONFIG": self.pkg_config()})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn("", self.captured())

    def test_compiler_path_with_spaces_stays_one_argument(self) -> None:
        spaced = write_tool(self.root / "fake tools" / "cc compiler", FAKE_COMPILER)
        result = self.run_wrapper(
            "-c",
            "foo.c",
            env={"PKG_CONFIG": self.pkg_config(), "GPUI_LINUX_TEXT_CC": str(spaced)},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        captured = self.captured()
        self.assertIn("-c", captured)
        self.assertIn("foo.c", captured)
        self.assertIn("-I/fake/pango", captured)

    def test_outdated_pangoft2_fails_with_the_version_message(self) -> None:
        pkg = self.pkg_config(version_status=1)
        result = self.run_wrapper(
            "main.c",
            env={"PKG_CONFIG": pkg},
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("PangoFT2 1.50 or newer", result.stderr)

    def test_missing_pkg_config_fails_with_the_install_message(self) -> None:
        result = self.run_wrapper(
            "main.c",
            env={"PKG_CONFIG": str(self.root / "missing-pkg-config")},
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("requires pkg-config metadata for pangoft2", result.stderr)

    def test_cflags_failure_reports_the_discovery_error(self) -> None:
        pkg = self.pkg_config(cflags_status=1)
        result = self.run_wrapper("main.c", env={"PKG_CONFIG": pkg})
        self.assertEqual(result.returncode, 2)
        self.assertIn("requires pkg-config metadata for pangoft2", result.stderr)

    def test_empty_compiler_is_rejected(self) -> None:
        result = self.run_wrapper(
            "main.c",
            env={"PKG_CONFIG": self.pkg_config(), "GPUI_LINUX_TEXT_CC": ""},
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("GPUI_LINUX_TEXT_CC must name a compiler", result.stderr)

    def test_ar_forwards_the_selected_tool(self) -> None:
        tool = write_tool(self.root / "fake-ar", FAKE_TOOL)
        result = subprocess.run(
            ["/bin/sh", str(AR_WRAPPER), "-q", "lib.a", "a.o"],
            capture_output=True,
            text=True,
            env={**os.environ, "AR": str(tool), "CAPTURE": str(self.capture)},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.captured(), ["-q", "lib.a", "a.o"])

    def test_ranlib_forwards_the_selected_tool(self) -> None:
        tool = write_tool(self.root / "fake-ranlib", FAKE_TOOL)
        result = subprocess.run(
            ["/bin/sh", str(RANLIB_WRAPPER), "lib.a"],
            capture_output=True,
            text=True,
            env={**os.environ, "RANLIB": str(tool), "CAPTURE": str(self.capture)},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.captured(), ["lib.a"])

    def test_empty_ar_is_rejected(self) -> None:
        result = subprocess.run(
            ["/bin/sh", str(AR_WRAPPER)],
            capture_output=True,
            text=True,
            env={**os.environ, "AR": ""},
        )
        self.assertEqual(result.returncode, 1)
        self.assertIn("AR must name an archiver", result.stderr)

    def test_packages_reference_the_shell_wrapper_only(self) -> None:
        manifests = [
            path
            for path in ROOT.rglob("moon.pkg")
            if "_build" not in path.parts and ".mooncakes" not in path.parts
        ]
        referencing = [path for path in manifests if "linux_text_cc" in path.read_text()]
        self.assertTrue(referencing)
        for path in referencing:
            text = path.read_text()
            self.assertIn('"script/linux_text_cc.sh"', text)
            self.assertNotIn(".py", text)

    def test_wrappers_are_executable_and_use_posix_sh(self) -> None:
        for path in (CC_WRAPPER, AR_WRAPPER, RANLIB_WRAPPER):
            self.assertTrue(os.access(path, os.X_OK), f"{path} is not executable")
            self.assertEqual(path.read_text().splitlines()[0], "#!/bin/sh")

    def test_darwin_strips_wayland_flags_without_pkg_config(self) -> None:
        result = self.run_wrapper(
            "app.o",
            "-lwayland-client",
            "-lwayland-cursor",
            "-lwayland-egl",
            "-lEGL",
            "-lGLESv2",
            "-lxkbcommon",
            "-lpthread",
            "-lm",
            env={
                "GPUI_LINUX_TEXT_HOST_OS": "Darwin",
                "PKG_CONFIG": str(self.root / "missing-pkg-config"),
                "CPPFLAGS": "-DA -DB",
                "CFLAGS": "-O2 -g",
                "LDFLAGS": "-L/a -L/b",
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            self.captured(),
            ["-DA", "-DB", "app.o", "-lpthread", "-lm", "-O2", "-g", "-L/a", "-L/b"],
        )

    def test_linux_without_wayland_dev_strips_wayland_libs(self) -> None:
        result = self.run_wrapper(
            "_build/ubuntu/test.o",
            "-lwayland-client",
            "-lwayland-cursor",
            "-lwayland-egl",
            "-lEGL",
            "-lGLESv2",
            "-lxkbcommon",
            "-lpthread",
            env={
                "GPUI_LINUX_TEXT_HOST_OS": "Linux",
                "PKG_CONFIG": self.pkg_config(),
                "CFLAGS": "-O2 -g",
                "LDFLAGS": "-L/a -L/b",
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        captured = self.captured()
        for forbidden in (
            "-lwayland-client",
            "-lwayland-cursor",
            "-lwayland-egl",
            "-lEGL",
            "-lGLESv2",
            "-lxkbcommon",
        ):
            self.assertNotIn(forbidden, captured)
        self.assertIn("-lpthread", captured)
        self.assertIn("-O2", captured)
        self.assertIn("-g", captured)
        self.assertIn("-L/a", captured)
        self.assertIn("-L/b", captured)

    def test_non_ubuntu_path_with_ubuntu_dir_does_not_link_wayland(self) -> None:
        wayland_pkg = write_tool(
            self.root / "fake-wayland-pkg-config-2",
            """#!/bin/sh
case "$1" in
  --atleast-version=1.50) exit 0 ;;
  --exists) exit 0 ;;
  --cflags) printf '%s\\n' "-I/fake/pango" ;;
  --libs)
    if [ "$2" = "wayland-client" ]; then
      printf '%s\\n' "-lwayland-client -lwayland-cursor -lwayland-egl -lEGL -lGLESv2 -lxkbcommon"
    else
      printf '%s\\n' "-lpangoft2 -lfontconfig"
    fi
    ;;
  *) exit 9 ;;
esac
""",
        )
        result = self.run_wrapper(
            "/home/ubuntu/workspace/app.o",
            "-lpthread",
            env={
                "GPUI_LINUX_TEXT_HOST_OS": "Linux",
                "PKG_CONFIG": str(wayland_pkg),
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        captured = self.captured()
        self.assertNotIn("-lwayland-client", captured)
        self.assertIn("-lpthread", captured)

    def test_linux_with_wayland_dev_links_ubuntu_targets(self) -> None:
        wayland_pkg = write_tool(
            self.root / "fake-wayland-pkg-config",
            """#!/bin/sh
case "$1" in
  --atleast-version=1.50) exit 0 ;;
  --exists) exit 0 ;;
  --cflags) printf '%s\\n' "-I/fake/pango" ;;
  --libs)
    if [ "$2" = "wayland-client" ]; then
      printf '%s\\n' "-lwayland-client -lwayland-cursor -lwayland-egl -lEGL -lGLESv2 -lxkbcommon"
    else
      printf '%s\\n' "-lpangoft2 -lfontconfig"
    fi
    ;;
  *) exit 9 ;;
esac
""",
        )
        result = self.run_wrapper(
            "_build/native/debug/test/ubuntu/ubuntu.o",
            "-lpthread",
            env={
                "GPUI_LINUX_TEXT_HOST_OS": "Linux",
                "PKG_CONFIG": str(wayland_pkg),
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        captured = self.captured()
        self.assertIn("-lwayland-client", captured)
        self.assertIn("-lwayland-cursor", captured)
        self.assertIn("-lwayland-egl", captured)
        self.assertIn("-lEGL", captured)
        self.assertIn("-lGLESv2", captured)
        self.assertIn("-lxkbcommon", captured)

    def test_ubuntu_manifest_does_not_unconditionally_link_wayland(self) -> None:
        ubuntu_pkg = (ROOT / "ubuntu" / "moon.pkg").read_text(encoding="utf-8")
        self.assertNotIn("-lwayland-client", ubuntu_pkg)
        self.assertNotIn("-lwayland-cursor", ubuntu_pkg)
        self.assertNotIn("-lwayland-egl", ubuntu_pkg)
        for stub in (
            "xdg-shell-client-protocol.h",
            "xdg-shell-protocol.c",
            "text-input-v1-client-protocol.h",
            "text-input-v1-protocol.c",
        ):
            self.assertTrue(
                (ROOT / "ubuntu" / stub).is_file(),
                f"bundled protocol stub missing: ubuntu/{stub}",
            )


if __name__ == "__main__":
    unittest.main()
