param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $test = Get-Content -Raw -Encoding UTF8 tests/kamui-landing-mock.luau
    $landing = Get-Content -Raw -Encoding UTF8 src/shared/Combat/ObitoKamuiLanding.luau
    $sight = Get-Content -Raw -Encoding UTF8 src/shared/Combat/ObitoKamuiSight.luau
    $file = Join-Path $root 'build/kamui-landing.generated.luau'
    [IO.File]::WriteAllText($file, $test.Replace('-- LANDING_MODULE', $landing).Replace('-- SIGHT_MODULE', $sight))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Kamui landing and sight regression failed.' }
} finally { Pop-Location }
