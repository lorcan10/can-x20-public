@echo off
rem Benchmark run: RAZDA4A XEN as published. Start a new game, skip cutscenes as usual, close once free roam starts.
rem Plays on RAZDA4A XEN's own copy of the save (the copy is backed up as razda-home\data-progress-20261128-1719).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-Razda.ps1" -Tag bench-base
