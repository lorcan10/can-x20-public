@echo off
rem RAZDA4A XEN as published with its built-in profiler on: VICTORY_PHASE2_PROFILE=1 collects, VICTORY_SUBMIT_TRACE=1
rem prints the per-stage breakdown every 5 seconds (without it only the thread and hitch lines are written).
rem Play a few minutes in the usual place, then close. Slightly slower than normal.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag prof2 -More @{VICTORY_PHASE2_PROFILE='1';VICTORY_SUBMIT_TRACE='1'}"
