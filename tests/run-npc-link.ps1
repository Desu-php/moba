param([Parameter(Mandatory=$true)][string]$LuauDirectory, [string]$StreamRef, [switch]$Codegen)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $client=[IO.File]::ReadAllText((Join-Path $root 'src/client/Controllers/NpcMotion.luau'))
    $path='src/server/Services/NpcStream.luau'
    if ($StreamRef) {
        $server=(git show "${StreamRef}:$path") -join "`n"
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read NpcStream at requested revision' }
    } else {
        $server=[IO.File]::ReadAllText((Join-Path $root $path))
    }
    $test=[IO.File]::ReadAllText((Join-Path $root 'tests/npc-link-mock.luau'))
    $file=Join-Path $root 'build/npc-link.generated.luau'
    [IO.File]::WriteAllText($file,$test.Replace('-- CLIENT_MODULE',$client).Replace('-- SERVER_MODULE',$server))
    $flags=@()
    if ($Codegen) { $flags += '--codegen' }
    & (Join-Path $LuauDirectory 'luau.exe') @flags $file
    if ($LASTEXITCODE -ne 0) { throw 'NPC snapshot test failed' }
} finally { Pop-Location }
