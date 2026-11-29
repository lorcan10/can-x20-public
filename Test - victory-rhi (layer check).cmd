@echo off
rem TEST ONLY: victory-rhi (cyberclanker/victory-rhi, branch gtx970, built from source), Series S, no DLSS,
rem no frame generation (this fork has none for AMD). Layer 1 in check mode by default: it measures, it does
rem not change what the game draws. Other choices: add  -Layer off  or  -Layer on  after the file name.
rem Uses its own folders and a copy of the save (rhi-home); the usual save and the RAZDA4A build are not touched.
rem See perf\results.md, "victory-rhi".
set "args=%*"
if "%args%"=="" set "args=-Layer check"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-Rhi.ps1" %args%
