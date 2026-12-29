param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $harness=Get-Content -Raw -Encoding UTF8 tests/kakashi-clone-mock.luau
    foreach ($name in 'KakashiField','KakashiAbilityService') {
        $harness=$harness.Replace("-- $name",(Get-Content -Raw -Encoding UTF8 "src/server/Services/$name.luau"))
    }
    $generated=Join-Path $root 'build/kakashi-clone.generated.luau'
    [IO.File]::WriteAllText($generated,$harness)
    & (Join-Path $LuauDirectory 'luau.exe') $generated
    if ($LASTEXITCODE -ne 0) { throw 'Kakashi clone concealment regression failed.' }
} finally { Pop-Location }
