# Starts the game on KLBF Lab v26.11.3 (PastiiJay/klbf-lab, branch stable-amd, built from source in
# work\klbf-lab-1127) through the project's own play.ps1, with a timestamped log.
# Settings: the ones its settings window recommends for an RX 6000 card (Get-KlbfRecommended):
# console Series S profile with AMD FSR, memory hooks and texture trim, no frame generation.
# Own folders under KLBF_HOME (cache, data, launcher, save-backups). Its saves start as a COPY of the
# usual ones (victory-belobug-amd\data), so the usual save is never written by this build.
#   -Prepare     fetch the two official components and translate the shaders, then stop
#   -ProfileX    the project's own default instead (console Series X profile, FSR Ultra Performance)
#   -More @{..}  extra switches, last word
param(
    [switch]$Prepare,
    [switch]$ProfileX,
    # Skips play.ps1's own preparation before the start. Needed once a pipeline book exists: play.ps1 would
    # otherwise run a full `victory warm` (every pipeline the title ever created, 83,000) before the game.
    [switch]$NoPrecompile,
    [hashtable]$More = @{},
    [string]$Tag = '',
    [string]$Game = $env:CAN_X20_GAME_DIR
)

if (-not $Game) {
    Write-Host 'Set CAN_X20_GAME_DIR or supply -Game with the game folder.'
    exit 2
}
$outputs = Split-Path $PSScriptRoot -Parent
$repo = Join-Path $outputs '..\work\klbf-lab-1127' | Resolve-Path
$exe = Join-Path $repo 'target\diag\victory.exe'
if (-not (Test-Path $exe)) { Write-Host "KLBF Lab build not found: $exe"; exit 2 }
if (-not (Test-Path (Join-Path $Game 'game_scarlett_master.exe'))) { Write-Host "Game executable not found in $Game"; exit 2 }
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }

$root = "$env:LOCALAPPDATA\victory-belobug-amd"
$klbfHome = Join-Path $root 'klbf-home'
$env:KLBF_HOME = $klbfHome
# The saves: copied once from the usual folder (without its crash dumps); later starts keep KLBF's own.
$data = Join-Path $klbfHome 'data'
if (-not (Test-Path $data)) {
    New-Item -ItemType Directory -Force $data | Out-Null
    robocopy (Join-Path $root 'data') $data /E /XD temp /NFL /NDL /NJH /NJS /NP | Out-Null
    Write-Host "Saves copied to $data"
}

$switches = if ($ProfileX) { "-FsrX -FsrQuality ultraperformance -Output 3840x2160 -Hooks -TexTrim" } else { "-Fsr -Hooks -TexTrim" }
if ($Prepare) { $switches += ' -OnlyPrecompile' }
elseif ($NoPrecompile) { $switches += ' -NoPrecompile' }
if ($More.Count) {
    $pairs = $More.Keys | ForEach-Object { "$_='$([string]$More[$_] -replace "'", "''")'" }
    $switches += " -More @{" + ($pairs -join ';') + "}"
}

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Prepare) { 'klbf-prepare' } else { 'klbf' }
if ($Tag) { $kind = "$kind-$Tag" }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
[IO.File]::WriteAllLines($log, @("# variant $kind started $(Get-Date -Format o)", "# build klbf-lab v26.11.3 (stable-amd 6f53d9a, diag)", "# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)", "# play.ps1 $switches"))

Write-Host "KLBF Lab. Log: $log"
$play = Join-Path $repo 'play.ps1'
$inner = "& '$play' -Game '$Game' $switches"
# The game's output goes to the log through cmd (PowerShell's own redirection would stop play.ps1 at
# the first line the game writes to its error stream).
$shell = Start-Process cmd.exe -ArgumentList "/c `"powershell.exe -NoProfile -ExecutionPolicy Bypass -Command `"$inner`" >> `"$log`" 2>&1`"" -PassThru -WindowStyle Hidden -WorkingDirectory $repo
# If the process outlives its window (seen with the other builds), it is ended here.
$seen = $false; $gone = 0; $ended = $false
while (-not $shell.HasExited) {
    Start-Sleep 3
    if ($Prepare) { continue }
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
