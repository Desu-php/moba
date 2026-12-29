param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $harness=Get-Content -Raw -Encoding UTF8 tests/hero-damage-mock.luau
    foreach ($name in 'CombatLifeService','DamageService','SasukeFireService') {
        $harness=$harness.Replace("-- INSERT_$name",(Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"))
    }
    $generated=Join-Path $root 'build/hero-damage.generated.luau'
    [IO.File]::WriteAllText($generated,$harness)
    & (Join-Path $LuauDirectory 'luau.exe') $generated
    if ($LASTEXITCODE -ne 0) { throw 'Hero damage regression failed.' }
} finally { Pop-Location }
