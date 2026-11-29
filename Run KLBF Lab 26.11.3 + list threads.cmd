@echo off
rem KLBF Lab v26.11.3 as "Run KLBF Lab 26.11.3.cmd", plus VICTORY_THIN=1 (list calls translated by threads of ours)
rem on 4 threads, as RAZDA4A XEN uses (KLBF's own default is 8, too many for six cores).
rem Its launcher already has the table memo on (VICTORY_TABLE_MEMO=1). -NoPrecompile: no full pipeline warm before the start.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Klbf.ps1' -Tag thin4 -NoPrecompile -More @{VICTORY_THIN='1';VICTORY_THIN_THREADS='4'}"
