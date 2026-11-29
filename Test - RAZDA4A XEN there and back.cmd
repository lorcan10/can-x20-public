@echo off
rem Test for the slowdown late in a long session: is it the place, or the time the game has been running?
rem RAZDA4A XEN with the play settings (spare buffers 256 MB). Play to the new area as before, stay about
rem 5 minutes, then go back to where the run starts and stay about 5 minutes, then close the window.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag back -More @{VICTORY_SCRATCH_SPARE_MB='256'}"
