# Install AWS CLI v2 on Windows for Amazon Bedrock (Ergo).
#
# Installs AWS CLI v2 via winget when missing, then prints the SSO setup
# for the 'bedrock' profile (us-west-2) used by opencode's amazon-bedrock
# provider. Does not write credentials or touch opencode.json.
#
# Run from the repo root:
#   powershell -NoProfile -ExecutionPolicy Bypass -File windows/scripts/install-aws-cli.ps1
#   powershell ... -File windows/scripts/install-aws-cli.ps1 -DryRun
#
# Requires: winget. Needs admin only if the AWSCLI installer requests it.
# Destructive: no, install only. SSO login opens a browser window.

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$ProfileName = 'bedrock'
$Region = 'us-west-2'

function Test-ToolUsable([string]$Cmd) {
    return $null -ne (Get-Command $Cmd -ErrorAction SilentlyContinue)
}

function Sync-SessionPath {
    $env:Path = [System.Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
    [System.Environment]::GetEnvironmentVariable('Path', 'User')
}

if (Test-ToolUsable 'aws') {
    Write-Host '    already have aws -- skip install'
}
elseif ($DryRun) {
    Write-Host '    would winget install Amazon.AWSCLI'
}
else {
    if (-not $PSCmdlet.ShouldProcess('Amazon.AWSCLI', 'winget install')) {
        return
    }
    winget install --id Amazon.AWSCLI --silent --accept-source-agreements --accept-package-agreements
    if ($LASTEXITCODE -ne 0) {
        Write-Host "    FAIL Amazon.AWSCLI : winget exit code $LASTEXITCODE"
        exit 1
    }
    Sync-SessionPath
    if (Test-ToolUsable 'aws') {
        Write-Host '    installed Amazon.AWSCLI'
    }
    else {
        Write-Host '    installed but aws not on PATH (restart the shell and retry)'
        exit 1
    }
}

if (Test-ToolUsable 'aws') {
    aws --version
}

Write-Host ''
Write-Host "Next: configure SSO once, then log in before using Ergo in opencode:"
Write-Host "    aws configure sso --profile $ProfileName"
Write-Host "    aws sso login --profile $ProfileName"
Write-Host "Region for Ergo: $Region (us.amazon.ergo-1.0 / global.amazon.ergo-1.0)."
Write-Host "opencode reads profile 'bedrock' + region us-west-2 from the global config."

