param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    foreach ($suite in 'AccountProgress','AccountProfile','AccountPreferences') {
        & $luau "tests/$suite.spec.luau"
        if ($LASTEXITCODE -ne 0) { throw "Failed $suite" }
    }
    $case = Get-Content -Raw -Encoding UTF8 tests/rounds/AccountMock.luau
    foreach ($name in 'AccountStore','AccountService') {
        $source = Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"
        $case = $case.Replace("-- MODULE $name",$source)
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $file = Join-Path $root 'build/account.generated.luau'
    [IO.File]::WriteAllText($file, $case, [Text.UTF8Encoding]::new($false))
    & $luau $file
    if ($LASTEXITCODE -ne 0) { throw 'Failed account storage tests' }
    & ./tests/run-round-contribution.ps1 -LuauDirectory $LuauDirectory
    & ./tests/run-round-client.ps1 -LuauDirectory $LuauDirectory
} finally { Pop-Location }
