# Starts the game on the ruff-lab build (work\target-ruff\release\victory.exe) with the
# settings its README was tested with on an RX 6600 XT / Ryzen 5 3600, and a timestamped log.
# Own shader/pipeline cache (cache-ruff); same saves folder as the Belobug launcher.
# Differences from the README's list: VICTORY_FFX_SIMPLE=1 instead of VICTORY_FFX_DIR (AMD's
# FidelityFX SDK is not installed here), and no VICTORY_DSTORAGE_WORKERS (that is for hard disks).
#   -Extra @{VICTORY_X='1'}   add or override single switches
#   -Warm                     pre-build pipelines instead of starting the game
param(
    [hashtable]$Extra = @{},
    [switch]$Warm,
    [string]$Game = ''
)

if (-not $Game) {
    if (-not $env:CAN_X20_GAME_DIR) {
        Write-Host 'Set CAN_X20_GAME_DIR to the game folder or supply -Game with the executable path.'
        exit 2
    }
    $Game = Join-Path $env:CAN_X20_GAME_DIR 'game_scarlett_master.exe'
}

$outputs = Split-Path $PSScriptRoot -Parent
$work = Join-Path $outputs '..\work' | Resolve-Path
$exe = Join-Path $work 'target-ruff\release\victory.exe'
if (-not (Test-Path $exe)) { Write-Host "ruff-lab build not found: $exe"; exit 2 }
if (-not (Test-Path $Game)) { Write-Host "Game executable not found: $Game"; exit 2 }

$set = [ordered]@{
    VICTORY_CACHE_DIR                = "$env:LOCALAPPDATA\victory-belobug-amd\cache-ruff"
    VICTORY_DATA_DIR                 = "$env:LOCALAPPDATA\victory-belobug-amd\data"
    VICTORY_LOG                      = 'warn,victory_gpu::host=info'
    VICTORY_SHADER_OPT               = '0'
    VICTORY_SKIP_PIPELINES           = (Get-Content (Join-Path $work 'ruff-lab\docs\klbf\skip-amd.txt') -Raw).Trim()
    VICTORY_LATE_WAIT                = '3'
    VICTORY_RELAY_COPY_QUEUE         = '0'
    VICTORY_WIDE_BACK                = '1'
    VICTORY_WIDE_MERGE               = '1'
    VICTORY_WIDE_REFRESH             = '1'
    VICTORY_WIDE_THREADS             = '6'
    VICTORY_UNDER_WRITES_WORDS       = '0'
    VICTORY_UNDER_WRITES_RUNS        = '100000'
    VICTORY_UNDER_WRITES_MASKS       = '1'
    VICTORY_UNDER_WRITES_MASKS_LEAST = '1'
    VICTORY_CARD_FETCH_INFLIGHT      = '1'
    VICTORY_COPY_CHANGED             = '1'
    VICTORY_RANGED                   = '1'
    VICTORY_HEAP_RESCAN_FRAMES       = '64'
    VICTORY_CARD_BUFFERS_MB          = '1024'
    VICTORY_CARD_REHASH_RUNS         = '1'
    VICTORY_JOIN_COPIES              = '1'
    VICTORY_PIPELINE_WORKERS         = '4'
    VICTORY_PIPELINE_WAIT_MS         = '250'
    VICTORY_COMMIT_RESERVE_MB        = '2048'
    VICTORY_REMAP_LEAN               = '1'
    VICTORY_TEXTURE_MAX_DIM          = '1024'
    VICTORY_TEXTURE_LRU              = '1'
    VICTORY_TEXTURE_ROOM_PERCENT     = '92'
    VICTORY_TEXTURE_KEEP_PERCENT     = '78'
    VICTORY_DYNAMIC_SLOTS            = '524288'
    VICTORY_AMBIENT_SHADE            = '0'
    VICTORY_DISPLAY_MODE             = '1280x720'
    # AMD's PC FidelityFX SDK is not installed, so the plain built-in upscale stands in for FSR.
    # With the SDK: remove this line and set VICTORY_FFX_DIR to its Kits\FidelityFX\signedbin folder.
    VICTORY_FFX_SIMPLE               = '1'
}
foreach ($k in $Extra.Keys) { $set[$k] = [string]$Extra[$k] }

Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
foreach ($k in $set.Keys) { Set-Item "Env:\$k" $set[$k] }

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Warm) { 'ruff-warm' } else { 'ruff' }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
$header = @("# variant $kind started $(Get-Date -Format o)", "# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)")
$header += $set.Keys | Where-Object { $_ -ne 'VICTORY_SKIP_PIPELINES' } | ForEach-Object { "# $_=$($set[$_])" }
[IO.File]::WriteAllLines($log, $header)

Write-Host "ruff-lab build. Log: $log"
Push-Location (Join-Path $work 'ruff-lab')
if ($Warm) {
    $rpf = Join-Path (Split-Path $Game -Parent) 'shaders.rpf'
    cmd /c "`"$exe`" translate --cache --pipelines --jobs 8 `"$rpf`" >> `"$log`" 2>&1"
}
else {
    cmd /c "`"$exe`" run --console series-s `"$Game`" --execute >> `"$log`" 2>&1"
}
$code = $LASTEXITCODE
Pop-Location
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
