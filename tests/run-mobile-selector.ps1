param([Parameter(Mandatory)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = [IO.File]::ReadAllText((Join-Path $root 'src/client/Controllers/TouchSkills.luau'))
$harness = [IO.File]::ReadAllText((Join-Path $root 'tests/mobile-selector-mock.luau'))
$generated = Join-Path $root 'build/mobile-selector.generated.luau'
New-Item -ItemType Directory -Force (Split-Path $generated -Parent) | Out-Null
[IO.File]::WriteAllText($generated, $harness.Replace('-- SELECTOR_UNDER_TEST', $source))
& (Join-Path $LuauDirectory 'luau.exe') $generated
if ($LASTEXITCODE -ne 0) { throw 'Touch selector regression failed.' }
