@echo off
rem Speed test: RAZDA4A XEN with the project's own experimental "max FPS" profile (cbv_exp): the game's
rem constant buffers are read in place and not copied (VICTORY_PORT_CBV=1, _PLACE=1, _SHADOW=2). Everything
rem else as published. Experimental: watch for picture faults. Close other programs first.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag cbv -XenProfile cbv_exp"
