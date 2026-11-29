# Starts the game on the kyokyotosh/VIctory-6700XT build (work\target-6700xt\diag\victory.exe, commit 6a77218)
# with the settings of that fork's own scripts\play.ps1 -Console series-s, and a timestamped log.
# Own shader/pipeline cache (cache-6700xt); same saves folder as the other launchers.
#   -Extra @{VICTORY_THIN_THREADS='2'}   add or override single switches
#   -Shaders                             translate every shader ahead of time instead of starting the game
#   -Warm                                pre-build the pipelines earlier runs drew with
#   -Safe                                the fork's "safe" list (without its newest, faster ways)
param(
    [hashtable]$Extra = @{},
    [switch]$Shaders,
    [switch]$Warm,
    [switch]$Safe,
    [string]$Tag = '',
    # Which build in work\target-6700xt\diag: victory.exe (baseline), victory-sweep.exe, victory-sweep-heaps.exe
    [string]$ExeName = 'victory.exe',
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
$exe = Join-Path $work "target-6700xt\diag\$ExeName"
if (-not (Test-Path $exe)) { Write-Host "6700 XT build not found: $exe"; exit 2 }
if (-not (Test-Path $Game)) { Write-Host "Game executable not found: $Game"; exit 2 }
# A variant runs under the name victory.exe in the same place: under another file name the
# graphics driver starts with an empty shader cache (black picture, pipelines made again).
# The baseline (victory-base.exe) is put back when the game ends.
$diag = Split-Path $exe -Parent
$variant = $ExeName
$restore = $false
if ($ExeName -ne 'victory.exe') {
    if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }
    if (-not (Test-Path (Join-Path $diag 'victory-base.exe'))) { Write-Host 'No victory-base.exe to put back afterwards.'; exit 2 }
    Copy-Item $exe (Join-Path $diag 'victory.exe') -Force
    Copy-Item ([IO.Path]::ChangeExtension($exe, '.pdb')) (Join-Path $diag 'victory.pdb') -Force
    $exe = Join-Path $diag 'victory.exe'
    $ExeName = 'victory.exe'
    $restore = $true
}

$set = [ordered]@{
    VICTORY_CACHE_DIR        = "$env:LOCALAPPDATA\victory-belobug-amd\cache-6700xt"
    VICTORY_DATA_DIR         = "$env:LOCALAPPDATA\victory-belobug-amd\data"
    # host: the frame and stage lines; list::thin: list calls and their cost each second;
    # frame=debug: one line per presented frame (per-frame times for Compare-Runs.ps1).
    VICTORY_LOG              = 'warn,victory_gpu::host=info,victory_gpu::list::thin=info,victory_gpu::frame=debug'
    # scripts\play.ps1, common part
    VICTORY_TEXTURE_NO_WAIT  = '1'
    VICTORY_RELAY            = '2'
    VICTORY_WIDE_BACK        = '1'
    VICTORY_CARD_REHASH_RUNS = '1'
    VICTORY_JOIN_COPIES      = '1'
    VICTORY_INDIRECT_WINDOW  = '1'
    VICTORY_RELAY_COPY       = '1'
    VICTORY_CARD_STEPS       = '2'
    VICTORY_INDIRECT_BATCH   = '2'
    VICTORY_MAP_THREADS      = '1'
    VICTORY_TITLE_PRIORITIES = '0'
    VICTORY_CARD_AWAKE       = '1'
    VICTORY_SHOW_AFTER       = '1'
    VICTORY_AMBIENT          = '0.8'
    VICTORY_D3D12_DRED       = 'light'
    # -Console series-s
    VICTORY_UPSCALER         = '6'
}
if ($Safe) { $set.VICTORY_UNDER_WIDE = '0'; $set.VICTORY_LAND_ECHO = '0' }
else { $set.VICTORY_THIN = '1'; $set.VICTORY_JOIN_PARTS = '8'; $set.VICTORY_UPLOAD_AHEAD = '1' }
foreach ($k in $Extra.Keys) { $set[$k] = [string]$Extra[$k] }

Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
foreach ($k in $set.Keys) { Set-Item "Env:\$k" $set[$k] }

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Shaders) { '6700xt-shaders' } elseif ($Warm) { '6700xt-warm' } else { '6700xt' }
if ($Tag) { $kind = "$kind-$Tag" }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
$header = @("# variant $kind started $(Get-Date -Format o)", "# build $variant","# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)")
$header += $set.Keys | ForEach-Object { "# $_=$($set[$_])" }
[IO.File]::WriteAllLines($log, $header)

Write-Host "6700 XT build. Log: $log"
Push-Location (Join-Path $work 'victory-6700xt')
if ($Shaders) {
    $rpf = Join-Path (Split-Path $Game -Parent) 'shaders.rpf'
    cmd /c "`"$exe`" shaders `"$rpf`" >> `"$log`" 2>&1"
}
elseif ($Warm) {
    cmd /c "`"$exe`" warm --used >> `"$log`" 2>&1"
}
else {
    # The process keeps running (and playing sound) after its window is closed, so this
    # watches for the window going away and then ends the process itself.
    $shell = Start-Process cmd.exe -ArgumentList "/c `"`"$exe`" run `"$Game`" --console series-s --execute >> `"$log`" 2>&1`"" -PassThru -WindowStyle Hidden
    $seen = $false; $gone = 0; $ended = $false
    while (-not $shell.HasExited) {
        Start-Sleep 3
        $v = Get-Process ([IO.Path]::GetFileNameWithoutExtension($ExeName)) -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $v) { continue }
        if ($v.MainWindowHandle -ne 0) { $seen = $true; $gone = 0 }
        elseif ($seen) { $gone++; if ($gone -ge 4) { Stop-Process -Id $v.Id -Force; $ended = $true; Start-Sleep 5 } }
    }
    $LASTEXITCODE = if ($ended) { 0 } else { $shell.ExitCode }
    if ($ended) { Start-Sleep 2; [IO.File]::AppendAllText($log, "Window closed by the user; the launcher ended the process.`r`n") }
}
$code = $LASTEXITCODE
Pop-Location
if ($restore) {
    Start-Sleep 2
    Copy-Item (Join-Path $diag 'victory-base.exe') (Join-Path $diag 'victory.exe') -Force
    Copy-Item (Join-Path $diag 'victory-base.pdb') (Join-Path $diag 'victory.pdb') -Force
}
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
