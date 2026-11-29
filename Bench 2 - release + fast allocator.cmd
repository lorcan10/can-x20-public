@echo off
rem Benchmark run: release build with mimalloc as the allocator. Start a new game, skip cutscenes as usual, close once free roam starts.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-6700xt.ps1' -Tag bench-mimalloc -ExeName victory-release-mi.exe -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
