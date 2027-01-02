param([Parameter(Mandatory=$true)][string]$LuauDirectory)
$ErrorActionPreference='Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $mock=Get-Content -Raw -Encoding utf8 tests/rounds/AccountMock.luau
    $mock=$mock.Replace("`r`n","`n")
    $mock=$mock.Substring(0,$mock.IndexOf("do`n`tlocal db=storage()"))
    foreach ($name in 'AccountStore','AccountService') {
        $src=git show "33fb3fb:src/server/Services/$name.luau"
        if ($LASTEXITCODE) { throw "Missing baseline $name" }
        $mock=$mock.Replace("-- MODULE $name",($src -join [char]10))
    }
    $file=Join-Path (Get-Location) 'build/recovery-baseline.luau'
    New-Item -ItemType Directory -Force build | Out-Null
    [IO.File]::WriteAllText($file,$mock+(Get-Content -Raw -Encoding UTF8 tests/rounds/BackgroundRecovery.luau),[Text.UTF8Encoding]::new($false))
    $output=& "$LuauDirectory/luau.exe" $file 2>&1
    if ($LASTEXITCODE -ne 1 -or "$output" -notmatch 'no-login recovery failed: missing 560 XP') { throw "Unexpected baseline result $output" }
    Write-Output 'REPRODUCED 33fb3fb: no-login recovery failed: missing 560 XP at t=21601'
} finally { Pop-Location }
exit 0
