@echo off
rem RAZDA4A XEN "Wave 15" (source branch release/stage38-main, 80d214c of 29 Nov), built here from source beside the
rem present build, with its own default ("Main") settings, its own cache folder, and the save logging added
rem (perf\savelog.patch: one log line each time the game opens, reads or writes a save). The present build is not touched.
rem Its settings keep 4.7 GB of the game's memory in a temporary file on C: while it runs, so C: needs room.
rem A memory watch runs beside the game (perf\logs\mem-w15-*.csv). Close other programs first.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-W15.ps1" %*
if errorlevel 2 pause
