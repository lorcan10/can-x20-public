# One test: the build in use (RAZDA4A XEN as published) with the project's low-RAM profile and nothing else
# changed, plus the light memory watch beside it (logs\mem-<tag>-<time>.csv).
# The profile (low_commit = VICTORY_FILE_PHYSICAL=1) keeps the console's memory in a temporary file under
# %LOCALAPPDATA%\victory\physical instead of in Windows' page file; the file goes when the game closes.
# The game asks for 4,679 MB of it (the same four requests in every run so far), so that much room has to be
# free on that disk: this stops before the start when less than -NeedFreeGB is free there.
#   -NeedFreeGB   least free space on the disk of %LOCALAPPDATA% to start (the file plus about 3 GB to spare)
param([double]$NeedFreeGB = 7.5, [string]$Tag = 'lowram')
$perf = $PSScriptRoot
$drive = (Get-Item $env:LOCALAPPDATA).PSDrive
$free = $drive.Free / 1GB
$ram = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB
Write-Host ("{0}: has {1:N1} GB free; RAM available {2:N1} GB." -f $drive.Name, $free, $ram)
if ($free -lt $NeedFreeGB) {
    Write-Host ("Not started: the low-RAM profile puts a 4.7 GB file on {0}: while the game runs, and less than {1} GB is free there." -f $drive.Name, $NeedFreeGB)
    exit 3
}
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }
$logs = Join-Path $perf 'logs'
New-Item -ItemType Directory -Force $logs | Out-Null
$csv = Join-Path $logs ("mem-{0}-{1}.csv" -f $Tag, (Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $perf 'Watch-Memory.ps1')`"", '-Out', "`"$csv`"")
Write-Host "Memory watch: $csv"
& (Join-Path $perf 'Run-Razda.ps1') -XenProfile low_commit -Tag $Tag
exit $LASTEXITCODE
