@echo off
setlocal EnableExtensions
set "place=%~dp0build\Hero-Shinobi-Shop.rbxlx"
if /i "%~1"=="kakashi" set "place=%~dp0build\Kakashi-Shinobi-Shop.rbxlx"
if /i "%~1"=="nagato" set "place=%~dp0build\Nagato-Shinobi-Shop.rbxlx"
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
for %%H in (Nagato Naruto Sasuke Kakashi) do (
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
