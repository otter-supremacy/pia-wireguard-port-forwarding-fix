param(
    [string]$InstallPath = "$env:ProgramFiles\Private Internet Access",
    [switch]$Restore,
    [switch]$ValidateOnly
)
$ErrorActionPreference = 'Stop'
$report = Join-Path $env:ProgramFiles 'PIA WireGuard Port Retry\last-result.txt'
try {
    Import-Module (Join-Path $PSScriptRoot 'PiaPatch.psm1') -Force
    Invoke-PiaPatch -InstallPath $InstallPath -PackagePath $PSScriptRoot -StatePath (Join-Path $env:ProgramFiles 'PIA WireGuard Port Retry\backup') -Restore:$Restore -ValidateOnly:$ValidateOnly
    if (!$ValidateOnly) { 'Completed successfully. Check the connection and forwarded port in PIA.' | Set-Content -LiteralPath $report }
    exit 0
} catch {
    if (!$ValidateOnly) {
        try { $_.Exception.Message | Set-Content -LiteralPath $report } catch {}
    }
    Write-Error $_ -ErrorAction Continue
    exit 1
}
