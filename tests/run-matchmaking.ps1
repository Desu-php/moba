param([Parameter(Mandatory=$true)][string]$LuauDirectory, [switch]$CompareWithBaseline)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    & $luau tests/Matchmaking.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Matchmaking reducer failed.' }
    & $luau tests/QuickMatchmaking.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Quick matchmaking reducer failed.' }
    $harness = Get-Content -Raw -Encoding UTF8 tests/MatchmakingMock.luau
    $queue = Get-Content -Raw -Encoding UTF8 src/server/Services/CrossServerQueue.luau
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path (Get-Location).Path 'build/matchmaking.generated.luau'
    [IO.File]::WriteAllText($generated,$harness.Replace('-- MODULE CrossServerQueue',$queue))
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Cross-server matchmaking failed.' }
    $admission = Get-Content -Raw -Encoding UTF8 tests/rounds/RewardAdmissionMock.luau
    $service = Get-Content -Raw -Encoding UTF8 src/server/Services/MatchService.luau
    $generated = Join-Path (Get-Location).Path 'build/reward-admission.generated.luau'
    [IO.File]::WriteAllText($generated,$admission.Replace('-- MODULE MatchService',$service))
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Reward admission failed.' }
    $draft = Get-Content -Raw -Encoding UTF8 tests/rounds/HeroSelectionMock.luau
    $heroes = Get-Content -Raw -Encoding UTF8 src/server/Services/HeroService.luau
    $generated = Join-Path (Get-Location).Path 'build/hero-selection.generated.luau'
    [IO.File]::WriteAllText($generated,$draft.Replace('-- MODULE HeroService',$heroes))
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Team hero selection failed.' }
    if ($CompareWithBaseline) {
        $baseline = git show e907e49b270379c8c76b6f449532a8101eea8bbb:src/shared/Game/Matchmaking.luau
        if ($LASTEXITCODE -ne 0) { throw 'Baseline e907e49 not available in this clone.' }
        $benchmark = Get-Content -Raw -Encoding UTF8 tests/MatchmakingBenchmark.luau
        $generated = Join-Path (Get-Location).Path 'build/matchmaking-benchmark.generated.luau'
        [IO.File]::WriteAllText($generated,$benchmark.Replace('-- MODULE Baseline',($baseline -join "`n")))
        & $luau $generated
        if ($LASTEXITCODE -ne 0) { throw 'Matchmaking baseline comparison failed.' }
    }
} finally { Pop-Location }
