@echo off
rem RAZDA4A XEN as published, profiler on as in "Profile - RAZDA4A XEN.cmd", with one change: scratch buffers that lists
rem give back are kept for the next lists up to 512 MB (the project's launcher keeps 16 MB, for PCs with 16 GB of RAM).
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag prof-spare -More @{VICTORY_PHASE2_PROFILE='1';VICTORY_SUBMIT_TRACE='1';VICTORY_SCRATCH_SPARE_MB='512'}"
