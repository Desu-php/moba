param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$test = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'TouchGuide.mock.luau'))
foreach ($name in 'AbilityBodyPick','AbilityTargeting','CombatController','MeleeController') {
    $body = [IO.File]::ReadAllText((Join-Path $root "src/client/Controllers/$name.luau"))
    $test = $test.Replace("-- MODULE_$name", $body)
}
$build = Join-Path $root 'build'
New-Item -ItemType Directory -Force $build | Out-Null
$path = Join-Path $build 'touch-guide.generated.luau'
[IO.File]::WriteAllText($path, $test)
& (Join-Path $LuauDirectory 'luau.exe') $path
if ($LASTEXITCODE -ne 0) { throw 'Touch guide tests failed' }
