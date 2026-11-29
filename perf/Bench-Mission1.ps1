# Scores the fixed opening of a new game (mission 1) from a VIctory log. Read-only.
#   powershell -File Bench-Mission1.ps1 -Path logs\a.log,logs\b.log
# The log is cut into blocks at loading screens (windows under 50 draws per frame):
#   block 0  the opening cutscene (short)
#   block 1  first playable stretch, an in-engine cutscene, second playable stretch   <- the benchmark
#   block 2+ free roam (not repeatable)
# For block 1 it prints, per run:
#   steady    median frame ms after the first 45 s (which is still loading)
#   tail      median frame ms of the last 70 s (the second playable stretch: the steadiest part)
#   spread    tail's 25th-75th percentile range, as a guide to noise
#   prep, us/call, draws: medians over the steady part
param([Parameter(Mandatory)][string[]]$Path, [int]$Block = -1, [switch]$Detail)
$inv = [Globalization.CultureInfo]::InvariantCulture
$reAnsi = [regex]'\x1b\[[0-9;]*m'
$reFrame = [regex]'^(\S+)\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?(\d+) draws/frame'
$reThin = [regex]'^(\S+)\s+INFO victory_gpu::list::thin: list calls translated by threads of ours per frame \(VICTORY_THIN\): (\d+) in ([\d.]+) ms'
function Q($v, [double]$p) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) * $p)], 1) } }
function T([string]$s) { [datetime]::Parse($s, $inv, 'AdjustToUniversal') }
$out = foreach ($file in $Path) {
    $full = (Resolve-Path $file).Path
    $tmp = Join-Path $env:TEMP ("bench-" + [IO.Path]::GetFileName($full)); Copy-Item $full $tmp -Force
    $frames = New-Object System.Collections.Generic.List[object]; $thin = New-Object System.Collections.Generic.List[object]; $build = ''
    foreach ($raw in [IO.File]::ReadLines($tmp)) {
        if ($raw.StartsWith('# build ')) { $build = $raw.Substring(8) -replace '^victory-?|\.exe$', ''; continue }
        $l = $reAnsi.Replace($raw, '')
        $m = $reFrame.Match($l)
        if ($m.Success) { $frames.Add([pscustomobject]@{ t = T $m.Groups[1].Value; ms = [double]::Parse($m.Groups[3].Value, $inv); prep = [double]::Parse($m.Groups[4].Value, $inv); draws = [int]$m.Groups[5].Value }); continue }
        $m = $reThin.Match($l)
        if ($m.Success -and [int]$m.Groups[2].Value -ge 5000) { $thin.Add([pscustomobject]@{ t = T $m.Groups[1].Value; us = 1000.0 * [double]::Parse($m.Groups[3].Value, $inv) / [int]$m.Groups[2].Value }) }
    }
    Remove-Item $tmp -Force
    # Blocks of world windows between loading screens.
    $blocks = New-Object System.Collections.Generic.List[object]; $cur = $null
    foreach ($f in $frames) {
        if ($f.draws -lt 50) { if ($cur) { $blocks.Add($cur); $cur = $null }; continue }
        if (-not $cur) { $cur = New-Object System.Collections.Generic.List[object] }
        $cur.Add($f)
    }
    if ($cur) { $blocks.Add($cur) }
    $name = (Split-Path $full -Leaf) -replace '^6700xt-|\.log$', ''
    # -Block -1 (the default): the first block of three minutes or more that follows a block of
    # under a minute (the opening cutscene). A run that began in another save has blocks before it.
    $pick = $Block
    if ($pick -lt 0) {
        for ($i = 1; $i -lt $blocks.Count; $i++) {
            $len = ($blocks[$i][$blocks[$i].Count - 1].t - $blocks[$i][0].t).TotalSeconds
            $before = ($blocks[$i - 1][$blocks[$i - 1].Count - 1].t - $blocks[$i - 1][0].t).TotalSeconds
            if ($len -ge 180 -and $before -lt 60) { $pick = $i; break }
        }
    }
    # No loading-screen window was logged between the opening cutscene and the first playable
    # stretch (the log has one frame line every ~5 s): block 0 holds both. Use it, 40 s in.
    $skip = 45
    if ($pick -lt 0 -and $blocks.Count -gt 0 -and ($blocks[0][$blocks[0].Count - 1].t - $blocks[0][0].t).TotalSeconds -ge 180) { $pick = 0; $skip = 85 }
    if ($pick -lt 0 -or $blocks.Count -le $pick) { [pscustomobject]@{ run = $name; build = $build; note = "mission block not found in $($blocks.Count) block(s); try -Block N" }; continue }
    $b = $blocks[$pick]
    $t0 = $b[0].t; $t1 = $b[$b.Count - 1].t
    $steady = @($b | Where-Object { ($_.t - $t0).TotalSeconds -ge $skip })
    $tail = @($b | Where-Object { ($t1 - $_.t).TotalSeconds -le 70 })
    $us = @($thin | Where-Object { $_.t -ge $t0.AddSeconds(45) -and $_.t -le $t1 } | ForEach-Object us)
    if ($Detail) { "== $name block $pick";$b | ForEach-Object { "{0:HH:mm:ss} {1,7} ms prep {2,6} {3,5} draws" -f $_.t, $_.ms, $_.prep, $_.draws } }
    [pscustomobject]@{
        run = $name; build = $build; block = "$pick of $($blocks.Count)"
        from = $t0.ToString('HH:mm:ss'); secs = [int]($t1 - $t0).TotalSeconds; n = $steady.Count
        # heavy / light: medians at fixed scene weights (first and second playable stretch). Use these
        # for verdicts: "steady" shifts with how long the player spends in each stretch.
        heavy = "$(Q @($steady | Where-Object { $_.draws -ge 5000 -and $_.draws -lt 6500 }).ms 0.5) ($(@($steady | Where-Object { $_.draws -ge 5000 -and $_.draws -lt 6500 }).Count))"
        light = "$(Q @($steady | Where-Object { $_.draws -ge 2400 -and $_.draws -lt 3300 }).ms 0.5) ($(@($steady | Where-Object { $_.draws -ge 2400 -and $_.draws -lt 3300 }).Count))"
        steady = Q $steady.ms 0.5; tail = Q $tail.ms 0.5; spread = "$(Q $tail.ms 0.25)-$(Q $tail.ms 0.75)"
        prep = Q $steady.prep 0.5; 'tail prep' = Q $tail.prep 0.5; 'us/call' = Q $us 0.5; draws = Q $steady.draws 0.5; 'tail draws' = Q $tail.draws 0.5
    }
}
$out | Format-Table -AutoSize | Out-String -Width 220
