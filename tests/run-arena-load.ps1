param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $case = Get-Content -Raw -Encoding UTF8 tests/rounds/ArenaLoadMock.luau
    foreach ($name in 'ArenaLootService','ArenaService') {
        $module = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $case = $case.Replace("-- MODULE $name", $module)
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $file = Join-Path $root 'build/arena-load.generated.luau'
    [IO.File]::WriteAllText($file, $case, [Text.UTF8Encoding]::new($false))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Arena load failed.' }
} finally { Pop-Location }
