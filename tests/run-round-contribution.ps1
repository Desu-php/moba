param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    & $luau tests/RoundContribution.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Contribution rules failed' }
    $case = Get-Content -Raw -Encoding UTF8 tests/rounds/ContributionMock.luau
    foreach ($name in 'RoundContributionService','RoundResults') {
        $module = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $case = $case.Replace("-- MODULE $name", $module)
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $file = Join-Path $root 'build/round-contribution.generated.luau'
    [IO.File]::WriteAllText($file, $case, [Text.UTF8Encoding]::new($false))
    & $luau $file
    if ($LASTEXITCODE -ne 0) { throw 'Contribution adapter failed' }
} finally { Pop-Location }
