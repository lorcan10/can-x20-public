@echo off
rem RAZDA4A XEN as published plus logging only (perf\savelog.patch): one line in the log each time the game
rem opens, lists, reads or writes a save. Nothing else is changed; it plays like the normal launcher.
rem Purpose: find out whether the game asks for a save at all (none has been written since 26 Nov).
rem Close other programs first.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-Razda.ps1' -Tag savelog -ExeName victory-savelog.exe"
