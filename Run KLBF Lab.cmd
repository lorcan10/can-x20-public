@echo off
setlocal EnableExtensions DisableDelayedExpansion
if not defined CAN_X20_GAME_DIR (
  echo Set CAN_X20_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
set "VICTORY_GAME_DIR=%CAN_X20_GAME_DIR%"
set "VICTORY_SHADER_OPT=0"
set "VICTORY_LATE_WAIT=1"
set "VICTORY_WIDE_BACK=1"
set "VICTORY_PIPELINE_WAIT_MS=24"
set "VICTORY_RELAY_COPY_QUEUE=0"
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-klbf-lab"
set "VICTORY_LOG=info"
cd /d "%~dp0..\work\klbf-lab"
set /p VICTORY_SKIP_PIPELINES=<"docs\klbf\skip-amd.txt"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo Game executable not found in %VICTORY_GAME_DIR%.
  pause
  exit /b 2
)
echo Running KLBF Lab with the configured game files.
echo This launch uses native resolution because the FidelityFX SDK was not found.
echo Output is saved to %~dp0klbf-lab-launch.log.
"target\release\victory.exe" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --execute > "%~dp0klbf-lab-launch.log" 2>&1
set "result=%errorlevel%"
echo Exit code: %result%>> "%~dp0klbf-lab-launch.log"
echo KLBF Lab ended with code %result%. See klbf-lab-launch.log.
pause
