param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $client=[IO.File]::ReadAllText((Join-Path $root 'src/client/Controllers/NpcMotion.luau'))
    $test=[IO.File]::ReadAllText((Join-Path $root 'tests/npc-link-mock.luau'))
    $file=Join-Path $root 'build/npc-link.generated.luau'
    [IO.File]::WriteAllText($file,$test.Replace('-- CLIENT_MODULE',$client))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'NPC snapshot test failed' }
} finally { Pop-Location }
