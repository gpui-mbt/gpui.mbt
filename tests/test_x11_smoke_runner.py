import platform
import subprocess
import unittest
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
RUNNER_SCRIPT = REPO_ROOT / "scripts" / "run_x11_smoke_xvfb.sh"


class TestX11SmokeRunnerProcCounting(unittest.TestCase):
    @unittest.skipUnless(platform.system() == "Linux", "procps process-group test runs on Linux")
    def test_process_group_counting_cases(self) -> None:
        result = subprocess.run(
            ["bash", str(RUNNER_SCRIPT), "--self-test-proc"],
            cwd=REPO_ROOT,
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        self.assertEqual(
            result.returncode,
            0,
            f"stdout:\n{result.stdout}\nstderr:\n{result.stderr}",
        )
        self.assertIn("X11_SMOKE_RUNNER_PROC_SELF_TEST_PASS cases=4", result.stdout)


if __name__ == "__main__":
    unittest.main()
