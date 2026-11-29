# Starts the game on RAZDA4A XEN (crossducking/RAZDA4A-XEN, dev branch, built from source in
# work\razda4a-xen as its docs say: release profile, -C target-cpu=x86-64-v3, Agility runtime beside it).
# Settings: read from the project's own "RAZDA4A XEN.bat" at each start (its list outside the profile
# blocks, plus the block of the profile asked for), so this launcher follows that file. Only the places
# of the files and the log are ours. Series S profile, as that file starts it.
# Own folders under razda-home (cache, data). Its saves start as a COPY of the usual ones
# (victory-belobug-amd\data), so the usual save is never written by this build.
#   -Prepare       translate the shaders ahead, then stop
#   -Warm          pre-build the pipelines earlier runs of this build drew with (its warm_shaders.bat), then stop
#   -NoFrameGen    AMD frame generation off (the project's launcher has it on by default)
#   -XenProfile    balanced (its default), safe, low_commit, cbv_exp or wave13_fps
#   -More @{..}    extra switches, last word
param(
    [switch]$Prepare,
    [switch]$Warm,
    [switch]$NoFrameGen,
    [ValidateSet('balanced', 'safe', 'low_commit', 'cbv_exp', 'wave13_fps')][string]$XenProfile = 'balanced',
    [hashtable]$More = @{},
    [string]$Tag = '',
    # Which build in work\razda4a-xen\target\release: victory.exe (as published), victory-mi.exe (+ fast allocator)
    [string]$ExeName = 'victory.exe',
    # Which source tree under work\ gives the settings (its "RAZDA4A XEN.bat") and the working directory.
    # Every build still runs from work\razda4a-xen\target\release under the name victory.exe.
    [string]$Tree = 'razda4a-xen',
    # Which folder under razda-home holds the shader and pipeline caches (a newer version gets its own).
    [string]$CacheName = 'cache',
    # The project's launcher starts the runtime above normal priority from Wave 14 on (start /ABOVENORMAL).
    [switch]$AboveNormal,
    [string]$Game = $env:CAN_X20_GAME_DIR
)

if (-not $Game) {
    Write-Host 'Set CAN_X20_GAME_DIR or supply -Game with the game folder.'
    exit 2
}
$outputs = Split-Path $PSScriptRoot -Parent
$work = (Join-Path $outputs '..\work' | Resolve-Path).Path
$repo = Join-Path $work $Tree
$rel = Join-Path $work 'razda4a-xen\target\release'
if (-not (Test-Path (Join-Path $repo 'RAZDA4A XEN.bat'))) { Write-Host "No RAZDA4A XEN.bat in $repo"; exit 2 }
$exe = Join-Path $rel $ExeName
$gameExe = Join-Path $Game 'game_scarlett_master.exe'
$ffx = Join-Path $work 'klbf-lab-1127\target\diag\ffx'   # AMD FidelityFX SDK 2.4.0 DLLs fetched for KLBF Lab (same files as RAZDA4A ships)
if (-not (Test-Path $exe)) { Write-Host "RAZDA4A XEN build not found: $exe"; exit 2 }
if (-not (Test-Path $gameExe)) { Write-Host "Game executable not found in $Game"; exit 2 }
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'victory.exe is still running; close it first.'; exit 2 }
# A variant runs under the name victory.exe in the same place (the graphics driver keeps its shader
# cache per program name and folder). The published build (victory-base.exe) is put back afterwards.
$variant = $ExeName
$restore = $false
if ($ExeName -ne 'victory.exe') {
    if (-not (Test-Path (Join-Path $rel 'victory-base.exe'))) { Write-Host 'No victory-base.exe to put back afterwards.'; exit 2 }
    Copy-Item $exe (Join-Path $rel 'victory.exe') -Force
    $exe = Join-Path $rel 'victory.exe'
    $restore = $true
}

$root = "$env:LOCALAPPDATA\victory-belobug-amd"
$xenHome = Join-Path $root 'razda-home'
$data = Join-Path $xenHome 'data'
if (-not (Test-Path $data)) {
    New-Item -ItemType Directory -Force $data | Out-Null
    robocopy (Join-Path $root 'data') $data /E /XD temp /NFL /NDL /NJH /NJS /NP | Out-Null
    Write-Host "Saves copied to $data"
}

# The project's switches, from its launcher file: top-level lines and the profile blocks.
$set = [ordered]@{}
$blocks = @{}
$depth = 0; $block = $null
foreach ($line in Get-Content -LiteralPath (Join-Path $repo 'RAZDA4A XEN.bat')) {
    $t = $line.Trim()
    if ($t -match '^if\b.*\($') {
        if ($depth -eq 0 -and $t -match '^if /I "%XEN_PROFILE%"=="(\w+)" \($') { $block = $Matches[1]; $blocks[$block] = [ordered]@{} }
        $depth++; continue
    }
    if ($t -eq ')') { if ($depth -gt 0) { $depth-- }; if ($depth -eq 0) { $block = $null }; continue }
    if ($t -match '^set "(VICTORY_[A-Z0-9_]+)=(.*)"$') {
        if ($depth -eq 0) { $set[$Matches[1]] = $Matches[2] }
        elseif ($block -and $depth -eq 1) { $blocks[$block][$Matches[1]] = $Matches[2] }
    }
}
if ($set.Count -lt 40) { Write-Host "Could not read the project's switches from RAZDA4A XEN.bat ($($set.Count) found)."; exit 2 }
if ($XenProfile -ne 'balanced') {
    if (-not $blocks.ContainsKey($XenProfile)) { Write-Host "Profile $XenProfile is not in RAZDA4A XEN.bat."; exit 2 }
    foreach ($k in $blocks[$XenProfile].Keys) { $set[$k] = $blocks[$XenProfile][$k] }
}
# Ours: where the files are, frame generation as asked, the log on the console stream.
$set.VICTORY_FIDELITYFX_FRAMEGEN = if ($NoFrameGen) { '0' } else { '1' }
$set.VICTORY_GAME_DIR = $Game
$set.VICTORY_CACHE_DIR = Join-Path $xenHome $CacheName
$set.VICTORY_DATA_DIR = $data
$set.VICTORY_FIDELITYFX_DIR = $ffx
$set.VICTORY_LOG = 'info'
$set.Remove('VICTORY_LOG_FILE')
foreach ($k in $More.Keys) { $set[$k] = [string]$More[$k] }
$left = @($set.Keys | Where-Object { $set[$_] -match '%' })
if ($left.Count) { Write-Host "Unresolved values in the project's switches: $($left -join ', ')"; exit 2 }

Get-ChildItem Env: | Where-Object Name -like 'VICTORY_*' | ForEach-Object { Remove-Item "Env:\$($_.Name)" }
foreach ($k in $set.Keys) { Set-Item "Env:\$k" $set[$k] }

$logDir = Join-Path $PSScriptRoot 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kind = if ($Prepare) { 'razda-prepare' } elseif ($Warm) { 'razda-warm' } else { 'razda' }
if ($Tag) { $kind = "$kind-$Tag" }
$log = Join-Path $logDir ("{0}-{1}.log" -f $kind, (Get-Date -Format 'yyyyMMdd-HHmmss'))
$head = (git -C $repo rev-parse --short HEAD 2>$null)
$header = @("# variant $kind started $(Get-Date -Format o)", "# build $Tree $head $variant (release, x86-64-v3) profile $XenProfile","# exe sha256 $((Get-FileHash $exe -Algorithm SHA256).Hash)")
$header += $set.Keys | ForEach-Object { "# $_=$($set[$_])" }
[IO.File]::WriteAllLines($log, $header)

Write-Host "RAZDA4A XEN. Log: $log"
Push-Location $repo
if ($Prepare -or $Warm) {
    $step = if ($Prepare) { "shaders `"$(Join-Path $Game 'shaders.rpf')`"" } else { 'warm --used --jobs 6' }
    cmd /c "`"$exe`" $step >> `"$log`" 2>&1"
    $code = $LASTEXITCODE
}
else {
    # The process may outlive its window (seen with the other builds): this ends it then.
    $shell = Start-Process cmd.exe -ArgumentList "/c `"`"$exe`" run --console series-s `"$gameExe`" --execute >> `"$log`" 2>&1`"" -PassThru -WindowStyle Hidden
    $seen = $false; $gone = 0; $ended = $false; $raised = -not $AboveNormal
    while (-not $shell.HasExited) {
        if ($raised) { Start-Sleep 3 } else { Start-Sleep -Milliseconds 300 }
        $v = Get-Process victory -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $v) { continue }
        if (-not $raised) {
            # Noted in the log after the run (the game holds the log open while it runs).
            try { $v.PriorityClass = 'AboveNormal'; $prio = 'AboveNormal' } catch { $prio = "not raised: $_" }
            Write-Host "Priority: $prio"
            $raised = $true
        }
        if ($v.MainWindowHandle -ne 0) { $seen = $true; $gone = 0 }
        elseif ($seen) { $gone++; if ($gone -ge 4) { Stop-Process -Id $v.Id -Force; $ended = $true; Start-Sleep 5 } }
    }
    $code = if ($ended) { 0 } else { $shell.ExitCode }
    if ($ended) { Start-Sleep 2; [IO.File]::AppendAllText($log, "Window closed by the user; the launcher ended the process.`r`n") }
}
Pop-Location
if ($restore) { Start-Sleep 2; Copy-Item (Join-Path $rel 'victory-base.exe') (Join-Path $rel 'victory.exe') -Force }
if ($prio) { [IO.File]::AppendAllText($log, "Launcher priority: $prio`r`n") }
[IO.File]::AppendAllText($log, "Exit code: $code`r`n")
Write-Host "Ended with code $code."
exit $code
