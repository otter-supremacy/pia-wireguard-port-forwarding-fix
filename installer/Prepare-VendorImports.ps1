param(
    [Parameter(Mandatory=$true)][string]$SourcePath,
    [Parameter(Mandatory=$true)][string]$MsvcToolsPath,
    [string]$PiaPath = "$env:ProgramFiles\Private Internet Access"
)
$ErrorActionPreference='Stop'
$manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json
foreach($name in 'pia-commonlib','kapps_core','kapps_net','kapps_regions') {
    $original=Join-Path $PiaPath "$name.dll"
    $expected=@($manifest.Dependencies | Where-Object Name -eq "$name.dll")
    if($expected.Count -ne 1 -or (Get-FileHash -LiteralPath $original).Hash -ne $expected[0].SHA256) {throw "Unsupported vendor DLL: $name"}
    if((Get-AuthenticodeSignature -LiteralPath $original).Status -ne 'Valid'){throw "Vendor signature failed: $name"}
    $dest=Join-Path $SourcePath "out\pia_release_x86_64\$name"
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    $symbols=@(& (Join-Path $MsvcToolsPath 'dumpbin.exe') /nologo /exports $original | ForEach-Object {if($_ -match '^\s+\d+\s+[0-9A-F]+\s+[0-9A-F]+\s+(\S+)'){$Matches[1]}})
    if($LASTEXITCODE -or !$symbols.Count){throw 'Export extraction failed'}
    @((('LIBRARY "'+$name+'.dll"')),'EXPORTS')+$symbols | Set-Content -LiteralPath "$dest\$name.def" -Encoding ascii
    & (Join-Path $MsvcToolsPath 'lib.exe') /nologo /machine:x64 "/def:$dest\$name.def" "/out:$dest\$name.lib"
    if($LASTEXITCODE){throw 'Import library generation failed'}
    Copy-Item -LiteralPath $original -Destination "$dest\$name.dll" -Force
}
