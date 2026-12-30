param([Parameter(Mandatory)][string]$LuauDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
New-Item -ItemType Directory -Force (Join-Path $root 'build') | Out-Null
function Invoke-MobileScenario([string]$Name, [hashtable]$Modules) {
    $harness = [IO.File]::ReadAllText((Join-Path $root "tests/mobile-$Name-mock.luau"))
    foreach ($key in $Modules.Keys) {
        $marker = "-- ${key}_UNDER_TEST"
        if (-not $harness.Contains($marker)) { throw "Missing injection point $marker" }
        $source = [IO.File]::ReadAllText((Join-Path $root "src/client/Controllers/$($Modules[$key]).luau"))
        $harness = $harness.Replace($marker, $source)
    }
    $generated = Join-Path $root "build/mobile-$Name.generated.luau"
    [IO.File]::WriteAllText($generated, $harness)
    & (Join-Path $LuauDirectory 'luau.exe') $generated
    if ($LASTEXITCODE -ne 0) { throw "Touch $Name regression failed." }
}
Invoke-MobileScenario 'selector' @{ SELECTOR = 'TouchSkills'; BRANCH = 'TouchBranch' }
Invoke-MobileScenario 'aim' @{ TARGETING = 'AbilityTargeting'; BODY_PICK = 'AbilityBodyPick' }
Invoke-MobileScenario 'books' @{ VIEW='MobaHUDView'; COOLDOWNS='BookCooldowns'; BOOKS='NagatoBookController'; MENU='NarutoMenuController'; LIGHTNING='SasukeLightningController'; FAMILY='AbilityFamilyController' }
Invoke-MobileScenario 'camera' @{ CAMERA='CameraController' }
