@echo off
rem Speed test: RAZDA4A XEN as published plus VICTORY_HEAP_RECHECK=0 (textures picked by index are not looked
rem at again after their upload). First on the project's own list of untried speed switches. Risk: a texture
rem the game repaints may show an old picture (water, screens, signs). Close other programs first.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag norecheck -More @{VICTORY_HEAP_RECHECK='0'}"
