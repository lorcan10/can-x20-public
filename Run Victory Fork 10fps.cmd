@echo off
if not defined CAN_X20_GAME_DIR (
  echo Set CAN_X20_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
set "VICTORY_GAME_DIR=%CAN_X20_GAME_DIR%"
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory-fork-10fps\cache"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\victory-fork-10fps\data"
set "VICTORY_JOIN_PARTS=1"
set "VICTORY_BACK_OWN_VIEW=1"
set "VICTORY_INDIRECT_GATHER=1"
set "VICTORY_CARD_REHASH_RUNS=1"
set "VICTORY_INDIRECT_WINDOW=1"
set "VICTORY_COPY_PLAIN=1"
set "VICTORY_ASYNC_SUBMIT=1"
set "VICTORY_TEXTURE_NO_WAIT=1"
"%~dp0victory-fork-10fps.exe" run "%CAN_X20_GAME_DIR%\game_scarlett_master.exe" --execute --console series-x
if errorlevel 1 pause
