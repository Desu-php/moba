param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$modules = @{
    'PROTOCOL' = 'src/shared/Combat/CombatProtocol.luau'
    'QUERY' = 'src/shared/Combat/MeleeQuery.luau'
    'HISTORY' = 'src/server/Services/MeleeHistory.luau'
    'STRIKE' = 'src/server/Services/MeleeStrike.luau'
    'NPC' = 'src/server/Services/NpcStrike.luau'
    'BODY' = 'src/server/Services/NpcBody.luau'
    'SERVICE' = 'src/server/Services/CombatService.luau'
}
$test = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'ServerStrike.mock.luau'))
foreach ($entry in $modules.GetEnumerator()) {
    $body = [IO.File]::ReadAllText((Join-Path $root $entry.Value))
    $test = $test.Replace('-- MODULE_' + $entry.Key, $body)
}
$build = Join-Path $root 'build'
New-Item -ItemType Directory -Force $build | Out-Null
$path = Join-Path $build 'server-strike.generated.luau'
[IO.File]::WriteAllText($path, $test)
& (Join-Path $LuauDirectory 'luau.exe') $path
if ($LASTEXITCODE -ne 0) { throw 'Server strike tests failed' }
