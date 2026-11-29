# Records a short Windows performance trace (CPU samples, thread switches and waits) while the game runs.
# Asks for administrator rights once (Windows needs them to record). Nothing is installed or changed.
#   -Seconds 30     how long to record
#   -Delay 15       seconds to wait first, so you can click back into the game
# The trace covers the whole PC for that time: it lists running programs and file paths.
param([int]$Seconds = 30, [int]$Delay = 15, [string]$Out = '', [switch]$Elevated)

$dir = Join-Path $PSScriptRoot 'traces'
if (-not $Out) { $Out = Join-Path $dir ("victory-{0}.etl" -f (Get-Date -Format 'yyyyMMdd-HHmmss')) }
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
if (-not $admin) {
    New-Item -ItemType Directory -Force $dir | Out-Null
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Seconds $Seconds -Delay $Delay -Out `"$Out`" -Elevated"
    Write-Host "Asked for administrator rights. Trace will be: $Out"
    exit 0
}

$note = [IO.Path]::ChangeExtension($Out, '.txt')
function Note($s) { Add-Content -Encoding utf8 $note ("{0}  {1}" -f (Get-Date -Format o), $s); Write-Host $s }
$status = (& wpr.exe -status 2>&1 | Out-String)
if ($status -notmatch 'not recording') { Note "Another recording is already running; not touching it.`r`n$status"; Start-Sleep 8; exit 3 }
if (-not (Get-Process victory -ErrorAction SilentlyContinue)) { Note 'The game is not running; nothing recorded.'; Start-Sleep 8; exit 2 }

Write-Host "Click back into the game now. Recording starts in $Delay seconds..."
Start-Sleep $Delay
& wpr.exe -start CPU -filemode 2>&1 | Out-String | ForEach-Object { if ($_.Trim()) { Note $_.Trim() } }
if ($LASTEXITCODE -ne 0) { Note "wpr -start failed with code $LASTEXITCODE"; Start-Sleep 8; exit 4 }
Note "recording started ($Seconds s), game process id $((Get-Process victory | Select-Object -First 1).Id)"
Start-Sleep $Seconds
Note 'recording stopped; writing the file (this takes a minute)'
& wpr.exe -stop $Out 2>&1 | Out-String | ForEach-Object { if ($_.Trim()) { Note $_.Trim() } }
Note "done, exit $LASTEXITCODE, size $([math]::Round((Get-Item $Out -ErrorAction SilentlyContinue).Length / 1MB)) MB"
Start-Sleep 5
