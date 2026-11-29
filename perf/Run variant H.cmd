@echo off
rem Performance test variant H. Settings are listed at the top of the log it writes in perf\logs.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Variant.ps1" -Variant H
pause
