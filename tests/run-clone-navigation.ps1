param([string]$LuauDirectory)
$ErrorActionPreference='Stop'
if (-not $LuauDirectory) { throw 'Pass official Luau CLI directory.' }
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    & (Join-Path $LuauDirectory 'luau.exe') tests/CloneNavigation.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Navigation policy failed.' }
    & (Join-Path $LuauDirectory 'luau-analyze.exe') src/shared/Abilities/CloneNavigationPolicy.luau tests/CloneNavigation.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Navigation policy types failed.' }
    $module=[IO.File]::ReadAllText((Join-Path $root 'src/server/Services/CloneNavigation.luau'))
    $harness=[IO.File]::ReadAllText((Join-Path $root 'tests/navigation-mock.luau'))
    $generated=Join-Path $root 'build/navigation-mock.generated.luau'
    [IO.File]::WriteAllText($generated,$harness.Replace('-- MODULE_UNDER_TEST',$module))
    & (Join-Path $LuauDirectory 'luau.exe') $generated
    if ($LASTEXITCODE -ne 0) { throw 'Navigation adapter mock failed.' }
    $squad = Get-Content -Raw -Encoding UTF8 tests/clone-squad-mock.luau
    $squad = $squad.Replace('-- MELEE_UNDER_TEST',(Get-Content -Raw -Encoding UTF8 src/server/Services/MeleeStrike.luau))
    $squad = $squad.Replace('-- NPC_STRIKE_UNDER_TEST',(Get-Content -Raw -Encoding UTF8 src/server/Services/NpcStrike.luau))
    $squad = $squad.Replace('-- TARGETING_UNDER_TEST',(Get-Content -Raw -Encoding UTF8 src/server/Services/SummonTargeting.luau))
    $squad = $squad.Replace('-- SUMMONS_UNDER_TEST',(Get-Content -Raw -Encoding UTF8 src/server/Services/NarutoSummonService.luau))
    $generated = Join-Path $root 'build/clone-squad.generated.luau'
    [IO.File]::WriteAllText($generated,$harness.Substring(0,$harness.IndexOf('local owner=model')).Replace('-- MODULE_UNDER_TEST',$module)+$squad)
    & (Join-Path $LuauDirectory 'luau.exe') $generated
    if ($LASTEXITCODE -ne 0) { throw 'Shadow clone squad regression failed.' }
} finally { Pop-Location }
