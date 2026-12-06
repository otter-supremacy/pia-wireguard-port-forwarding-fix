$ErrorActionPreference = 'Stop'
$module = Import-Module (Join-Path $PSScriptRoot 'PiaPatch.psm1') -Force -PassThru
& $module {
    function script:Assert-PiaSignature([string]$Path) {}
    function script:Assert-PiaServicePath([string]$Expected) {}
    function script:Assert-PiaAdmin {}
    function script:Stop-PiaService {
        $script:stops++
        if ($script:changeDuringStop) {
            [IO.File]::WriteAllText($script:testTarget, 'updated-by-another-installer')
            $script:changeDuringStop = $false
        }
    }
    function script:Start-PiaService {
        $script:starts++
        if ($script:failStarts -gt 0) {
            $script:failStarts--
            throw 'Simulated startup failure'
        }
    }
}
$root = Join-Path ([IO.Path]::GetTempPath()) ('pia-installer-tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
$passed = 0
function Assert([bool]$Condition, [string]$Message) { if (!$Condition) { throw $Message } }
function New-Fixture {
    $dir = Join-Path $root ([guid]::NewGuid().ToString('N'))
    $install = Join-Path $dir 'pia'
    $package = Join-Path $dir 'package'
    $state = Join-Path $dir 'backup'
    New-Item -ItemType Directory -Path $install,$package,$state | Out-Null
    [IO.File]::WriteAllText((Join-Path $install 'pia-service.exe'), 'original-fixture')
    [IO.File]::WriteAllText((Join-Path $install 'version.txt'), '3.8.0+08539')
    [IO.File]::WriteAllText((Join-Path $install 'dependency.dll'), 'dependency-fixture')
    [IO.File]::WriteAllText((Join-Path $package 'pia-service.exe'), 'patched-fixture')
    $manifest = @{
        PiaVersion='3.8.0+08539'
        OriginalSHA256=(Get-FileHash -LiteralPath (Join-Path $install 'pia-service.exe')).Hash
        PatchedSHA256=(Get-FileHash -LiteralPath (Join-Path $package 'pia-service.exe')).Hash
        Dependencies=@(@{Name='dependency.dll';SHA256=(Get-FileHash -LiteralPath (Join-Path $install 'dependency.dll')).Hash})
    }
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $package 'manifest.json')
    & $module { $script:starts=0; $script:stops=0; $script:failStarts=0; $script:changeDuringStop=$false }
    return @{InstallPath=$install;PackagePath=$package;StatePath=$state}
}
function Expect-Failure([scriptblock]$Action, [string]$Pattern) {
    $caught=$null
    try { & $Action | Out-Null } catch { $caught=$_ }
    Assert ($null -ne $caught) 'Expected an error.'
    Assert ($caught.Exception.Message -match $Pattern) ("Unexpected error: "+$caught.Exception.Message)
}
function Test-Case([string]$Name, [scriptblock]$Action) {
    & $Action
    $script:passed++
    Write-Output "PASS: $Name"
}
try {
    Test-Case 'Install backs up original and starts patched service' {
        $f=New-Fixture
        Invoke-PiaPatch @f | Out-Null
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'patched-fixture') 'Patch missing.'
        Assert ((Get-Content -LiteralPath (Join-Path $f.StatePath 'original-pia-service.exe')) -eq 'original-fixture') 'Backup missing.'
        Assert ((& $module {$script:starts}) -eq 1) 'Service not started.'
    }
    Test-Case 'Restore returns the original service' {
        $f=New-Fixture
        Invoke-PiaPatch @f | Out-Null
        Invoke-PiaPatch @f -Restore | Out-Null
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'original-fixture') 'Restore failed.'
    }
    Test-Case 'Version mismatch refuses before stopping service' {
        $f=New-Fixture
        '3.9.0' | Set-Content -LiteralPath (Join-Path $f.InstallPath 'version.txt')
        Expect-Failure {Invoke-PiaPatch @f} 'Requires PIA'
        Assert ((& $module {$script:stops}) -eq 0) 'Service was stopped.'
    }
    Test-Case 'Tampered payload refuses before stopping service' {
        $f=New-Fixture
        'tampered' | Set-Content -LiteralPath (Join-Path $f.PackagePath 'pia-service.exe')
        Expect-Failure {Invoke-PiaPatch @f} 'Packaged service hash mismatch'
        Assert ((& $module {$script:stops}) -eq 0) 'Service was stopped.'
    }
    Test-Case 'Dependency mismatch refuses before stopping service' {
        $f=New-Fixture
        'different' | Set-Content -LiteralPath (Join-Path $f.InstallPath 'dependency.dll')
        Expect-Failure {Invoke-PiaPatch @f} 'Unsupported installed dependency'
        Assert ((& $module {$script:stops}) -eq 0) 'Service was stopped.'
    }
    Test-Case 'Startup failure restores original and reports failure' {
        $f=New-Fixture
        & $module {$script:failStarts=1}
        Expect-Failure {Invoke-PiaPatch @f -WarningAction SilentlyContinue} 'Simulated startup failure'
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'original-fixture') 'Rollback failed.'
        Assert ((& $module {$script:starts}) -eq 2) 'Original service not restarted.'
    }
    Test-Case 'Recovery failure is reported explicitly' {
        $f=New-Fixture
        & $module {$script:failStarts=2}
        Expect-Failure {Invoke-PiaPatch @f} 'automatic recovery failed'
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'original-fixture') 'Original not restored.'
    }
    Test-Case 'Concurrent update is not overwritten' {
        $f=New-Fixture
        & $module {param($target) $script:testTarget=$target; $script:changeDuringStop=$true} (Join-Path $f.InstallPath 'pia-service.exe')
        Expect-Failure {Invoke-PiaPatch @f} 'PIA changed during installation'
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'updated-by-another-installer') 'Concurrent update overwritten.'
    }
    Test-Case 'Already patched without original backup refuses' {
        $f=New-Fixture
        Copy-Item -LiteralPath (Join-Path $f.PackagePath 'pia-service.exe') -Destination (Join-Path $f.InstallPath 'pia-service.exe') -Force
        Expect-Failure {Invoke-PiaPatch @f} 'no original backup'
    }
    Test-Case 'Invalid existing backup refuses before stopping service' {
        $f=New-Fixture
        'invalid-backup' | Set-Content -LiteralPath (Join-Path $f.StatePath 'original-pia-service.exe')
        Expect-Failure {Invoke-PiaPatch @f} 'Existing original backup is invalid'
        Assert ((& $module {$script:stops}) -eq 0) 'Service was stopped.'
    }
    Test-Case 'Validate-only leaves service and backup unchanged' {
        $f=New-Fixture
        Invoke-PiaPatch @f -ValidateOnly | Out-Null
        Assert ((& $module {$script:stops}) -eq 0) 'Service was stopped.'
        Assert (!(Test-Path -LiteralPath (Join-Path $f.StatePath 'original-pia-service.exe'))) 'Backup was written.'
    }
    Test-Case 'Restore refuses to overwrite a newer installed service' {
        $f=New-Fixture
        Invoke-PiaPatch @f | Out-Null
        'new-service' | Set-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')
        Expect-Failure {Invoke-PiaPatch @f -Restore} 'does not match'
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'new-service') 'New service overwritten.'
    }
    Test-Case 'Upgrade from known prior patch preserves original backup' {
        $f=New-Fixture
        $target=Join-Path $f.InstallPath 'pia-service.exe'
        Copy-Item -LiteralPath $target -Destination (Join-Path $f.StatePath 'original-pia-service.exe')
        [IO.File]::WriteAllText($target, 'previous-patch-fixture')
        $file=Join-Path $f.PackagePath 'manifest.json'
        $m=Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
        $m | Add-Member -NotePropertyName PreviousPatchedSHA256 -NotePropertyValue @((Get-FileHash -LiteralPath $target).Hash)
        $m | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $file
        Invoke-PiaPatch @f | Out-Null
        Assert ((Get-Content -LiteralPath $target) -eq 'patched-fixture') 'Upgrade failed.'
        Invoke-PiaPatch @f -Restore | Out-Null
        Assert ((Get-Content -LiteralPath $target) -eq 'original-fixture') 'Original backup was lost.'
    }
    Test-Case 'Switching variants preserves the original vendor backup' {
        $f=New-Fixture
        Invoke-PiaPatch @f | Out-Null
        $payload=Join-Path $f.PackagePath 'pia-service.exe'
        $file=Join-Path $f.PackagePath 'manifest.json'
        $first=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json
        $firstHash=$first.PatchedSHA256
        [IO.File]::WriteAllText($payload, 'combined-patch-fixture')
        $secondHash=(Get-FileHash -LiteralPath $payload).Hash
        $first.PatchedSHA256=$secondHash
        $first|Add-Member -NotePropertyName PreviousPatchedSHA256 -NotePropertyValue @($firstHash)
        $first|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $file
        Invoke-PiaPatch @f | Out-Null
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'combined-patch-fixture') 'Combined variant not installed.'
        [IO.File]::WriteAllText($payload, 'patched-fixture')
        $first.PatchedSHA256=$firstHash
        $first.PreviousPatchedSHA256=@($secondHash)
        $first|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $file
        Invoke-PiaPatch @f | Out-Null
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'patched-fixture') 'Port-only variant not restored.'
        Invoke-PiaPatch @f -Restore | Out-Null
        Assert ((Get-Content -LiteralPath (Join-Path $f.InstallPath 'pia-service.exe')) -eq 'original-fixture') 'Vendor backup lost when switching variants.'
    }
    Test-Case 'Staging validation failure preserves installed file' {
        $f=New-Fixture
        $source=Join-Path $f.PackagePath 'pia-service.exe'
        $target=Join-Path $f.InstallPath 'pia-service.exe'
        Expect-Failure { & $module {param($src,$dst) Set-PiaServiceFile -Source $src -Target $dst -ExpectedHash 'invalid'} $source $target } 'Staged service hash verification failed'
        Assert ((Get-Content -LiteralPath $target) -eq 'original-fixture') 'Installed file changed before validation.'
        Assert (@(Get-ChildItem -LiteralPath $f.InstallPath -Filter '*.pending-*').Count -eq 0) 'Pending file leaked.'
    }
    Write-Output "Totals: $passed passed, 0 failed. File transactions are real; service, signature, and administrator checks are mocked."
} finally {
    Remove-Module $module
    $resolved=[IO.Path]::GetFullPath($root)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if (!$resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid test cleanup path.' }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
