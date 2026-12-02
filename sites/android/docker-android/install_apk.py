#!/usr/bin/env python3
"""Install an APK into the local Docker Android emulator via ADB.

What: connects adb to localhost:5555 (or ADB_PORT) and runs adb install -r.
Run:  python sites/android/docker-android/install_apk.py path/to/app.apk
Env:  ADB_PORT=5555 (optional, default 5555)
      ADB_SERIAL=localhost:5555 (optional override)

Requires: adb on PATH (Android Platform Tools).
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path


def run(cmd: list[str]) -> int:
    print("+", " ".join(cmd), flush=True)
    return subprocess.run(cmd, check=False).returncode


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Install APK into Docker Android emulator"
    )
    parser.add_argument("apk", help="Path to .apk file")
    parser.add_argument(
        "--serial",
        default=os.environ.get("ADB_SERIAL", ""),
        help="ADB serial (default localhost:$ADB_PORT)",
    )
    args = parser.parse_args()

    if shutil.which("adb") is None:
        print(
            "error: adb not found on PATH. Install Android Platform Tools.",
            file=sys.stderr,
        )
        return 2

    apk = Path(args.apk)
    if not apk.is_file():
        print(f"error: apk not found: {apk}", file=sys.stderr)
        return 2

    port = os.environ.get("ADB_PORT", "5555")
    serial = args.serial or f"localhost:{port}"

    rc = run(["adb", "connect", serial])
    if rc != 0:
        print(
            f"warning: adb connect returned {rc}; continuing to install attempt",
            file=sys.stderr,
        )

    rc = run(["adb", "-s", serial, "install", "-r", str(apk)])
    if rc != 0:
        print("error: adb install failed", file=sys.stderr)
        return rc

    print(f"ok: installed {apk.name} on {serial}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
