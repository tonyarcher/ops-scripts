#!/usr/bin/env python3
"""Reclaim Docker disk space from build cache, dangling images, and optionally
stopped containers or unused volumes.

Docker never garbage-collects on its own: repeated image builds (one per deploy)
leave build cache and dangling layers behind until something prunes them. This
is the manual/scheduled cleanup for that, safe by default: it only removes build
cache older than --days and dangling images, never images a container uses.

Usage:
    python cron/docker/cleanup.py                  # cache older than 7 days + dangling images
    python cron/docker/cleanup.py --days 30        # keep a month of build cache
    python cron/docker/cleanup.py --dry-run        # print commands only
    python cron/docker/cleanup.py --containers     # also remove stopped containers
    python cron/docker/cleanup.py --volumes        # also remove unused volumes (destructive)
    python cron/docker/cleanup.py --max-image-gb 25  # cap unused image storage at 25 GB

Requires Docker on PATH and running. Every command has a hard timeout so a
wedged Docker daemon fails this script instead of hanging it.
"""

from __future__ import annotations

import argparse
import subprocess
import sys

DEFAULT_DAYS = 7
COMMAND_TIMEOUT_SECONDS = 600
HOURS_PER_DAY = 24
BYTES_PER_GB = 1024**3
DOCKER_NOT_FOUND = 127
TIMED_OUT = -1
SIZE_UNITS = {"B": 1, "kB": 1000, "MB": 1000**2, "GB": 1000**3, "TB": 1000**4}


def run(argv: list[str]) -> tuple[int, str]:
    """Run one command with a timeout; never raises for a missing or hung docker."""
    try:
        done = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=COMMAND_TIMEOUT_SECONDS,
            check=False,
        )
    except FileNotFoundError:
        return DOCKER_NOT_FOUND, "docker not found on PATH"
    except subprocess.TimeoutExpired:
        return TIMED_OUT, f"timed out after {COMMAND_TIMEOUT_SECONDS}s"
    return done.returncode, (done.stdout + done.stderr).strip()


def disk_report() -> str:
    """Human-readable Docker disk usage, or empty text when the daemon is down."""
    code, output = run(["docker", "system", "df"])
    return output if code == 0 else ""


def parse_size_bytes(text: str) -> float:
    """Docker reports sizes like '20.44GB'; return bytes, or 0 when unparsable."""
    cleaned = text.strip()
    for unit in ("TB", "GB", "MB", "kB", "B"):
        if cleaned.endswith(unit):
            try:
                return float(cleaned[: -len(unit)]) * SIZE_UNITS[unit]
            except ValueError:
                return 0.0
    return 0.0


def image_total_bytes() -> float:
    """Total image storage from docker system df, 0 when the daemon is down."""
    code, output = run(["docker", "system", "df", "--format", "{{.Type}} {{.Size}}"])
    if code != 0:
        return 0.0
    for line in output.splitlines():
        kind, _, size = line.partition(" ")
        if kind.strip() == "Images":
            return parse_size_bytes(size)
    return 0.0


def cleanup_commands(days: int, containers: bool, volumes: bool) -> list[list[str]]:
    """Least destructive first: cache, dangling images, then opt-in extras."""
    commands = [
        [
            "docker",
            "builder",
            "prune",
            "-f",
            "--filter",
            f"until={days * HOURS_PER_DAY}h",
        ],
        ["docker", "image", "prune", "-f"],
    ]
    if containers:
        commands.append(["docker", "container", "prune", "-f"])
    if volumes:
        commands.append(["docker", "volume", "prune", "-f"])
    return commands


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Reclaim Docker disk space.")
    parser.add_argument(
        "--days",
        type=int,
        default=DEFAULT_DAYS,
        help="keep build cache newer than this",
    )
    parser.add_argument(
        "--dry-run", action="store_true", help="print commands without running them"
    )
    parser.add_argument(
        "--containers", action="store_true", help="also remove stopped containers"
    )
    parser.add_argument(
        "--volumes",
        action="store_true",
        help="also remove unused volumes (destructive)",
    )
    parser.add_argument(
        "--max-image-gb",
        type=float,
        default=0,
        help="after pruning, remove unused images when image storage is above this cap (0 = no cap)",
    )
    args = parser.parse_args(argv)

    code, _ = run(["docker", "version", "--format", "{{.Server.Version}}"])
    if code != 0:
        print("Docker is not running; nothing to clean.", file=sys.stderr)
        return 1

    before = disk_report()
    if before:
        print("Before:")
        print(before)

    failures = 0
    for command in cleanup_commands(args.days, args.containers, args.volumes):
        printable = " ".join(command)
        if args.dry_run:
            print(f"would run: {printable}")
            continue
        print(f"$ {printable}")
        code, output = run(command)
        if output:
            print(output)
        if code != 0:
            failures += 1
            print(f"command failed (exit {code})", file=sys.stderr)

    if args.max_image_gb > 0:
        cap = args.max_image_gb * BYTES_PER_GB
        total = image_total_bytes()
        if total > cap:
            print(
                f"image storage {total / BYTES_PER_GB:.2f} GB is over the {args.max_image_gb:g} GB cap"
            )
            command = ["docker", "image", "prune", "-a", "-f"]
            if args.dry_run:
                print(f"would run: {' '.join(command)}")
            else:
                code, output = run(command)
                if output:
                    print(output)
                if code != 0:
                    failures += 1
                    print(f"command failed (exit {code})", file=sys.stderr)
        else:
            print(
                f"image storage {total / BYTES_PER_GB:.2f} GB is under the {args.max_image_gb:g} GB cap"
            )

    after = disk_report()
    if after:
        print("After:")
        print(after)
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
