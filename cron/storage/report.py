#!/usr/bin/env python3
"""Report storage growth and budget breaches for the prod Docker host.

Docker, Postgres, backups, and the disk all grow quietly between cleanups.
This prints one JSON report (and a human line per breach) so a cron can ship
it to VictoriaLogs or a human can read it:

    python cron/storage/report.py
    python cron/storage/report.py --backup-dir /home/tony/backups
    python cron/storage/report.py --fail-on-budget   # exit 1 when over

Budgets come from the environment (all optional):
    STORAGE_IMAGE_BUDGET_GB (40), STORAGE_CACHE_BUDGET_GB (60),
    STORAGE_DB_BUDGET_GB (5), STORAGE_BACKUP_MAX_AGE_HOURS (48),
    STORAGE_MIN_FREE_PERCENT (10).

Read-only: it runs docker/psql queries and stat calls, never prunes.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from datetime import UTC, datetime
from pathlib import Path

COMMAND_TIMEOUT_SECONDS = 120
# Docker prints decimal units (GB = 10^9), so budgets use the same scale.
BYTES_PER_GB = 1000**3
PERCENT = 100
SECONDS_PER_HOUR = 3600
POSTGRES_CONTAINER = "deploy-postgres-1"
DATABASE_SQL = "select datname, pg_database_size(datname) from pg_database where datname not like 'template%'"
SIZE_UNITS = {"B": 1, "kB": 1000, "MB": 1000**2, "GB": 1000**3, "TB": 1000**4}

DEFAULTS = {
    "imageBudgetGb": 40.0,
    "cacheBudgetGb": 60.0,
    "dbBudgetGb": 5.0,
    "backupMaxAgeHours": 48.0,
    "minFreePercent": 10.0,
}


def run(argv: list[str]) -> tuple[int, str]:
    """Run one command with a timeout; never raise for a missing or hung tool."""
    try:
        done = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=COMMAND_TIMEOUT_SECONDS,
            check=False,
        )
    except FileNotFoundError:
        return 127, "command not found"
    except subprocess.TimeoutExpired:
        return -1, "timed out"
    return done.returncode, (done.stdout + done.stderr).strip()


def parse_size(text: str) -> float:
    """Docker reports '20.44GB'; return bytes, or 0 when unparsable."""
    cleaned = text.strip()
    for unit in ("TB", "GB", "MB", "kB", "B"):
        if cleaned.endswith(unit):
            try:
                return float(cleaned[: -len(unit)]) * SIZE_UNITS[unit]
            except ValueError:
                return 0.0
    return 0.0


def docker_usage() -> dict[str, dict[str, float]]:
    """Size and reclaimable bytes per docker system df row (images, cache, ...)."""
    code, output = run(["docker", "system", "df", "--format", "{{json .}}"])
    if code != 0:
        return {}
    usage: dict[str, dict[str, float]] = {}
    for line in output.splitlines():
        try:
            row = json.loads(line)
        except json.JSONDecodeError:
            continue
        kind = str(row.get("Type", "")).strip().lower()
        if kind:
            usage[kind] = {
                "size": parse_size(str(row.get("Size", ""))),
                "reclaimable": parse_size(str(row.get("Reclaimable", ""))),
            }
    return usage


def database_sizes() -> dict[str, int]:
    """Bytes per Postgres database, read through the running container."""
    argv = [
        "docker",
        "exec",
        POSTGRES_CONTAINER,
        "sh",
        "-c",
        f'psql -U "$POSTGRES_USER" -d postgres -Atc "{DATABASE_SQL}"',
    ]
    code, output = run(argv)
    if code != 0:
        return {}
    sizes: dict[str, int] = {}
    for line in output.splitlines():
        name, _, value = line.partition("|")
        if name and value.isdigit():
            sizes[name] = int(value)
    return sizes


def backup_summary(directory: str | None) -> dict[str, object]:
    """File count, bytes, and age of the newest file under the backup directory."""
    summary: dict[str, object] = {
        "path": directory,
        "files": 0,
        "bytes": 0,
        "newestAgeHours": None,
    }
    if not directory:
        return summary
    root = Path(directory)
    if not root.is_dir():
        summary["error"] = "backup directory does not exist"
        return summary
    files = [path for path in root.rglob("*") if path.is_file()]
    newest = max((path.stat().st_mtime for path in files), default=0)
    summary["files"] = len(files)
    summary["bytes"] = sum(path.stat().st_size for path in files)
    if newest:
        summary["newestAgeHours"] = round((time.time() - newest) / SECONDS_PER_HOUR, 1)
    return summary


def disk_summary() -> dict[str, int]:
    usage = shutil.disk_usage(Path(os.path.abspath(os.sep)))
    return {"freeBytes": usage.free, "totalBytes": usage.total}


def env_float(name: str, default: float) -> float:
    try:
        return float(os.environ.get(name, "") or default)
    except ValueError:
        return default


def budgets_from_env() -> dict[str, float]:
    return {
        "imageBudgetGb": env_float(
            "STORAGE_IMAGE_BUDGET_GB", DEFAULTS["imageBudgetGb"]
        ),
        "cacheBudgetGb": env_float(
            "STORAGE_CACHE_BUDGET_GB", DEFAULTS["cacheBudgetGb"]
        ),
        "dbBudgetGb": env_float("STORAGE_DB_BUDGET_GB", DEFAULTS["dbBudgetGb"]),
        "backupMaxAgeHours": env_float(
            "STORAGE_BACKUP_MAX_AGE_HOURS", DEFAULTS["backupMaxAgeHours"]
        ),
        "minFreePercent": env_float(
            "STORAGE_MIN_FREE_PERCENT", DEFAULTS["minFreePercent"]
        ),
    }


def entry_size(entry: object) -> float:
    """Size field of one docker system df row, 0 when absent or malformed."""
    if not isinstance(entry, dict):
        return 0.0
    value = entry.get("size", 0)
    return float(value) if isinstance(value, (int, float)) else 0.0


def number_of(value: object) -> float | None:
    return float(value) if isinstance(value, (int, float)) else None


def over_budget(report: dict[str, object], budgets: dict[str, float]) -> list[str]:
    """Human-readable breaches, empty when everything fits its budget."""
    problems: list[str] = []
    docker = report.get("docker")
    docker_map = docker if isinstance(docker, dict) else {}
    images = entry_size(docker_map.get("images"))
    cache = entry_size(docker_map.get("build cache"))
    databases_raw = report.get("databases")
    databases = (
        sum(value for value in databases_raw.values() if isinstance(value, int))
        if isinstance(databases_raw, dict)
        else 0
    )
    disk = report.get("disk")
    disk_map = disk if isinstance(disk, dict) else {}
    backups = report.get("backups")
    backup_map = backups if isinstance(backups, dict) else {}
    if images > budgets["imageBudgetGb"] * BYTES_PER_GB:
        problems.append(
            f"images {images / BYTES_PER_GB:.1f} GB over {budgets['imageBudgetGb']:g} GB"
        )
    if cache > budgets["cacheBudgetGb"] * BYTES_PER_GB:
        problems.append(
            f"build cache {cache / BYTES_PER_GB:.1f} GB over {budgets['cacheBudgetGb']:g} GB"
        )
    if databases > budgets["dbBudgetGb"] * BYTES_PER_GB:
        problems.append(
            f"databases {databases / BYTES_PER_GB:.1f} GB over {budgets['dbBudgetGb']:g} GB"
        )
    age = number_of(backup_map.get("newestAgeHours"))
    if age is None or age > budgets["backupMaxAgeHours"]:
        problems.append(
            f"backups missing or older than {budgets['backupMaxAgeHours']:g} h"
        )
    free = number_of(disk_map.get("freeBytes")) or 0.0
    total = number_of(disk_map.get("totalBytes")) or 0.0
    if total and free / total * PERCENT < budgets["minFreePercent"]:
        problems.append(
            f"disk free {free / total * PERCENT:.0f}% under {budgets['minFreePercent']:g}%"
        )
    return problems


def build_report(backup_dir: str | None) -> dict[str, object]:
    return {
        "generatedAt": datetime.now(UTC).isoformat(),
        "disk": disk_summary(),
        "docker": docker_usage(),
        "databases": database_sizes(),
        "backups": backup_summary(backup_dir),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Report storage growth and budget breaches."
    )
    parser.add_argument(
        "--backup-dir",
        default=os.environ.get("STORAGE_BACKUP_DIR"),
        help="where backups land",
    )
    parser.add_argument(
        "--fail-on-budget", action="store_true", help="exit 1 when a budget is exceeded"
    )
    args = parser.parse_args(argv)

    report = build_report(args.backup_dir)
    problems = over_budget(report, budgets_from_env())
    report["overBudget"] = problems
    print(json.dumps(report, indent=2))
    for problem in problems:
        print(f"over budget: {problem}", file=sys.stderr)
    return 1 if problems and args.fail_on_budget else 0


if __name__ == "__main__":
    raise SystemExit(main())
