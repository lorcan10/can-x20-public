@echo off
rem Benchmark run: release build. Start a new game, skip cutscenes as usual, close the game once free roam starts.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-6700xt.ps1' -Tag bench-release -ExeName victory-release.exe -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
