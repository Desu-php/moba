param([string]$RojoPath)
$ErrorActionPreference = 'Stop'
$releaseRoot = Split-Path $PSScriptRoot -Parent
if (-not $RojoPath) { $RojoPath = Join-Path $env:USERPROFILE '.aftman/tool-storage/rojo-rbx/rojo/7.7.1/rojo.exe' }
Push-Location $releaseRoot
try {
 # Rojo-only builds are for validation. The full Studio map also contains authored scene objects.
 New-Item -ItemType Directory -Force build | Out-Null
 & $RojoPath build development.project.json -o build/Naruto-Legend-Development.rbxlx
 if ($LASTEXITCODE -ne 0) { throw 'Development release build failed' }
 & $RojoPath build default.project.json -o build/Naruto-Legend-Game.rbxlx
 if ($LASTEXITCODE -ne 0) { throw 'Game release build failed' }
 Get-FileHash build/Naruto-Legend-Development.rbxlx, build/Naruto-Legend-Game.rbxlx -Algorithm SHA256 | Select-Object Path,Hash
} finally { Pop-Location }
