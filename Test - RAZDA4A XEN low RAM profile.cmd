@echo off
rem RAZDA4A XEN as published, with one change: the project's low-RAM profile (low_commit). The console's memory
rem (4.7 GB) is kept in a temporary file on C: instead of in Windows' page file, so Windows can set it aside
rem and fetch it back from the fast disk. The file is removed when the game closes.
rem Needs 7.5 GB free on C: and does not start with less. A memory watch runs beside the game (perf\logs\mem-lowram-*.csv).
rem Close other programs first, as for the normal launcher.
rem Verdict, 29 Nov (two runs): REJECTED. The game holds as much memory as before (26 GB), the slowdown and hitches
rem late in a session still come, and one of the two runs ended in a graphics fault. Use "Run RAZDA4A XEN.cmd".
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-LowRam.ps1" %*
if errorlevel 2 pause
