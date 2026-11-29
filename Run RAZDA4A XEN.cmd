@echo off
rem RAZDA4A XEN (crossducking/RAZDA4A-XEN, built from source), Series S profile, its own default settings.
rem (28 Nov: the 256 MB spare-buffer variant was a few percent faster but had two faults in five runs; it is kept
rem  as "Test - RAZDA4A XEN + spare buffers 256.cmd". See perf\results.md.)
rem Close other programs first: the game needs 25-28 GB of memory and freezes when the PC runs short.
rem Uses its own folders and a copy of the save; the usual save and build are not touched.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-Razda.ps1" %*
