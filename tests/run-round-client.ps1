param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $case = Get-Content -Raw -Encoding UTF8 tests/rounds/ClientMock.luau
    foreach ($name in 'RoundController','TouchMovement','HostLobbyController','HeroSelectionController','AccountView','AccountSettings','AccountPanel','MatchResults','TrainingGuide','QueueRunner') {
        $module = Get-Content -Raw -Encoding UTF8 "src/client/Controllers/$name.luau"
        $case = $case.Replace("-- LOAD $name", "$([Environment]::NewLine)$module")
    }
    $file = Join-Path $root 'build/round-client.generated.luau'
    [IO.File]::WriteAllText($file, $case, [Text.UTF8Encoding]::new($false))
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Client round lifecycle failed' }
} finally { Pop-Location }
