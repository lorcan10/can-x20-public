@echo off
setlocal EnableExtensions DisableDelayedExpansion
if not defined CAN_X20_GAME_DIR (
  echo Set CAN_X20_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory-belobug-amd\cache-baseline"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\victory-belobug-amd\data"
set "VICTORY_PIPELINE_WORKERS=2"
set "VICTORY_PORT_CONSTANTS=1"
set "VICTORY_PORT_DESCRIPTORS=1"
set "VICTORY_PORT_CBV=1"
set "VICTORY_OUTPUT=1920x1080"
set "VICTORY_LOG=warn,victory_gpu::host=info"
set "VICTORY_RELAY=0"
set "VICTORY_LATE_WAIT=0"
set "game=%CAN_X20_GAME_DIR%\game_scarlett_master.exe"
if not exist "%game%" (
  echo Game executable not found: %game%
  pause
  exit /b 2
)
echo Starting GTA with Belobug VIctory using settings for a six-core CPU.
echo Output is saved to %~dp0belobug-renderer-test.log.
"%~dp0..\work\victory-belobug-amd\target\release\victory.exe" run "%game%" --execute --console series-s > "%~dp0belobug-renderer-test.log" 2>&1
set "result=%errorlevel%"
echo Exit code: %result%>> "%~dp0belobug-renderer-test.log"
echo Belobug VIctory ended with code %result%. See belobug-renderer-test.log.
pause

