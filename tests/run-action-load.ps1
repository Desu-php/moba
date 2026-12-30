param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$test = [IO.File]::ReadAllText((Join-Path $root 'tests/performance/Actions.luau'))
# Use the same life/damage and player fixtures as tests/run-hero-damage.ps1.
$fixture = [IO.File]::ReadAllText((Join-Path $root 'tests/hero-damage-mock.luau'))
$test = $test.Replace('-- DAMAGE_FIXTURE', $fixture.Substring(0,$fixture.IndexOf('local function fireModule()')))
foreach ($name in 'CombatLifeService','DamageService','NejiAbilityService','AbilityService') {
    $source = [IO.File]::ReadAllText((Join-Path $root "src/server/Services/$name.luau"))
    $test = $test.Replace("-- INSERT_$name", $source)
}
New-Item -ItemType Directory -Force (Join-Path $root 'build') | Out-Null
$generated = Join-Path $root 'build/action-load.generated.luau'
[IO.File]::WriteAllText($generated,$test,[Text.UTF8Encoding]::new($false))
& (Join-Path $LuauDirectory 'luau.exe') $generated
if ($LASTEXITCODE -ne 0) { throw 'Action load failed.' }
