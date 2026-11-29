@echo off
setlocal EnableExtensions DisableDelayedExpansion
if not defined CAN_X20_GAME_DIR (
  echo Set CAN_X20_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory-belobug-amd\cache"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\victory-belobug-amd\data"
set "game=%CAN_X20_GAME_DIR%\game_scarlett_master.exe"
if not exist "%game%" (
  echo Game executable not found: %game%
  pause
  exit /b 2
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\work\victory-belobug-amd\scripts\play.ps1" -Exe "%game%" -Build release -Safe > "%~dp0belobug-fast-launch.log" 2>&1
set "result=%errorlevel%"
echo Exit code: %result%>> "%~dp0belobug-fast-launch.log"
echo Belobug VIctory ended with code %result%. See belobug-fast-launch.log.
pause
