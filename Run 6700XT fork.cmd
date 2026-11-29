@echo off
rem Best build so far: kyokyotosh/VIctory-6700XT 6a77218, release profile, mimalloc allocator. Log goes to perf\logs.
rem Fallbacks: Run 6700XT fork (diagnostics build).cmd, then Run ruff-lab.cmd.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-6700xt.ps1' -ExeName victory-release-mi.exe -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
