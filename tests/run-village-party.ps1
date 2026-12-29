param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    $harness = Get-Content -Raw -Encoding UTF8 tests/rounds/VillagePartyMock.luau
    $source = Get-Content -Raw -Encoding UTF8 src/server/Services/VillageParty.luau
    $service = Get-Content -Raw -Encoding UTF8 src/server/Services/VillageService.luau
    $harness = $harness.Replace('-- MODULE VillageService',$service)
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path $root 'build/village-party.generated.luau'
    [IO.File]::WriteAllText($generated,$harness.Replace('-- MODULE VillageParty',$source))
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Village party rendezvous failed.' }
} finally { Pop-Location }
