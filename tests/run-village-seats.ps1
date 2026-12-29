param([Parameter(Mandatory=$true)][string]$LuauDirectory, [switch]$AllReturnOrders)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $luau = Join-Path $LuauDirectory 'luau.exe'
    $harness = Get-Content -Raw -Encoding UTF8 tests/VillageSeatsMock.luau
    $common = ($harness -split '-- SHARED_BEGIN|-- CROWD_FIXTURE')[1]
    $crowd = Get-Content -Raw -Encoding UTF8 tests/VillageCrowdMock.luau
    $harness = @($harness, ($crowd.Replace('-- SHARED_FIXTURE',$common)))
    foreach ($module in 'VillageLobby','VillageParty','CrossServerQueue','VillageService') {
        $path = if ($module -eq 'VillageLobby') { 'src/shared/Config' } else { 'src/server/Services' }
        $source = Get-Content -Raw -Encoding UTF8 "$path/$module.luau"
        $harness = $harness | ForEach-Object { $_.Replace("-- MODULE $module",$source) }
    }
    New-Item -ItemType Directory -Force build | Out-Null
    $generated = Join-Path $root 'build/village-seats.generated.luau'
    [IO.File]::WriteAllText($generated,$harness[0])
    & $luau $generated
    if ($LASTEXITCODE -ne 0) { throw 'Village seat integration failed.' }
    $teams = Get-Content -Raw -Encoding UTF8 src/server/Services/TeamService.luau
    $generated = Join-Path $root 'build/village-crowd.generated.luau'
    [IO.File]::WriteAllText($generated,$harness[1].Replace('-- MODULE TeamService',$teams))
    if ($AllReturnOrders) { & $luau $generated -a all-returns }
    else { & $luau $generated }
    if ($LASTEXITCODE -ne 0) { throw 'Village crowd integration failed.' }
} finally { Pop-Location }
