param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$luau = (Resolve-Path (Join-Path $LuauDirectory 'luau.exe')).Path
$root = Split-Path $PSScriptRoot -Parent
$test = [IO.File]::ReadAllText((Join-Path $root 'tests/valley-combat-mock.luau'))
foreach ($name in 'JungleConfig','GameModeConfig','StructureService','TowerDefense','TowerRewardService','MinionAIService','MinionSpawnerService','JungleService','GuardService','DefenseSight','FighterStateService') {
    $folder = if ($name -in 'JungleConfig','GameModeConfig') { 'src/shared/Config' } else { 'src/server/Services' }
    $module = [IO.File]::ReadAllText((Join-Path $root "$folder/$name.luau"))
    $test = $test.Replace("-- LOAD $name", $module)
}
foreach ($path in 'Controllers/RoundController','GedoMonument.client') {
    $module = [IO.File]::ReadAllText((Join-Path $root "src/client/$path.luau"))
    $test = $test.Replace("-- LOAD $path", $module)
}
New-Item -ItemType Directory -Force (Join-Path $root 'build') | Out-Null
$file = Join-Path $root 'build/valley-combat.generated.luau'
[IO.File]::WriteAllText($file, $test, [Text.UTF8Encoding]::new($false))
& $luau $file
if ($LASTEXITCODE -ne 0) { throw 'Valley combat regression failed' }
