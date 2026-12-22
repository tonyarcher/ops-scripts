#!/usr/bin/env python3
"""Offline tests for the storage report: size parsing, budgets, backup summary."""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("storage_report", ROOT / "report.py")
assert _spec is not None and _spec.loader is not None
report = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(report)

GB = report.BYTES_PER_GB
BUDGETS: dict[str, float] = dict(report.DEFAULTS)


class Sizes(unittest.TestCase):
    def test_units(self) -> None:
        self.assertEqual(report.parse_size("1.5GB"), 1.5 * GB)
        self.assertEqual(report.parse_size("20MB"), 20 * 1000**2)
        self.assertEqual(report.parse_size("7B"), 7)

    def test_unparsable_is_zero(self) -> None:
        self.assertEqual(report.parse_size(""), 0)
        self.assertEqual(report.parse_size("lots"), 0)
        self.assertEqual(report.parse_size("12XB"), 0)


class Budgets(unittest.TestCase):
    def make_report(
        self,
        images: float = 0,
        cache: float = 0,
        databases: dict[str, int] | None = None,
        backup_age: float | None = 1.0,
        free: int = 50,
    ) -> dict[str, object]:
        return {
            "docker": {"images": {"size": images}, "build cache": {"size": cache}},
            "databases": databases or {},
            "backups": {"newestAgeHours": backup_age},
            "disk": {"freeBytes": free, "totalBytes": 100},
        }

    def test_within_budget_is_empty(self) -> None:
        self.assertEqual(report.over_budget(self.make_report(), BUDGETS), [])

    def test_images_over_budget(self) -> None:
        problems = report.over_budget(self.make_report(images=41 * GB), BUDGETS)
        self.assertTrue(any("images" in problem for problem in problems), problems)

    def test_cache_over_budget(self) -> None:
        problems = report.over_budget(self.make_report(cache=61 * GB), BUDGETS)
        self.assertTrue(any("build cache" in problem for problem in problems), problems)

    def test_databases_over_budget(self) -> None:
        problems = report.over_budget(
            self.make_report(databases={"times_up": int(6 * GB)}), BUDGETS
        )
        self.assertTrue(any("databases" in problem for problem in problems), problems)

    def test_missing_or_stale_backups(self) -> None:
        for age in (None, 100.0):
            problems = report.over_budget(self.make_report(backup_age=age), BUDGETS)
            self.assertTrue(any("backups" in problem for problem in problems), problems)

    def test_low_disk(self) -> None:
        problems = report.over_budget(self.make_report(free=5), BUDGETS)
        self.assertTrue(any("disk free" in problem for problem in problems), problems)


class Backups(unittest.TestCase):
    def test_missing_directory_is_flagged(self) -> None:
        summary = report.backup_summary("does-not-exist")
        self.assertEqual(summary["files"], 0)
        self.assertIn("error", summary)

    def test_counts_files_and_age(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "a.dump").write_text("abc")
            Path(tmp, "b.dump").write_text("de")
            summary = report.backup_summary(tmp)
        self.assertEqual(summary["files"], 2)
        self.assertEqual(summary["bytes"], 5)
        self.assertIsNotNone(summary["newestAgeHours"])

    def test_empty_directory_has_no_age(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            summary = report.backup_summary(tmp)
        self.assertEqual(summary["files"], 0)
        self.assertIsNone(summary["newestAgeHours"])


if __name__ == "__main__":
    unittest.main()
