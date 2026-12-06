[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$SourcePath,
      [ValidateSet('port-only','port-ip')][string]$Variant = 'port-only')
$ErrorActionPreference = 'Stop'
$expected = '13fc29e12f0374b61f18e396e7e44a39948aa27c'
$source = (Resolve-Path -LiteralPath $SourcePath).Path
$file = if ($Variant -eq 'port-only') { 'pia-3.8.0-port-fixes.patch' } else { 'pia-3.8.0-port-and-ip-fixes.patch' }
$patch = Join-Path $PSScriptRoot ('..\patches\' + $file)
$head = & git -C $source rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'SourcePath must be a Git checkout of the PIA desktop source.' }
if ($head.Trim() -ne $expected) { throw "Unsupported source revision. Expected $expected." }
& git -C $source apply --check $patch
if ($LASTEXITCODE -ne 0) { throw 'Patch validation failed. Use an unmodified checkout of the supported revision.' }
& git -C $source apply $patch
if ($LASTEXITCODE -ne 0) { throw 'Patch application failed.' }
Write-Output "Applied the PIA 3.8.0 $Variant patch to source. Build and test before installing."
