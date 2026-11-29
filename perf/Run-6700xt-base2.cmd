@echo off
rem Unmodified build, log tagged base2 (new baseline with the fuller pipeline cache).
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0Run-6700xt.ps1' -Tag base2 -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
