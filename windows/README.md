# windows/

Windows-only admin scripts. The rest of this repo is Linux/WSL or OS-agnostic.
macOS client bootstrap is `macos/`, not here.

```
windows/
├── powershell/    PowerShell profile (hub + env/aliases/functions/prompt)
└── scripts/       one-shot admin scripts (install-tools, install-profile, ...)
```

Run from PowerShell at the repo root, or right-click a `.ps1` → Run with PowerShell (it will UAC-elevate when needed).

```
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/install-tools.ps1
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/install-profile.ps1
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/set-powershell-start-home.ps1
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/restart-audio.ps1
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/deploy-ops-vpn.ps1 --remote up
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/connect-ops-vpn.ps1 -Config .\laptop.conf
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/add-lan-host.ps1
pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/setup-docker-wsl.ps1
```

`install-tools.ps1` takes `-DryRun` (list only) and `-Force` (reinstall all).
It installs the Docker CLI and Compose plugin (no Docker Desktop) and links
`docker compose` into `~\.docker\cli-plugins`.
It also installs `which`, Go, JDK 21, Gradle, rustup, ruff/mypy (via uv, `~\.local\bin` on the
user PATH), git-delta, gitleaks, osv-scanner, ast-grep, and the user-wide
AGENTS.md (`%APPDATA%\agents\AGENTS.md`, OpenCode pointer at
`~\.config\opencode\AGENTS.md` — symlink, or a copy if Windows lacks symlink
privilege).
`install-profile.ps1` supports `-WhatIf`, and backs up existing profiles to
`~/.windows-profile-backup/<timestamp>/` (per shell: `WindowsPowerShell`, `PowerShell`).
`set-powershell-start-home.ps1` sets Start Menu / Desktop PowerShell shortcuts
and Windows Terminal PowerShell profiles to open in `%USERPROFILE%`. Supports
`-WhatIf`. Explorer "Open here" and IDE terminals are left alone.
`setup-docker-wsl.ps1` points the Windows docker CLI at the Docker Engine in WSL
(`tcp://127.0.0.1:2375`, loopback only) via a systemd drop-in, run as root through
`wsl -u root` (no password prompt). The distro must already have Docker Engine.
Idempotent; supports `-Distro` and `-DryRun`. `profile-env.ps1` sets `DOCKER_HOST`
in new shells.
`add-lan-host.ps1` maps `thinkpad.lan` to `10.0.0.63` in the Windows hosts file
(idempotent, backs up hosts, self-elevates). Supports `-WhatIf`. Restart Chrome
afterward (it caches DNS), then open `https://thinkpad.lan/`.
