@echo off
rem Same as Run 6700XT fork.cmd, log tagged "quiet" (background apps closed).
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0Run-6700xt.ps1' -Tag quiet -Extra @{VICTORY_PIPELINE_BOOK='1'}"
pause
