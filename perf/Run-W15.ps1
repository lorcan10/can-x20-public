# Starts RAZDA4A XEN "Wave 15" (work\razda4a-xen-w15, branch release/stage38-main, built with the save logging as
# victory-w15.exe) through Run-Razda.ps1: its own launcher file's settings, cache-w15, above normal priority as its
# launcher starts it, and the light memory watch beside it.
# Its Main settings set VICTORY_FILE_PHYSICAL=1: the console's memory (4,679 MB) sits in temporary files under
# %LOCALAPPDATA%\victory\physical while the game runs. This stops before the start when less than -NeedFreeGB is
# free on that disk.
#   -Prepare / -Warm   pass through (translate shaders / pre-build pipelines, then stop); no space check, no watch
param([switch]$Prepare, [switch]$Warm, [double]$NeedFreeGB = 7.5, [string]$Tag = 'w15', [hashtable]$More = @{})
$perf = $PSScriptRoot
$common = @{ ExeName = 'victory-w15.exe'; Tree = 'razda4a-xen-w15'; CacheName = 'cache-w15'; Tag = $Tag; More = $More }
if ($Prepare) { & (Join-Path $perf 'Run-Razda.ps1') @common -Prepare; exit $LASTEXITCODE }
if ($Warm) { & (Join-Path $perf 'Run-Razda.ps1') @common -Warm; exit $LASTEXITCODE }
$drive = (Get-Item $env:LOCALAPPDATA).PSDrive
$free = $drive.Free / 1GB
$ram = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB
Write-Host ("{0}: has {1:N1} GB free; RAM available {2:N1} GB." -f $drive.Name, $free, $ram)
if ($free -lt $NeedFreeGB) {
    Write-Host ("Not started: this version puts up to 4.7 GB of temporary files on {0}: while the game runs, and less than {1} GB is free there." -f $drive.Name, $NeedFreeGB)
    exit 3
}
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }
$logs = Join-Path $perf 'logs'
New-Item -ItemType Directory -Force $logs | Out-Null
$csv = Join-Path $logs ("mem-{0}-{1}.csv" -f $Tag, (Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $perf 'Watch-Memory.ps1')`"", '-Out', "`"$csv`"")
Write-Host "Memory watch: $csv"
& (Join-Path $perf 'Run-Razda.ps1') @common -AboveNormal
exit $LASTEXITCODE
