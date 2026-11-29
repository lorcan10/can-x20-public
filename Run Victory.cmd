@echo off
if not defined CAN_X20_GAME_DIR (
  echo Set CAN_X20_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
set "VICTORY_GAME_DIR=%CAN_X20_GAME_DIR%"
"%~dp0victory.exe" run "%CAN_X20_GAME_DIR%\game_scarlett_master.exe" --execute
if errorlevel 1 pause
