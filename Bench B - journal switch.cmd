@echo off
rem Benchmark run: default build + VICTORY_PORT_JOURNAL=1 (heap records asked for at submit, journal split into parts). New game, skip cutscenes as usual, close with the X button once free roam starts.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0perf\Run-6700xt.ps1' -Tag bench-portjournal -ExeName victory-release-mi.exe -Extra @{VICTORY_PIPELINE_BOOK='1';VICTORY_PORT_JOURNAL='1';VICTORY_LOG='warn,victory_gpu::host=info,victory_gpu::list::thin=info,victory_gpu::port=info,victory_gpu::port_descriptors=info,victory_gpu::port_journal=info,victory_gpu::cores=info'}"
pause
