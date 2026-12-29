param([Parameter(Mandatory=$true)][string]$LuauDirectory,
      [ValidatePattern('^[a-fA-F0-9]{7,40}$')][string]$Compare='0cae69f')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    $path='src/client/Controllers/Fx/Lightning.luau'
    $before=(git show "${Compare}:$path") -join "`n"
    if ($LASTEXITCODE) { throw 'Cannot read baseline for effect replay' }
    $next=Get-Content -Raw -Encoding UTF8 $path
    $core=Get-Content -Raw -Encoding UTF8 src/client/Controllers/Fx/Core.luau
    $test=Get-Content -Raw -Encoding UTF8 tests/performance/Effects.luau
    $test=$test.Replace('-- CORE_SOURCE',$core).Replace('-- BASE_SOURCE',$before).Replace('-- NEXT_SOURCE',$next)
    New-Item -ItemType Directory -Force build | Out-Null
    $out=Join-Path $root 'build/effect-load.generated.luau'
    [IO.File]::WriteAllText($out,$test.Replace('(b-a).Magnitude','vector.magnitude(b-a)').Replace('(b - a).Magnitude','vector.magnitude(b-a)'))
    & (Join-Path $LuauDirectory 'luau.exe') $out
    if ($LASTEXITCODE) { throw 'FX replay failed' }
} finally { Pop-Location }
