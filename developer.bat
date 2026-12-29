@echo off
rem Open the local developer build through the launcher so Reports stays active.
setlocal
cd /d "%~dp0"
if not exist "bin\dev\game.hl" goto :missing
if not exist "CrownAndCardLauncher.exe" goto :missing
start "" "CrownAndCardLauncher.exe" --dev-windowed
exit /b 0

:missing
echo Run rebuild.bat first to build the developer game and launcher.
pause
exit /b 1
