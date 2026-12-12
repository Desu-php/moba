@echo off
setlocal EnableExtensions
set "profile=Hero"
if /i "%~1"=="neji" set "profile=Neji"
if /i "%~1"=="guy" set "profile=Guy"
if /i "%~1"=="kakashi" set "profile=Kakashi"
if /i "%~1"=="madara" set "profile=Madara"
if /i "%~1"=="obito" set "profile=Obito"
if /i "%~1"=="nagato" set "profile=Nagato"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0scripts\prepare-playtest.ps1" -ProfileName "%profile%"
if errorlevel 1 goto fail
set "place=%~dp0build\Naruto-Legend-%profile%.rbxlx"
if not exist "%place%" goto missing
for /f "delims=" %%V in ('dir /b /ad /o-d "%LOCALAPPDATA%\Roblox\Versions\version-*" 2^>nul') do (
    if exist "%LOCALAPPDATA%\Roblox\Versions\%%V\RobloxStudioBeta.exe" (
        set "studio=%LOCALAPPDATA%\Roblox\Versions\%%V"
        goto found
    )
)
echo Roblox Studio installation was not found.
goto fail
:found
for %%H in (Nagato Naruto Sasuke Kakashi Uchiha Guy Neji) do (
    call :install %%H
    if errorlevel 1 goto copyfailed
)
start "" "%studio%\RobloxStudioBeta.exe" --task EditFile --localPlaceFile "%place%"
exit /b %errorlevel%
:install
set "voices=%~dp0assets\%1\voice-ja"
set "dest=%studio%\content\sounds\%1Japanese"
if not exist "%voices%\*.wav" exit /b 1
if not exist "%dest%\" mkdir "%dest%"
if not exist "%dest%\" exit /b 1
for %%F in ("%voices%\*.wav") do (
    copy /b /y "%%~fF" "%dest%\%%~nxF" >nul
    if errorlevel 1 exit /b 1
)
exit /b 0
:missing
echo The test place file is missing.
goto fail
:copyfailed
echo Could not install the recordings in "%dest%".
:fail
pause
exit /b 1
