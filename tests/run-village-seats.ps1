param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    $harness = Get-Content -Raw -Encoding UTF8 tests/VillageSeatsMock.luau
    foreach ($module in 'VillageLobby','VillageParty','CrossServerQueue','VillageService') {
        $path = if ($module -eq 'VillageLobby') { 'src/shared/Config' } else { 'src/server/Services' }
        $source = Get-Content -Raw -Encoding UTF8 "$path/$module.luau"
        $harness = $harness.Replace("-- MODULE $module",$source)
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path $root 'build/village-seats.generated.luau'
    [IO.File]::WriteAllText($generated,$harness)
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Village seat integration failed.' }
} finally { Pop-Location }
