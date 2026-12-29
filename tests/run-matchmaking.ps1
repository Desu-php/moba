param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    & $luau tests/Matchmaking.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Matchmaking reducer failed.' }
    $harness = Get-Content -Raw -Encoding UTF8 tests/MatchmakingMock.luau
    $queue = Get-Content -Raw -Encoding UTF8 src/server/Services/CrossServerQueue.luau
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path (Get-Location).Path 'build/matchmaking.generated.luau'
    [IO.File]::WriteAllText($generated,$harness.Replace('-- MODULE CrossServerQueue',$queue))
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Cross-server matchmaking failed.' }
} finally { Pop-Location }
