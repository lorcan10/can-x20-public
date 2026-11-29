# Starts the game on victory-rhi (cyberclanker/victory-rhi, branch gtx970, built from source in work\victory-rhi)
# to test its "Layer 1" (the title's descriptor writers replaced: VICTORY_LAYER_DESCRIPTORS=0|1|check) on this AMD PC.
# Settings: the fork's own launcher set (scripts\play-foxhound.ps1) with its Series S profile and no DLSS, as that
# script runs on a card without NVIDIA Streamline. AMD: VICTORY_HOST_WAVE left unset (the card's 64 lanes), as the
# fork's script does for AMD. Layer 2 (VICTORY_LAYER_TRACKER) stays 0. This fork has no AMD frame generation and by
# default replaces the title's FSR 4 upscale with a plain stretch (VICTORY_FSR=native keeps the title's own).
# Own folders under rhi-home (cache, data). Its saves start as a COPY of the usual ones (victory-belobug-amd\data).
#   -Layer off|check|on   VICTORY_LAYER_DESCRIPTORS 0 / check / 1
#   -Prepare              translate the shaders ahead (the fork's `victory shaders <game folder>`), then stop
#   -Warm                 make the pipelines earlier runs of this build asked for (`victory warm`), then stop
#   -More @{..}           extra switches, last word
#   -StopAfterWorldSec n  the launcher closes the game n seconds after the first frame line with 1,000+ draws (0: never)
param(
    [ValidateSet('off', 'check', 'on')][string]$Layer = 'off',
    [switch]$Prepare,
    [switch]$Warm,
    [hashtable]$More = @{},
    [string]$Tag = '',
    [int]$StopAfterWorldSec = 0,
    [string]$Game = $env:CAN_X20_GAME_DIR
)

if (-not $Game) {
    Write-Host 'Set CAN_X20_GAME_DIR or supply -Game with the game folder.'
    exit 2
}
$outputs = Split-Path $PSScriptRoot -Parent
$work = (Join-Path $outputs '..\work' | Resolve-Path).Path
$repo = Join-Path $work 'victory-rhi'
$exe = Join-Path $work 'target-rhi\release\victory.exe'
$gameExe = Join-Path $Game 'game_scarlett_master.exe'
if (-not (Test-Path $exe)) { Write-Host "victory-rhi build not found: $exe"; exit 2 }
if (-not (Test-Path $gameExe)) { Write-Host "Game executable not found in $Game"; exit 2 }
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }
$free = (Get-PSDrive C).Free / 1GB
if ($free -lt 6.5) { Write-Host ("Only {0:N1} GB free on C:; not starting (keep 6 GB free)." -f $free); exit 2 }

$root = "$env:LOCALAPPDATA\victory-belobug-amd"
$rhiHome = Join-Path $root 'rhi-home'
$data = Join-Path $rhiHome 'data'
if (-not (Test-Path $data)) {
    New-Item -ItemType Directory -Force $data | Out-Null
    robocopy (Join-Path $root 'data') $data /E /XD temp /NFL /NDL /NJH /NJS /NP | Out-Null
    Write-Host "Saves copied to $data"
}

# The fork's launcher set (scripts\play-foxhound.ps1, 29 Nov, 974deee), Series S, no DLSS.
$set = [ordered]@{
    VICTORY_THIN = '1'; VICTORY_JOIN_PARTS = '8'; VICTORY_RELAY = '2'; VICTORY_RELAY_COPY = '1'; VICTORY_WIDE_BACK = '1'
    VICTORY_CARD_REHASH_RUNS = '1'; VICTORY_JOIN_COPIES = '1'; VICTORY_CARD_STEPS = '2'; VICTORY_CARD_AWAKE = '1'
    VICTORY_CARD_BUFFERS_MIN_KB = '64'; VICTORY_INDIRECT_WINDOW = '1'; VICTORY_INDIRECT_BATCH = '2'
    VICTORY_UPLOAD_AHEAD = '1'; VICTORY_SHOW_AFTER = '1'; VICTORY_MAP_THREADS = '1'
    VICTORY_WC_NO_BACK = '1'; VICTORY_WC_NO_BACK_MIN_KB = '1024'
    VICTORY_SOFT_VIEWS = 'copies'
    VICTORY_TEXTURE_POOL = '1'; VICTORY_RIPE_BLOCKS = '0'; VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_TEXTURE_CATCHUP = '0'
    VICTORY_TEXTURE_STAGE_MS = '16'; VICTORY_LEVELS_ON_DEMAND = '0'
    VICTORY_PRELUDE_UPLOADS = '1'; VICTORY_SHOW_NEW_LATER = '1'; VICTORY_POOL_SMALL = '0'; VICTORY_TABLED_REREAD = '1'
    VICTORY_QUEUE_HOST_TEXTURES = '0'
    VICTORY_HEAP_SYNC_FIRST = '1'; VICTORY_SYNC_IN_PLACE = '1'; VICTORY_SPANS_QUICK = '1'; VICTORY_SYNC_FINE = '1'
    VICTORY_HEAP_SYNC_AT_SUBMIT = '1'
    VICTORY_HELPER_PRIORITY = '1'
    VICTORY_AMBIENT = '0.8'; VICTORY_AMBIENT_AIR = '1.5'; VICTORY_AMBIENT_SPECULAR = '1'
    VICTORY_EARLY_DEPTH = '1'
    VICTORY_LEAVE_OUT = '02384a60fda6f2d0,731a39171b568298'
    VICTORY_PIPELINE_BOOK = '1'
}
# The layer under test; layer 2 off.
$set.VICTORY_LAYER_DESCRIPTORS = @{ off = '0'; check = 'check'; on = '1' }[$Layer]
$set.VICTORY_LAYER_TRACKER = '0'
# Ours: where the files are, the log level.
$set.VICTORY_GAME_DIR = $Game
$set.VICTORY_CACHE_DIR = Join-Path $rhiHome 'cache'
$set.VICTORY_DATA_DIR = $data
$set.VICTORY_LOG = 'info'
foreach ($k in $More.Keys) { $set[$k] = [string]$More[$k] }

Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
Remove-Item Env:\RUST_LOG -ErrorAction SilentlyContinue
foreach ($k in $set.Keys) { Set-Item "Env:\$k" $set[$k] }

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Prepare) { 'rhi-prepare' } elseif ($Warm) { 'rhi-warm' } else { "rhi-$Layer" }
if ($Tag) { $kind = "$kind-$Tag" }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
$head = (git -C $repo rev-parse --short HEAD 2>$null)
$header = @("# variant $kind started $(Get-Date -Format o)", "# build victory-rhi $head (release, x86-64-v3) Series S, no DLSS", "# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)")
$header += $set.Keys | ForEach-Object { "# $_=$($set[$_])" }
[IO.File]::WriteAllLines($log, $header)

Write-Host "victory-rhi, layer 1 $Layer. Log: $log"
Push-Location $repo   # the fork reads victory.toml from here (there is none; the switches above give the paths)
if ($Prepare -or $Warm) {
    $step = if ($Prepare) { "shaders `"$Game`"" } else { 'warm' }
    cmd /c "`"$exe`" $step >> `"$log`" 2>&1"
    $code = $LASTEXITCODE
}
else {
    $shell = Start-Process cmd.exe -ArgumentList "/c `"`"$exe`" run --console series-s `"$gameExe`" --execute >> `"$log`" 2>&1`"" -PassThru -WindowStyle Hidden
    $seen = $false; $gone = 0; $ended = $false; $world = $null; $stopped = $false
    while (-not $shell.HasExited) {
        Start-Sleep 3
        $v = Get-Process victory -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $v) { continue }
        if ($StopAfterWorldSec -gt 0) {
            if (-not $world) {
                # The first frame line with 2,000 draws or more: the world (the log is shared for reading).
                try {
                    $fsr = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($fsr)
                    $txt = $sr.ReadToEnd(); $sr.Close()
                    if ($txt -match 'ms/frame [^\r\n]*?\), ([1-9]\d{3}|\d{5,}) draws/frame') { $world = Get-Date; Write-Host "World reached at $world" }
                } catch {}
            }
            elseif (((Get-Date) - $world).TotalSeconds -ge $StopAfterWorldSec) {
                Stop-Process -Id $v.Id -Force; $stopped = $true; Start-Sleep 5; continue
            }
        }
        if ($v.MainWindowHandle -ne 0) { $seen = $true; $gone = 0 }
        elseif ($seen) { $gone++; if ($gone -ge 4) { Stop-Process -Id $v.Id -Force; $ended = $true; Start-Sleep 5 } }
    }
    $code = if ($ended -or $stopped) { 0 } else { $shell.ExitCode }
    Start-Sleep 2
    if ($stopped) { [IO.File]::AppendAllText($log, "Closed by the launcher $StopAfterWorldSec s after the world was reached.`r`n") }
    elseif ($ended) { [IO.File]::AppendAllText($log, "Window closed by the user; the launcher ended the process.`r`n") }
}
Pop-Location
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
