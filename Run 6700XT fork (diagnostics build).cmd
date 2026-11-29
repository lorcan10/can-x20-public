@echo off
rem kyokyotosh/VIctory-6700XT build (6a77218) with its own cache. Log goes to perf\logs.
rem The known-good launcher is Run ruff-lab.cmd.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-6700xt.ps1' -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
