# Windows dev-tool installer. Mirrors `dotfiles/setup.sh --install-tools`
# (ripgrep, eza, fzf, zoxide, jq, bat, fd, which, 7zip) plus vim and the AI/power-user
# extras proven on this box: gh, pwsh 7, lazygit, uv, opencode, ffmpeg, Go,
# JDK 21, Gradle 9.4 (official zip), rustup, git-delta, gitleaks, osv-scanner,
# ast-grep, and the formatters/linters verify.py runs: shellcheck, shfmt,
# hadolint, taplo, ktlint, prettier, PSScriptAnalyzer. uv puts
# ruff/mypy/ty/sqlfluff/yamllint
# in ~/.local/bin; this script persists that
# directory on the user PATH so OpenCode and new shells can find ruff.
# Also installs the user-wide AGENTS.md pointer (symlink or copy).
#
# Idempotent: installed tools are skipped (winget also no-ops on them).
# Needs no admin for user-scope installs; winget self-elevates per package
# when a machine-scope installer (e.g. Git) requires it.
#
# fzf note: the winget build is blocked by some Device Guard policies. When
# its install fails and Go is present, this falls back to
# `go install github.com/junegunn/fzf@latest` (lands in ~/go/bin).
#
# Run:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File windows/scripts/install-tools.ps1
#   pwsh ... -File windows/scripts/install-tools.ps1 -DryRun   (list only)
#   pwsh ... -File windows/scripts/install-tools.ps1 -Force    (reinstall all)
#   pwsh ... -File windows/scripts/install-tools.ps1 -Update   (upgrade all in place;
#     Gradle and ktlint stay on their pinned versions)
#
# Or right-click the .ps1 -> Run with PowerShell.

[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$Force,
    [switch]$Update
)

# Update implies reinstall-latest everywhere. Winget and uv still need their
# own upgrade verbs (plain install no-ops or errors when already installed).
if ($Update) { $Force = $true }

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

# winget id, and the command that proves it is already usable.
$Tools = @(
    @{ Id = 'Git.Git'; Cmd = 'git' }
    @{ Id = 'OpenJS.NodeJS'; Cmd = 'node' }
    @{ Id = 'Python.Python.3.12'; Cmd = 'python' }
    @{ Id = 'GitHub.cli'; Cmd = 'gh' }
    @{ Id = 'Microsoft.PowerShell'; Cmd = 'pwsh' }
    @{ Id = 'BurntSushi.ripgrep.MSVC'; Cmd = 'rg' }
    @{ Id = 'eza-community.eza'; Cmd = 'eza' }
    @{ Id = 'ajeetdsouza.zoxide'; Cmd = 'zoxide' }
    @{ Id = 'jqlang.jq'; Cmd = 'jq' }
    @{ Id = 'sharkdp.bat'; Cmd = 'bat' }
    @{ Id = 'sharkdp.fd'; Cmd = 'fd' }
    @{ Id = 'allankoechke.which'; Cmd = 'which' }
    @{ Id = '7zip.7zip'; Cmd = '7z' }
    @{ Id = 'JesseDuffield.lazygit'; Cmd = 'lazygit' }
    @{ Id = 'astral-sh.uv'; Cmd = 'uv' }
    @{ Id = 'SST.opencode'; Cmd = 'opencode' }
    @{ Id = 'Gyan.FFmpeg'; Cmd = 'ffmpeg' }
    @{ Id = 'vim.vim'; Cmd = 'vim' }
    @{ Id = 'GoLang.Go'; Cmd = 'go' }
    @{ Id = 'Microsoft.OpenJDK.21'; Cmd = 'java' }
    @{ Id = 'Rustlang.Rustup'; Cmd = 'rustup' }
    @{ Id = 'dandavison.delta'; Cmd = 'delta' }
    @{ Id = 'Gitleaks.Gitleaks'; Cmd = 'gitleaks' }
    @{ Id = 'koalaman.shellcheck'; Cmd = 'shellcheck' }
    @{ Id = 'mvdan.shfmt'; Cmd = 'shfmt' }
    @{ Id = 'hadolint.hadolint'; Cmd = 'hadolint' }
    @{ Id = 'tamasfe.taplo'; Cmd = 'taplo' }
    @{ Id = 'Docker.DockerCLI'; Cmd = 'docker' }
    @{ Id = 'Docker.DockerCompose'; Cmd = 'docker-compose' }
)

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Sync-SessionPath {
    # winget edits the registry PATH; refresh this process so just-installed
    # tools resolve without a shell restart.
    $env:Path = [System.Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
    [System.Environment]::GetEnvironmentVariable('Path', 'User')
}

function Test-ToolUsable([string]$Cmd) {
    if (-not (Get-Command $Cmd -ErrorAction SilentlyContinue)) { return $false }
    # Fresh Windows ships a python.exe Store stub that matches Get-Command
    # but opens the Store instead of running. Only trust it if it reports.
    if ($Cmd -eq 'python') {
        python --version 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    }
    return $true
}

function Install-WingetTool([string]$Id, [string]$Cmd) {
    if ((-not $Force) -and (Test-ToolUsable $Cmd)) {
        Write-Host "    already have $Cmd ($Id) -- skip"
        return
    }
    if ($DryRun) {
        Write-Host "    would install $Id"
        return
    }
    # NOTE: winget is a native exe -- a failed install does NOT throw, so the
    # exit code must be checked explicitly.
    winget install --id $Id --silent --accept-source-agreements --accept-package-agreements
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL $Id : winget exit code $LASTEXITCODE"
        return
    }
    Sync-SessionPath
    if (Test-ToolUsable $Cmd) {
        Write-Host "    installed $Id"
    }
    else {
        Write-Host "    FAIL $Id : installed but $Cmd not on PATH (restart the shell and retry)"
    }
}

function Update-WingetTool {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string]$Id, [string]$Cmd)
    if (-not (Test-ToolUsable $Cmd)) {
        Install-WingetTool -Id $Id -Cmd $Cmd
        return
    }
    if ($DryRun) {
        Write-Host "    would winget upgrade $Id"
        return
    }
    if (-not $PSCmdlet.ShouldProcess($Id, 'winget upgrade')) {
        return
    }
    $out = winget upgrade --id $Id --silent --accept-source-agreements --accept-package-agreements 2>&1 | Out-String
    $code = $LASTEXITCODE
    if ($code -eq 0) {
        Write-Host "    upgraded $Id"
    }
    elseif ($out -match '(?i)no applicable upgrad') {
        Write-Host "    already current $Id"
    }
    else {
        Write-Host "    FAIL upgrade $Id : winget exit code $code"
    }
}

function Install-Fzf {
    # winget fzf first (fast path); Device Guard fallback is a local go build.
    if ((-not $Force) -and (Test-ToolUsable 'fzf')) {
        Write-Host '    already have fzf -- skip'
        return
    }
    if ($DryRun) {
        Write-Host '    would install junegunn.fzf (winget, go-build fallback)'
        return
    }
    winget install --id junegunn.fzf --silent --accept-source-agreements --accept-package-agreements
    Sync-SessionPath
    if (Test-ToolUsable 'fzf') {
        Write-Host '    installed junegunn.fzf'
        return
    }
    Write-Host '    winget fzf unusable here (Device Guard blocks some builds), trying go install'
    if (-not (Test-ToolUsable 'go')) {
        Write-Host '    FAIL fzf: no Go toolchain for the fallback (winget: GoLang.Go)'
        return
    }
    go install github.com/junegunn/fzf@latest
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL fzf go fallback : go exit code $LASTEXITCODE"
        return
    }
    Sync-SessionPath
    if (Test-ToolUsable 'fzf') {
        Write-Host '    installed fzf via go (~/go/bin)'
    }
    else {
        Write-Host '    FAIL fzf: go build ok but fzf not on PATH (restart the shell and retry)'
    }
}

function Get-UvToolBin {
    $out = & uv tool dir --bin 2>$null
    if ($LASTEXITCODE -eq 0 -and $out) {
        return ([string]$out).Trim()
    }
    return (Join-Path $env:USERPROFILE '.local\bin')
}

function Add-UserPath([string]$Dir) {
    if (-not $Dir) { return }
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($null -eq $userPath) { $userPath = '' }
    $needle = $Dir.TrimEnd('\')
    foreach ($part in ($userPath -split ';')) {
        if ($part.TrimEnd('\') -eq $needle) { return }
    }
    $newPath = if ($userPath) { "$Dir;$userPath" } else { $Dir }
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
}

function Ensure-UvToolPath {
    $uvBin = Get-UvToolBin
    if ($DryRun) {
        Write-Host "    would add $uvBin to user PATH"
        return
    }
    Add-UserPath $uvBin
    Sync-SessionPath
    if (Test-ToolUsable 'ruff') {
        Write-Host '    ruff on PATH'
        return
    }
    Write-Host "    FAIL ruff: not on PATH after adding $uvBin (restart the shell)"
}

function Install-UvToolset {
    if (-not (Test-ToolUsable 'uv')) {
        Write-Host '    skip: uv not on PATH'
        return
    }
    foreach ($pkg in @('ruff', 'mypy', 'ty', 'sqlfluff', 'yamllint')) {
        $verb = if ($Update) { 'upgrade' } else { 'install' }
        if ((-not $Force) -and (Test-ToolUsable $pkg)) {
            Write-Host "    already have $pkg -- skip"
            continue
        }
        if ($DryRun) {
            Write-Host "    would uv tool $verb $pkg"
            continue
        }
        uv tool $verb $pkg
        if ($LASTEXITCODE -ne 0) {
            Write-Host "    FAIL uv tool $verb $pkg : exit $LASTEXITCODE"
        }
        elseif ($Update) {
            Write-Host "    upgraded $pkg (uv tool)"
        }
        else {
            Write-Host "    installed $pkg (uv tool)"
        }
    }
    Ensure-UvToolPath
}

function Install-AgentsMd {
    $script = Join-Path $RepoRoot 'dotfiles\install-agents.py'
    $pyArgs = @($script)
    if ($DryRun) { $pyArgs += '--dry-run' }
    if ($Force) { $pyArgs += '--force' }
    if (Test-ToolUsable 'python') {
        & python @pyArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "    FAIL install-agents.py : python exit $LASTEXITCODE"
        }
        return
    }
    if (Get-Command py -ErrorAction SilentlyContinue) {
        & py -3 @pyArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "    FAIL install-agents.py : py -3 exit $LASTEXITCODE"
        }
        return
    }
    Write-Host '    FAIL: python not on PATH (install Python first)'
}


function Install-GoPkg([string]$Pkg, [string]$Cmd) {
    if ((-not $Force) -and (Test-ToolUsable $Cmd)) {
        Write-Host "    already have $Cmd -- skip"
        return
    }
    if ($DryRun) {
        Write-Host "    would go install $Pkg"
        return
    }
    if (-not (Test-ToolUsable 'go')) {
        Write-Host "    FAIL $Cmd : no Go toolchain"
        return
    }
    go install $Pkg
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL go install $Pkg : exit $LASTEXITCODE"
        return
    }
    Sync-SessionPath
    Add-UserPath (Join-Path $env:USERPROFILE 'go\bin')
    Sync-SessionPath
    if (Test-ToolUsable $Cmd) {
        Write-Host "    installed $Cmd (go)"
    }
    else {
        Write-Host "    FAIL $Cmd : go install ok but not on PATH"
    }
}

function Install-CargoPkg([string]$Pkg, [string]$Cmd) {
    if ((-not $Force) -and (Test-ToolUsable $Cmd)) {
        Write-Host "    already have $Cmd -- skip"
        return
    }
    if ($DryRun) {
        Write-Host "    would cargo install $Pkg"
        return
    }
    if (-not (Test-ToolUsable 'cargo')) {
        Write-Host "    FAIL $Cmd : no cargo (install rustup first)"
        return
    }
    cargo install $Pkg --locked
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL cargo install $Pkg : exit $LASTEXITCODE"
        return
    }
    Sync-SessionPath
    Add-UserPath (Join-Path $env:USERPROFILE '.cargo\bin')
    Sync-SessionPath
    if (Test-ToolUsable $Cmd) {
        Write-Host "    installed $Cmd (cargo)"
    }
    else {
        Write-Host "    FAIL $Cmd : cargo install ok but not on PATH"
    }
}


function Install-NpmGlobal([string]$Pkg, [string]$Cmd) {
    if ((-not $Force) -and (Test-ToolUsable $Cmd)) {
        Write-Host "    already have $Cmd -- skip"
        return
    }
    if ($DryRun) {
        Write-Host "    would npm install -g $Pkg"
        return
    }
    if (-not (Test-ToolUsable 'npm')) {
        Write-Host "    FAIL $Cmd : no npm"
        return
    }
    npm install -g $Pkg
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL npm install -g $Pkg : exit $LASTEXITCODE"
        return
    }
    Sync-SessionPath
    if (Test-ToolUsable $Cmd) {
        Write-Host "    installed $Cmd (npm)"
    }
    else {
        Write-Host "    FAIL $Cmd : npm install ok but not on PATH"
    }
}

function Install-Gradle {
    $ver = '9.4.0'
    if ($Update) {
        Write-Host '    pinned 9.4.0 -- skip (re-run without -Update to reinstall)'
        return
    }
    $dest = Join-Path $env:USERPROFILE ".local\opt\gradle-$ver"
    $bin = Join-Path $dest 'bin'
    $exe = Join-Path $bin 'gradle.bat'
    if ((-not $Force) -and ((Test-ToolUsable 'gradle') -or (Test-Path $exe))) {
        Write-Host '    already have gradle -- skip'
        if (Test-Path $exe) { Add-UserPath $bin }
        return
    }
    if ($DryRun) {
        Write-Host "    would install Gradle $ver"
        return
    }
    $opt = Join-Path $env:USERPROFILE '.local\opt'
    New-Item -ItemType Directory -Force -Path $opt | Out-Null
    $zip = Join-Path $env:TEMP "gradle-$ver-bin.zip"
    Invoke-WebRequest -Uri "https://services.gradle.org/distributions/gradle-$ver-bin.zip" -OutFile $zip
    tar -xf $zip -C $opt
    Remove-Item $zip -ErrorAction SilentlyContinue
    Add-UserPath $bin
    Sync-SessionPath
    if (Test-ToolUsable 'gradle') {
        Write-Host "    installed Gradle $ver"
    }
    else {
        Write-Host "    FAIL gradle: unpacked but not on PATH (restart the shell)"
    }
}

function Install-Ktlint {
    # ktlint is not in winget. The release artifact is a self-executing jar;
    # a local ktlint.bat wrapper gives Windows a PATH shim for it.
    $ver = '1.8.0'
    if ($Update) {
        Write-Host '    pinned 1.8.0 -- skip (re-run without -Update to reinstall)'
        return
    }
    $dest = Join-Path $env:USERPROFILE '.local\opt\ktlint'
    $jar = Join-Path $dest 'ktlint'
    $bat = Join-Path $dest 'ktlint.bat'
    if ((-not $Force) -and ((Test-ToolUsable 'ktlint') -or (Test-Path $bat))) {
        Write-Host '    already have ktlint -- skip'
        if (Test-Path $bat) { Add-UserPath $dest }
        return
    }
    if ($DryRun) {
        Write-Host "    would install ktlint $ver"
        return
    }
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Invoke-WebRequest -Uri "https://github.com/ktlint/ktlint/releases/download/$ver/ktlint" -OutFile $jar
    Set-Content -Path $bat -Value @('@echo off', 'java -jar "%~dp0ktlint" %*')
    Add-UserPath $dest
    Sync-SessionPath
    if (Test-ToolUsable 'ktlint') {
        Write-Host "    installed ktlint $ver"
    }
    else {
        Write-Host '    FAIL ktlint: downloaded but not on PATH (restart the shell)'
    }
}

function Install-PSScriptAnalyzer {
    if (-not (Test-ToolUsable 'pwsh')) {
        Write-Host '    skip: pwsh not on PATH'
        return
    }
    pwsh -NoProfile -Command "if (Get-Module -ListAvailable PSScriptAnalyzer) { exit 0 } else { exit 1 }"
    $havePssa = ($LASTEXITCODE -eq 0)
    if ((-not $Force) -and $havePssa) {
        Write-Host '    already have PSScriptAnalyzer -- skip'
        return
    }
    if ($DryRun) {
        Write-Host '    would install PSScriptAnalyzer (PowerShell Gallery, CurrentUser)'
        return
    }
    pwsh -NoProfile -Command "Install-Module -Name PSScriptAnalyzer -Scope CurrentUser -Force -AllowClobber"
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL PSScriptAnalyzer : pwsh exit $LASTEXITCODE"
    }
    else {
        Write-Host '    installed PSScriptAnalyzer'
    }
}

function Install-DockerComposePlugin {
    # winget installs docker-compose.exe as a standalone shim. The docker CLI
    # finds `docker compose` only through a cli-plugin on its search path.
    $src = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter 'docker-compose.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notlike '*\Links\*' } |
        Sort-Object LastWriteTime, FullName -Descending | Select-Object -First 1
    if (-not $src) {
        Write-Host '    skip: docker-compose.exe not found (winget Docker.DockerCompose)'
        return
    }
    $dir = Join-Path $env:USERPROFILE '.docker\cli-plugins'
    $dst = Join-Path $dir 'docker-compose.exe'
    if ($DryRun) {
        Write-Host "    would link $dst -> $($src.FullName)"
        return
    }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    if (Test-Path $dst) { Remove-Item $dst -Force }
    try { New-Item -ItemType HardLink -Path $dst -Target $src.FullName -ErrorAction Stop | Out-Null }
    catch { Copy-Item $src.FullName $dst -Force }
    Write-Host '    docker compose plugin ready'
}

function Install-ReviewToolset {
    Install-GoPkg 'github.com/zricethezav/gitleaks/v8@latest' 'gitleaks'
    Install-GoPkg 'github.com/google/osv-scanner/v2/cmd/osv-scanner@latest' 'osv-scanner'
    Install-NpmGlobal '@ast-grep/cli' 'sg'
    if ($Force -or -not (Test-ToolUsable 'delta')) {
        Install-CargoPkg 'git-delta' 'delta'
    }
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Error 'winget not found -- install App Installer from the Microsoft Store first.'
    exit 1
}

Write-Host '==> dev tools (winget)'
foreach ($t in $Tools) {
    if ($Update) {
        Update-WingetTool -Id $t.Id -Cmd $t.Cmd
    }
    else {
        Install-WingetTool -Id $t.Id -Cmd $t.Cmd
    }
}

Write-Host '==> docker compose plugin (cli-plugins)'
Install-DockerComposePlugin

Write-Host '==> fzf (winget, go-build fallback)'
Install-Fzf

Write-Host '==> Gradle (official zip)'
Install-Gradle

Write-Host '==> python tools (ruff, mypy, ty, sqlfluff, yamllint) via uv'
Install-UvToolset

Write-Host '==> review tools (gitleaks, osv-scanner, delta, ast-grep)'
Install-ReviewToolset

Write-Host '==> prettier (npm global)'
Install-NpmGlobal 'prettier' 'prettier'

Write-Host '==> ktlint (release jar under .local\opt)'
Install-Ktlint

Write-Host '==> PSScriptAnalyzer (PowerShell Gallery)'
Install-PSScriptAnalyzer


Write-Host '==> user-wide AGENTS.md (OpenCode pointer)'
Install-AgentsMd

Write-Host '==> repo git hooks (.githooks)'
if ($DryRun) {
    Write-Host '    would git config core.hooksPath .githooks'
}
elseif (Get-Command git -ErrorAction SilentlyContinue) {
    git -C $RepoRoot config core.hooksPath .githooks
    Write-Host '    git hooks: core.hooksPath=.githooks'
}
else {
    Write-Host '    skip: git not on PATH'
}

Write-Host 'Done. Restart the shell so the new PATH entries take effect.'
Write-Host 'Then run windows/scripts/install-profile.ps1 for the PowerShell profile.'
