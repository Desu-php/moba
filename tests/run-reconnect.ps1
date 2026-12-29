param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    & $luau tests/Reconnect.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Recovery rules failed.' }
    $harness = Get-Content -Raw -Encoding UTF8 tests/reconnect-mock.luau
    foreach ($name in @('EconomyService','HeroProgressionService','ItemShopService','ReconnectState')) {
        $source = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $harness = $harness.Replace("-- MODULE $name", $source)
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path $root 'build/reconnect-mock.generated.luau'
    [IO.File]::WriteAllText($generated,$harness)
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Recovery adapter failed.' }
    $route = Get-Content -Raw -Encoding UTF8 tests/rounds/ReturnRouteMock.luau
    foreach ($name in @('RejoinDirectory','LobbyTransport')) {
        $source = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $route = $route.Replace("-- MODULE $name", $source)
    }
    $generated = Join-Path $root 'build/round-route.generated.luau'
    [IO.File]::WriteAllText($generated,$route)
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Return route failed.' }
} finally { Pop-Location }
