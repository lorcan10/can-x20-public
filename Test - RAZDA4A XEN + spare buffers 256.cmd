@echo off
rem RAZDA4A XEN as published, no profiler, with one change: scratch buffers that lists give back are kept for the
rem next lists up to 256 MB (the project's launcher keeps 16 MB, for PCs with 16 GB of RAM; the game used about 170 MB).
rem The first run with this setting raised (512 MB, profiler on) ran smoother and then lost the graphics device after 5 minutes.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag spare256 -More @{VICTORY_SCRATCH_SPARE_MB='256'}"
