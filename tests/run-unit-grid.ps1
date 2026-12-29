param(
    [Parameter(Mandatory=$true)][string]$LuauDirectory,
    [ValidatePattern('^[a-fA-F0-9]{7,40}$')][string]$Compare,
    [switch]$Codegen
)
$ErrorActionPreference = 'Stop'
$luau = (Resolve-Path (Join-Path $LuauDirectory 'luau.exe')).Path
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    New-Item -ItemType Directory -Force build | Out-Null
    $module = 'src/server/Services/UnitGrid.luau'
    $old = 'return nil'
    if ($Compare) {
        $old = (git show "${Compare}:$module") -join "`n"
        if ($LASTEXITCODE -ne 0) { throw "Grid baseline unavailable at $Compare" }
    }
    $test = [IO.File]::ReadAllText((Join-Path $root 'tests/unit-grid-mock.luau'))
    $current = [IO.File]::ReadAllText((Join-Path $root $module))
    $file = Join-Path $root 'build/unit-grid.generated.luau'
    [IO.File]::WriteAllText($file, $test.Replace('-- GRID_BASELINE', $old).Replace('-- GRID_CURRENT', $current))
    if ($Codegen) { & $luau --codegen $file } else { & $luau $file }
    if ($LASTEXITCODE -ne 0) { throw 'UnitGrid checks failed' }
} finally { Pop-Location }
