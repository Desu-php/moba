param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $source=Get-Content -Raw -Encoding UTF8 tests/training-casts-mock.luau
    foreach ($module in 'AbilityService','TrainingAbilities','HeroMana') {
        $source=$source.Replace("-- MODULE $module",(Get-Content -Raw -Encoding UTF8 "src/server/Services/$module.luau"))
    }
    $file=Join-Path (Get-Location) 'build/training-casts.generated.luau'
    [IO.File]::WriteAllText($file,$source)
    & (Join-Path $LuauDirectory 'luau.exe') $file
    if ($LASTEXITCODE -ne 0) { throw 'Training cast regression failed.' }
} finally { Pop-Location }
