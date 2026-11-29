"""Tests for the harness-neutral `gates` CLI."""

from __future__ import annotations

import json
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GATES = ROOT / "bin" / "gates"


def run(cwd: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(GATES), *args], cwd=cwd, capture_output=True, text=True)


class GatesCliTests(unittest.TestCase):
    def test_check_passes_when_empty_and_fails_on_open_finding(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            cwd = Path(tmp)
            self.assertEqual(run(cwd, "check").returncode, 0)
            run(cwd, "findings", "add", "--title", "bug", "--evidence", "seen")
            failed = run(cwd, "check", "--json")
            self.assertEqual(failed.returncode, 1)
            self.assertEqual(len(json.loads(failed.stdout)["open_findings"]), 1)
            run(cwd, "findings", "reject", "--id", "F001", "--reason", "not a bug")
            self.assertEqual(run(cwd, "check").returncode, 0)

    def test_project_block_round_trips_and_keeps_user_text(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            cwd = Path(tmp)
            (cwd / "AGENTS.md").write_text("# Mine\n", encoding="utf-8")
            run(cwd, "project", "on")
            run(cwd, "project", "on")
            text = (cwd / "AGENTS.md").read_text(encoding="utf-8")
            self.assertEqual(text.count("harness-gates:begin"), 1)
            run(cwd, "project", "off")
            self.assertEqual((cwd / "AGENTS.md").read_text(encoding="utf-8"), "# Mine\n")

    def test_brief_and_rules_print(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            brief = run(Path(tmp), "brief", "kimi")
            self.assertEqual(brief.returncode, 0)
            self.assertIn("harnesses/kimi/", brief.stdout)
            self.assertEqual(run(Path(tmp), "brief", "nosuch").returncode, 0)
            self.assertIn("working rules", run(Path(tmp), "rules").stdout)


if __name__ == "__main__":
    unittest.main()
