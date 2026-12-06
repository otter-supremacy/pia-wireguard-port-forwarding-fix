param(
    [Parameter(Mandatory=$true)][string]$ServicePath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json
if ((Get-FileHash -LiteralPath $ServicePath).Hash -ne $manifest.PatchedSHA256) { throw 'Service hash does not match the recorded build.' }
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$output = (Resolve-Path -LiteralPath $OutputDirectory).Path
$stage = Join-Path $output ('build-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    $files = @('PiaPatch.psm1', 'Install-PiaPatch.ps1', 'manifest.json')
    foreach ($file in $files) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $stage }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\LICENSE') -Destination $stage
    Copy-Item -LiteralPath $ServicePath -Destination (Join-Path $stage 'pia-service.exe')
    $zip = Join-Path $output 'installer-payload-v0.3.0.zip'
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -Force
    $hash = (Get-FileHash -LiteralPath $zip).Hash
    $source = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Installer.cs') -Raw).Replace('__PAYLOAD_SHA256__', $hash)
    $generated = Join-Path $stage 'Installer.cs'
    $source | Set-Content -LiteralPath $generated -Encoding utf8
    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $exe = Join-Path $output 'pia-wireguard-port-forwarding-fix-v0.3.0-windows-x64-setup.exe'
    & $compiler /nologo /target:exe /platform:x64 /optimize+ /debug- /r:System.IO.Compression.dll ("/resource:$zip,payload.zip") ("/out:$exe") $generated
    if ($LASTEXITCODE) { throw 'Installer compilation failed.' }
    Write-Output $exe
} finally {
    # Remove only the build directory created in this invocation.
    $resolvedStage = [IO.Path]::GetFullPath($stage)
    if (!$resolvedStage.StartsWith($output.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Build cleanup path is outside output directory.' }
    Remove-Item -LiteralPath $resolvedStage -Recurse -Force
}
