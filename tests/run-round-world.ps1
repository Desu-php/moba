param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $case = Get-Content -Raw -Encoding UTF8 tests/rounds/WorldMock.luau
    foreach ($name in 'MapBuilder','ForestControl','JungleService','MinionSpawnerService','RoundWorld') {
        $module = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $case = $case.Replace("-- LOAD $name", "$([Environment]::NewLine)$module")
    }
    $file = Join-Path $root 'build/round-world.generated.luau'
    [IO.File]::WriteAllText($file, $case, [Text.UTF8Encoding]::new($false))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Round world lifecycle failed' }
} finally { Pop-Location }
