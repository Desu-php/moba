param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $test=Get-Content -Raw -Encoding UTF8 tests/rounds/AnalyticsMock.luau
    $source=Get-Content -Raw -Encoding UTF8 src/server/Services/GameAnalytics.luau
    $file=Join-Path (Get-Location) 'build/analytics.generated.luau'
    [IO.File]::WriteAllText($file,$test.Replace('-- LOAD GameAnalytics',$source),[Text.UTF8Encoding]::new($false))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Analytics integration failed' }
} finally { Pop-Location }
