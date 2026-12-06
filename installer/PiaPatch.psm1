Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-PiaHash([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Assert-PiaSignature([string]$Path) {
    if ((Get-AuthenticodeSignature -LiteralPath $Path).Status -ne 'Valid') {
        throw "Expected a valid vendor signature: $Path"
    }
}

function Assert-PiaAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run the installer as administrator.'
    }
}

function Assert-PiaServicePath([string]$Expected) {
    $image = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\PrivateInternetAccessService').ImagePath
    if ($image -match '^"([^"]+)"') { $path = $Matches[1] }
    elseif ($image -match '^(.*?\.exe)(?:\s|$)') { $path = $Matches[1] }
    else { throw 'Cannot identify the installed PIA service executable.' }
    if ([IO.Path]::GetFullPath($path) -ne [IO.Path]::GetFullPath($Expected)) {
        throw 'The registered PIA service uses a different installation path.'
    }
}

function Stop-PiaService {
    Stop-Service -Name PrivateInternetAccessService -Force -ErrorAction Stop
    (Get-Service -Name PrivateInternetAccessService).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
}

function Start-PiaService {
    Start-Service -Name PrivateInternetAccessService -ErrorAction Stop
    (Get-Service -Name PrivateInternetAccessService).WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
    Start-Sleep -Seconds 5
    if ((Get-Service -Name PrivateInternetAccessService).Status -ne 'Running') {
        throw 'The PIA service did not remain running.'
    }
}

function Assert-PiaPlainPath([string]$Path) {
    $current = [IO.Path]::GetFullPath($Path)
    while ($current) {
        if (Test-Path -LiteralPath $current) {
            if ((Get-Item -LiteralPath $current -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Refusing a path containing a junction or symbolic link: $current"
            }
        }
        $parent = Split-Path -Path $current -Parent
        if (!$parent -or $parent -eq $current) { break }
        $current = $parent
    }
}

function Test-PiaTarget {
    param([string]$InstallPath, $Manifest, [string]$BackupPath, [switch]$Restore)
    Assert-PiaPlainPath $InstallPath
    Assert-PiaPlainPath $BackupPath
    $target = Join-Path $InstallPath 'pia-service.exe'
    Assert-PiaServicePath $target
    $version = Get-Content -LiteralPath (Join-Path $InstallPath 'version.txt') -First 1
    if ($version -ne $Manifest.PiaVersion) { throw "Requires PIA $($Manifest.PiaVersion) Windows x64. Found $version." }
    $current = Get-PiaHash $target
    $accepted = @($Manifest.OriginalSHA256, $Manifest.PatchedSHA256)
    if ($Manifest.PSObject.Properties['PreviousPatchedSHA256']) {
        $accepted += @($Manifest.PreviousPatchedSHA256)
    }
    if ($current -notin $accepted) {
        throw 'The installed service does not match the supported original or patched build.'
    }
    if ($Restore) {
        if (!(Test-Path -LiteralPath $BackupPath) -or (Get-PiaHash $BackupPath) -ne $Manifest.OriginalSHA256) {
            throw 'A matching original service backup is required for restore.'
        }
        Assert-PiaSignature $BackupPath
    } else {
        foreach ($dependency in $Manifest.Dependencies) {
            if ((Get-PiaHash (Join-Path $InstallPath $dependency.Name)) -ne $dependency.SHA256) {
                throw "Unsupported installed dependency: $($dependency.Name)"
            }
        }
        if ($current -eq $Manifest.OriginalSHA256) { Assert-PiaSignature $target }
        elseif (!(Test-Path -LiteralPath $BackupPath)) {
            throw 'This service is already patched, but this installer has no original backup. Reinstall official PIA before using this installer.'
        }
    }
    return $current
}

function Set-PiaServiceFile([string]$Source, [string]$Target, [string]$ExpectedHash) {
    $pending = $Target + '.pending-' + [guid]::NewGuid().ToString('N')
    $replaced = $Target + '.replaced-' + [guid]::NewGuid().ToString('N')
    try {
        [IO.File]::Copy($Source, $pending, $false)
        if ((Get-PiaHash $pending) -ne $ExpectedHash) {
            throw 'Staged service hash verification failed.'
        }
        [IO.File]::Replace($pending, $Target, $replaced)
        Remove-Item -LiteralPath $replaced -Force
    } finally {
        if (Test-Path -LiteralPath $pending) { Remove-Item -LiteralPath $pending -Force }
    }
}
function Invoke-PiaPatch {
    [CmdletBinding()]
    param(
        [string]$InstallPath = "$env:ProgramFiles\Private Internet Access",
        [Parameter(Mandatory=$true)][string]$PackagePath,
        [Parameter(Mandatory=$true)][string]$StatePath,
        [switch]$Restore,
        [switch]$ValidateOnly
    )
    $manifest = Get-Content -LiteralPath (Join-Path $PackagePath 'manifest.json') -Raw | ConvertFrom-Json
    $backup = Join-Path $StatePath 'original-pia-service.exe'
    $target = Join-Path $InstallPath 'pia-service.exe'
    $payload = Join-Path $PackagePath 'pia-service.exe'
    Assert-PiaPlainPath $StatePath
    $current = Test-PiaTarget -InstallPath $InstallPath -Manifest $manifest -BackupPath $backup -Restore:$Restore
    if (!$Restore -and (Get-PiaHash $payload) -ne $manifest.PatchedSHA256) { throw 'Packaged service hash mismatch.' }
    if (Test-Path -LiteralPath $backup) {
        if ((Get-PiaHash $backup) -ne $manifest.OriginalSHA256) { throw 'Existing original backup is invalid; refusing to overwrite it.' }
        Assert-PiaSignature $backup
    }
    if ($ValidateOnly) { Write-Output 'Compatibility checks passed; no changes made.'; return }
    Assert-PiaAdmin
    New-Item -ItemType Directory -Path $StatePath -Force | Out-Null
    if (!$Restore -and !(Test-Path -LiteralPath $backup)) {
        Copy-Item -LiteralPath $target -Destination $backup
        if ((Get-PiaHash $backup) -ne $manifest.OriginalSHA256) { throw 'Original backup verification failed.' }
        Assert-PiaSignature $backup
    }
    $serviceTouched = $false
    $writeAttempted = $false
    try {
        $serviceTouched = $true
        Stop-PiaService
        if ((Get-PiaHash $target) -ne $current) { throw 'PIA changed during installation. No replacement was made.' }
        $replacement = if ($Restore) { $backup } else { $payload }
        $writeAttempted = $true
        $expected = if ($Restore) { $manifest.OriginalSHA256 } else { $manifest.PatchedSHA256 }
        Set-PiaServiceFile -Source $replacement -Target $target -ExpectedHash $expected
        if ((Get-PiaHash $target) -ne $expected) { throw 'Installed service hash verification failed.' }
        Start-PiaService
        Write-Output $(if ($Restore) { 'Original PIA service restored and running.' } else { 'Retry patch installed; PIA service is running. Check the forwarded port in PIA.' })
    } catch {
        $failure = $_
        if ($writeAttempted) {
            try {
                Stop-PiaService
                Set-PiaServiceFile -Source $backup -Target $target -ExpectedHash $manifest.OriginalSHA256
                if ((Get-PiaHash $target) -ne $manifest.OriginalSHA256) { throw 'Rollback hash verification failed.' }
                Start-PiaService
                Write-Warning 'Installation failed. The original service was restored and restarted.'
            } catch {
                throw "Installation failed and automatic recovery failed. Reinstall official PIA. Recovery error: $($_.Exception.Message). Initial error: $($failure.Exception.Message)"
            }
        } elseif ($serviceTouched) {
            try { Start-PiaService } catch { Write-Warning 'The service could not be restarted. Start PIA or reinstall the official application.' }
        }
        throw $failure
    }
}
Export-ModuleMember -Function Invoke-PiaPatch
