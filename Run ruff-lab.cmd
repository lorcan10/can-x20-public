@echo off
rem ruff-lab build with its own cache. Log goes to perf\logs. The original launcher is Run Victory Belobug AMD.cmd.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-Ruff.ps1"
pause
