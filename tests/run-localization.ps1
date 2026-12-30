param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $luau=Join-Path $LuauDirectory 'luau.exe'
    & node scripts/check-localization.mjs
    if ($LASTEXITCODE -ne 0) { throw 'Localization coverage failed' }
    & $luau tests/Localization.spec.luau
    if ($LASTEXITCODE -ne 0) { throw 'Localization catalog failed' }
    New-Item -ItemType Directory -Force build | Out-Null
    $case=Get-Content -Raw -Encoding UTF8 tests/rounds/LocalizationMock.luau
    $source=Get-Content -Raw -Encoding UTF8 src/client/Localization.luau
    $source=$source.Replace('script.Parent.LocalizationText','"../src/client/LocalizationText"').Replace('"./Locales/','"../src/client/Locales/')
    $target=Join-Path (Get-Location) 'build/localization.generated.luau'
    [IO.File]::WriteAllText($target,$case.Replace('-- LOAD Localization',$source),[Text.UTF8Encoding]::new($false))
    & $luau $target
    if ($LASTEXITCODE -ne 0) { throw 'Localization client failed' }
} finally { Pop-Location }
