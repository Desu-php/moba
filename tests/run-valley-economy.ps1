param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$luau = (Resolve-Path (Join-Path $LuauDirectory 'luau.exe')).Path
$root = Split-Path $PSScriptRoot -Parent
& $luau (Join-Path $root 'tests/ValleyEconomy.spec.luau')
if ($LASTEXITCODE -ne 0) { throw 'Valley economy rules failed.' }
# Reuse the player, rig, profile and inventory doubles from the reconnect tests.
$common = [IO.File]::ReadAllText((Join-Path $root 'tests/reconnect-mock.luau'))
$test = [IO.File]::ReadAllText((Join-Path $root 'tests/rounds/ValleyEconomyMock.luau'))
$test = $test.Replace('-- PLAYER_ENGINE', $common.Substring(0,$common.IndexOf('-- EQUIPMENT_END')))
foreach ($name in 'EconomyService','HeroProgressionService','ItemShopService','ReconnectState','RewardService') {
    $source = [IO.File]::ReadAllText((Join-Path $root "src/server/Services/$name.luau"))
    $test = $test.Replace("-- MODULE $name", $source)
}
New-Item -ItemType Directory -Force (Join-Path $root 'build') | Out-Null
$generated = Join-Path $root 'build/valley-economy.generated.luau'
[IO.File]::WriteAllText($generated,$test,[Text.UTF8Encoding]::new($false))
& $luau $generated
if ($LASTEXITCODE -ne 0) { throw 'Valley economy services failed.' }
