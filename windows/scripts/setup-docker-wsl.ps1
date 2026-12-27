# Point the Windows docker CLI at the Docker Engine running inside WSL.
#
# Installs nothing. It writes a systemd drop-in for dockerd that also listens
# on tcp://127.0.0.1:2375 (loopback only, never the LAN), restarts the service
# only when the drop-in changed or the port is not listening, and verifies the
# Windows client can reach it. WSL runs the root steps with `wsl -u root`, so
# no password prompt and no UAC.
#
# Prereqs: WSL with a distro that has Docker Engine installed
# (sudo apt install docker.io, or docker-ce), and Docker.DockerCLI plus
# Docker.DockerCompose on Windows (install-tools.ps1 installs both).
#
# Run:
#   pwsh -NoProfile -File windows/scripts/setup-docker-wsl.ps1
#   pwsh ... -File windows/scripts/setup-docker-wsl.ps1 -Distro Ubuntu -DryRun

[CmdletBinding()]
param(
    [string]$Distro = 'Ubuntu',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command wsl -ErrorAction SilentlyContinue)) {
    throw 'wsl not found -- enable the Windows Subsystem for Linux first.'
}

$env:WSL_UTF8 = '1'
$distros = @(wsl -l -q | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ })
if ($distros -notcontains $Distro) {
    throw "WSL distro '$Distro' not found. Installed: $($distros -join ', ')"
}

$remote = @'
set -e
drop=/etc/systemd/system/docker.service.d/tcp.conf
desired='[Service]
ExecStart=
ExecStart=/usr/bin/dockerd -H fd:// -H tcp://127.0.0.1:2375 --containerd=/run/containerd/containerd.sock'
mkdir -p "$(dirname "$drop")"
changed=0
if [ ! -f "$drop" ] || [ "$(cat "$drop")" != "$desired" ]; then
    if [ -f "$drop" ]; then cp "$drop" "$drop.bak"; fi
    printf '%s\n' "$desired" > "$drop"
    changed=1
    systemctl daemon-reload
fi
if [ "$changed" = 1 ] || ! ss -ltn | grep -q '127.0.0.1:2375'; then
    systemctl restart docker
fi
systemctl is-active docker
ss -ltn | grep '127.0.0.1:2375' >/dev/null && echo 'listening on 127.0.0.1:2375'
'@

if ($DryRun) {
    Write-Host "would configure dockerd in WSL '$Distro' to listen on 127.0.0.1:2375"
    Write-Host 'would set DOCKER_HOST for this process and verify the client'
    return
}

$tmp = Join-Path $env:TEMP 'setup-docker-wsl.sh'
[System.IO.File]::WriteAllText($tmp, ($remote -replace "`r`n", "`n"), [System.Text.UTF8Encoding]::new($false))
$drive = $tmp.Substring(0, 1).ToLower()
$rest = $tmp.Substring(2).Replace('\', '/')
$wslPath = "/mnt/$drive$rest"

Write-Host "==> configuring Docker in WSL '$Distro'"
wsl -d $Distro -u root -- bash $wslPath
$code = $LASTEXITCODE
Remove-Item $tmp -Force -ErrorAction SilentlyContinue
if ($code -ne 0) { throw "WSL docker setup failed with exit code $code" }

$env:DOCKER_HOST = 'tcp://127.0.0.1:2375'
if (Get-Command docker -ErrorAction SilentlyContinue) {
    Write-Host '==> verifying the Windows client'
    docker version --format 'client {{.Client.Version}} / server {{.Server.Version}}'
    if ($LASTEXITCODE -ne 0) { throw 'docker client cannot reach tcp://127.0.0.1:2375' }
    Write-Host 'DOCKER_HOST is set for this process; profile-env.ps1 sets it in new shells.'
}
else {
    Write-Host 'docker CLI not on PATH -- run install-tools.ps1 first.'
}
