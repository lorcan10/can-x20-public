# Starts the game on Vice-Tay (TaynanGT/Vice-Tay, built from source in work\vice-tay) through the
# project's own scripts\play.ps1, with a timestamped log.
# Settings: what its launcher picks for an AMD card (-Machine auto -> its 7900xtx list), console
# Series S profile, in a window, without its on-screen panel, and the title's own upscaler
# (VICTORY_UPSCALER=6) as on the 6700 XT fork, so the two builds draw the same picture.
# Own folders under vicetay-home (cache, data). Its saves start as a COPY of the usual ones
# (victory-belobug-amd\data), so the usual save is never written by this build.
#   -Prepare     translate the shaders ahead, then stop
#   -Warm        pre-build the pipelines earlier runs of this build drew with, then stop
#   -Relay0      relay mode 0: what its launcher uses on the RX 6900 XT with this same driver
#                (its issue #138, card resets at world load)
#   -Safe        its "safe" list (without its newest, faster ways)
#   -More @{..}  extra switches, last word
param(
    [switch]$Prepare,
    [switch]$Warm,
    [switch]$Relay0,
    [switch]$Safe,
    [hashtable]$More = @{},
    [string]$Tag = '',
    [string]$Game = $env:CAN_X20_GAME_DIR
)

if (-not $Game) {
    Write-Host 'Set CAN_X20_GAME_DIR or supply -Game with the game folder.'
    exit 2
}
$outputs = Split-Path $PSScriptRoot -Parent
$repo = (Join-Path $outputs '..\work\vice-tay' | Resolve-Path).Path
$exe = Join-Path $repo 'target\diag\victory.exe'
$gameExe = Join-Path $Game 'game_scarlett_master.exe'
if (-not (Test-Path $exe)) { Write-Host "Vice-Tay build not found: $exe"; exit 2 }
if (-not (Test-Path $gameExe)) { Write-Host "Game executable not found in $Game"; exit 2 }
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }

$root = "$env:LOCALAPPDATA\victory-belobug-amd"
$vtHome = Join-Path $root 'vicetay-home'
# The saves: copied once from the usual folder (without its crash dumps); later starts keep Vice-Tay's own.
$data = Join-Path $vtHome 'data'
if (-not (Test-Path $data)) {
    New-Item -ItemType Directory -Force $data | Out-Null
    robocopy (Join-Path $root 'data') $data /E /XD temp /NFL /NDL /NJH /NJS /NP | Out-Null
    Write-Host "Saves copied to $data"
}
# play.ps1 keeps these (where the files are) and clears every other VICTORY_ setting it inherits.
Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
$env:VICTORY_GAME_DIR = $Game
$env:VICTORY_CACHE_DIR = Join-Path $vtHome 'cache'
$env:VICTORY_DATA_DIR = $data

# The log lines the measuring scripts read: host (frame and stage lines), list::thin (list calls),
# frame=debug (one line per presented frame).
$extra = [ordered]@{
    VICTORY_LOG      = 'info,victory_gpu::frame=debug'
    VICTORY_UPSCALER = '6'
}
if ($Relay0) { $extra.VICTORY_RELAY = '0' }
foreach ($k in $More.Keys) { $extra[$k] = [string]$More[$k] }

$switches = "-Console series-s -Windowed -NoPanel"
if ($Safe) { $switches += ' -Safe' }
$pairs = $extra.Keys | ForEach-Object { "$_='$([string]$extra[$_] -replace "'", "''")'" }
$switches += " -More @{" + ($pairs -join ';') + "}"

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Prepare) { 'vicetay-prepare' } elseif ($Warm) { 'vicetay-warm' } else { 'vicetay' }
if ($Tag) { $kind = "$kind-$Tag" }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
$head = (git -C $repo rev-parse --short HEAD 2>$null)
[IO.File]::WriteAllLines($log, @("# variant $kind started $(Get-Date -Format o)", "# build vice-tay $head (diag)", "# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)", "# play.ps1 $switches"))

Write-Host "Vice-Tay. Log: $log"
if ($Prepare -or $Warm) {
    # The same call play.ps1 makes before a start, so the start finds the work done.
    Push-Location $repo
    $step = if ($Prepare) { "shaders --if-needed `"$Game`"" } else { 'warm --used' }
    cmd /c "`"$exe`" $step >> `"$log`" 2>&1"
    $code = $LASTEXITCODE
    Pop-Location
    [IO.File]::AppendAllText($log, "Exit code: $code`r`n")
    Write-Host "Ended with code $code."
    exit $code
}

$play = Join-Path $repo 'scripts\play.ps1'
$inner = "& '$play' -Exe '$gameExe' $switches"
# The game's output goes to the log through cmd (PowerShell's own redirection would stop play.ps1 at
# the first line the game writes to its error stream).
$shell = Start-Process cmd.exe -ArgumentList "/c `"powershell.exe -NoProfile -ExecutionPolicy Bypass -Command `"$inner`" >> `"$log`" 2>&1`"" -PassThru -WindowStyle Hidden -WorkingDirectory $repo
# If the process outlives its window (seen with the other builds), it is ended here.
$seen = $false; $gone = 0; $ended = $false
while (-not $shell.HasExited) {
    Start-Sleep 3
    $v = Get-Process victory -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $v) { continue }
    if ($v.MainWindowHandle -ne 0) { $seen = $true; $gone = 0 }
    elseif ($seen) { $gone++; if ($gone -ge 4) { Stop-Process -Id $v.Id -Force; $ended = $true; Start-Sleep 5 } }
}
$code = if ($ended) { 0 } else { $shell.ExitCode }
if ($ended) { [IO.File]::AppendAllText($log, "Window closed by the user; the launcher ended the process.`r`n") }
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
