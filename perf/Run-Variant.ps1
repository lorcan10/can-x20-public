# Starts the game with one named set of runtime switches and a fresh, timestamped log.
# Same exe, cache, saves, Series S profile, 1080p output and 2 pipeline workers as
# "Run Victory Belobug AMD.cmd". Variants are cumulative: C = B + C's switches, and so on.
#   -Variant A..H   which rung of the ladder
#   -Skip D,E       leave out the switches of those rungs
#   -Extra @{VICTORY_X='1'}   add or override single switches
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[A-H]$')][string]$Variant,
    [string[]]$Skip = @(),
    [hashtable]$Extra = @{},
    [switch]$Diag,   # use the diagnostics build in work\target-exp instead of the working exe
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
$exe = if ($Diag) { Join-Path $outputs '..\work\target-exp\diag\victory.exe' | Resolve-Path }
else { Join-Path $outputs '..\work\victory-belobug-amd\target\release\victory.exe' | Resolve-Path }
if (-not (Test-Path $Game)) { Write-Host "Game executable not found: $Game"; exit 2 }

$base = [ordered]@{
    VICTORY_CACHE_DIR        = "$env:LOCALAPPDATA\victory-belobug-amd\cache-baseline"
    VICTORY_DATA_DIR         = "$env:LOCALAPPDATA\victory-belobug-amd\data"
    VICTORY_PIPELINE_WORKERS = '2'
    VICTORY_PORT_CONSTANTS   = '1'
    VICTORY_OUTPUT           = '1920x1080'
    VICTORY_LOG              = 'warn,victory_gpu::host=info,victory_gpu::port=info,victory_gpu::port_descriptors=info,victory_gpu::port_cbv=info,victory_gpu::port_journal=info,victory_gpu::watch=info,victory_gpu::descriptor=info,victory_gpu::queue=info,victory_gpu::land=info'
}
$ladder = [ordered]@{
    B = @{}   # relay and late wait left at the runtime's defaults (on)
    C = @{ VICTORY_RELAY_COPY = '1' }
    D = @{ VICTORY_THIN = '1'; VICTORY_JOIN_PARTS = '8'; VICTORY_CARD_REHASH_RUNS = '1'; VICTORY_JOIN_COPIES = '1'; VICTORY_CARD_STEPS = '2' }
    E = @{ VICTORY_UPLOAD_AHEAD = '1'; VICTORY_TEXTURE_NO_WAIT = '1' }
    F = @{ VICTORY_PORT_DESCRIPTORS = '1' }
    G = @{ VICTORY_PORT_CBV = '1' }
    H = @{ VICTORY_PORT_GUARD = '1'; VICTORY_PORT_JOURNAL = '1' }
}

$set = [ordered]@{}
foreach ($k in $base.Keys) { $set[$k] = $base[$k] }
if ($Variant -eq 'A') {
    $set['VICTORY_RELAY'] = '0'; $set['VICTORY_LATE_WAIT'] = '0'
}
else {
    foreach ($rung in $ladder.Keys) {
        if ($Skip -notcontains $rung) { foreach ($k in $ladder[$rung].Keys) { $set[$k] = $ladder[$rung][$k] } }
        if ($rung -eq $Variant) { break }
    }
}
foreach ($k in $Extra.Keys) { $set[$k] = [string]$Extra[$k] }

# Nothing inherited: only the switches above reach the game.
Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
foreach ($k in $set.Keys) { Set-Item "Env:\$k" $set[$k] }

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$tag = $Variant + $(if ($Skip.Count) { '-no' + ($Skip -join '') } else { '' }) + $(if ($Extra.Count) { '-x' } else { '' }) + $(if ($Diag) { '-diag' } else { '' })
$log = Join-Path $logDir ("variant-{0}-{1}.log" -f $tag, (Get-Date -Format 'yyyyMMdd-HHmmss'))

$header = @("# variant $tag started $(Get-Date -Format o)", "# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)")
$header += $set.Keys | ForEach-Object { "# $_=$($set[$_])" }
[IO.File]::WriteAllLines($log, $header)

Write-Host "Variant $tag. Log: $log"
cmd /c "`"$exe`" run `"$Game`" --execute --console series-s >> `"$log`" 2>&1"
$code = $LASTEXITCODE
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
