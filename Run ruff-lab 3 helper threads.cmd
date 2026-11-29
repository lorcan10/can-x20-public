@echo off
rem Test 1: ruff-lab, unchanged except three helper threads for copies instead of six.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Ruff.ps1' -Extra @{VICTORY_WIDE_THREADS='3'}"
pause
