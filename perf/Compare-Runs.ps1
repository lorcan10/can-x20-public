# One-line-per-run comparison of VIctory logs. Read-only.
#   powershell -File Compare-Runs.ps1 -Path logs\a.log,logs\b.log [-Minutes 10] [-Bands]
# For each run, from windows of 1,500-9,000 draws per frame that are not hitches:
#   fixed, per1k : least-squares line  frame ms = fixed + per1k * draws/1000
#   @4k, @7k     : that line's frame time at 4,000 and 7,000 draws (compare these between runs)
#   us/call      : median cost of one list call, summed over the list threads (needs list::thin=info)
#   hitch%       : share of windows of 250 ms or more (of all windows with 50+ draws)
#   p99, low1%   : from per-frame present lines if the log has them (victory_gpu::frame=debug):
#                  99th-percentile frame ms and the frame rate of the slowest 1 % of frames
# -Minutes N   use only the first N minutes after the first heavy window (to match shorter runs)
# -Bands       also print median frame ms by thousand draws
param(
    [Parameter(Mandatory)][string[]]$Path,
    [double]$Minutes = 0,
    [switch]$Bands,
    [double]$HitchMs = 250
)
$inv = [Globalization.CultureInfo]::InvariantCulture
$reAnsi = [regex]'\x1b\[[0-9;]*m'
$reFrame = [regex]'^(\S+)\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?(\d+) draws/frame, dropped (\d+)'
$reThin = [regex]'^(\S+)\s+INFO victory_gpu::list::thin: list calls translated by threads of ours per frame \(VICTORY_THIN\): (\d+) in ([\d.]+) ms'
$rePresent = [regex]'^(\S+)\s+DEBUG victory_gpu::frame: .*present'
function Q($v, [double]$p) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) * $p)], 1) } }
function T([string]$s) { [datetime]::Parse($s, $inv, 'AdjustToUniversal') }

$bandRows = @()
$out = foreach ($file in $Path) {
    $full = (Resolve-Path $file).Path
    $tmp = Join-Path $env:TEMP ("cmp-" + [IO.Path]::GetFileName($full))
    Copy-Item $full $tmp -Force          # a running game keeps its log open
    $frames = New-Object System.Collections.Generic.List[object]
    $thin = New-Object System.Collections.Generic.List[object]
    $presents = New-Object System.Collections.Generic.List[datetime]
    $build = ''; $sha = ''
    foreach ($raw in [IO.File]::ReadLines($tmp)) {
        if ($raw.StartsWith('# build ')) { $build = $raw.Substring(8); continue }
        if ($raw.StartsWith('# exe sha256 ')) { $sha = $raw.Substring(13, 8); continue }
        $l = $reAnsi.Replace($raw, '')
        $m = $reFrame.Match($l)
        if ($m.Success) { $frames.Add([pscustomobject]@{ t = T $m.Groups[1].Value; ms = [double]::Parse($m.Groups[3].Value, $inv); prep = [double]::Parse($m.Groups[4].Value, $inv); draws = [int]$m.Groups[5].Value }); continue }
        $m = $reThin.Match($l)
        if ($m.Success) { $thin.Add([pscustomobject]@{ t = T $m.Groups[1].Value; calls = [int]$m.Groups[2].Value; ms = [double]::Parse($m.Groups[3].Value, $inv) }); continue }
        $m = $rePresent.Match($l)
        if ($m.Success) { $presents.Add((T $m.Groups[1].Value)) }
    }
    Remove-Item $tmp -Force
    $world = @($frames | Where-Object { $_.draws -ge 1000 })
    if ($world.Count -eq 0) { [pscustomobject]@{ run = (Split-Path $full -Leaf); build = $build; note = 'no world windows' }; continue }
    $t0 = $world[0].t
    $t1 = if ($Minutes -gt 0) { $t0.AddMinutes($Minutes) } else { $world[-1].t }
    $all = @($frames | Where-Object { $_.t -ge $t0 -and $_.t -le $t1 -and $_.draws -ge 50 })
    $fit = @($all | Where-Object { $_.draws -ge 1500 -and $_.draws -le 9000 -and $_.ms -lt $HitchMs })
    $a = $null; $b = $null
    if ($fit.Count -ge 8) {
        $n = $fit.Count
        $sx = ($fit | ForEach-Object { $_.draws / 1000.0 } | Measure-Object -Sum).Sum
        $sy = ($fit | Measure-Object ms -Sum).Sum
        $sxx = ($fit | ForEach-Object { ($_.draws / 1000.0) * ($_.draws / 1000.0) } | Measure-Object -Sum).Sum
        $sxy = ($fit | ForEach-Object { ($_.draws / 1000.0) * $_.ms } | Measure-Object -Sum).Sum
        $den = $n * $sxx - $sx * $sx
        if ($den -ne 0) { $b = ($n * $sxy - $sx * $sy) / $den; $a = ($sy - $b * $sx) / $n }
    }
    $calls = @($thin | Where-Object { $_.t -ge $t0 -and $_.t -le $t1 -and $_.calls -ge 15000 })
    $us = if ($calls.Count) { Q ($calls | ForEach-Object { 1000.0 * $_.ms / $_.calls }) 0.5 }
    $p99 = $null; $low = $null
    $pr = @($presents | Where-Object { $_ -ge $t0 -and $_ -le $t1 })
    if ($pr.Count -gt 200) {
        $d = for ($i = 1; $i -lt $pr.Count; $i++) { ($pr[$i] - $pr[$i - 1]).TotalMilliseconds }
        $s = @($d | Sort-Object)
        $p99 = [math]::Round($s[[int](($s.Count - 1) * 0.99)], 0)
        $tail = @($s | Select-Object -Last ([math]::Max(1, [int]($s.Count / 100))))
        $low = [math]::Round(1000.0 / (($tail | Measure-Object -Average).Average), 1)
    }
    if ($Bands) {
        foreach ($k in 1..9) {
            $z = @($all | Where-Object { [math]::Floor($_.draws / 1000) -eq $k -and $_.ms -lt $HitchMs })
            if ($z.Count) { $bandRows += [pscustomobject]@{ run = (Split-Path $full -Leaf) -replace '^6700xt-|\.log$', ''; band = "$k-$($k+1)k"; n = $z.Count; ms = Q $z.ms 0.5; prep = Q $z.prep 0.5 } }
        }
    }
    [pscustomobject]@{
        run      = (Split-Path $full -Leaf) -replace '^6700xt-|\.log$', ''
        build    = ($build -replace '^victory-?|\.exe$', '') + ' ' + $sha
        min      = [math]::Round(($t1 - $t0).TotalMinutes, 1)
        n        = $fit.Count
        draws    = Q $fit.draws 0.5
        fixed    = $(if ($null -ne $a) { [math]::Round($a, 1) })
        per1k    = $(if ($null -ne $b) { [math]::Round($b, 1) })
        '@4k'    = $(if ($null -ne $a) { [math]::Round($a + 4 * $b, 1) })
        '@7k'    = $(if ($null -ne $a) { [math]::Round($a + 7 * $b, 1) })
        prep     = Q $fit.prep 0.5
        'us/call' = $us
        'hitch%' = $(if ($all.Count) { [math]::Round(100.0 * @($all | Where-Object { $_.ms -ge $HitchMs }).Count / $all.Count, 1) })
        p99      = $p99
        'low1%'  = $low
    }
}
$out = @($out)
$out | Select-Object run, build, min, n, draws, fixed, per1k, '@4k', '@7k', prep | Format-Table -AutoSize | Out-String -Width 200
$out | Select-Object run, 'us/call', 'hitch%', p99, 'low1%' | Format-Table -AutoSize | Out-String -Width 200
if ($Bands -and $bandRows.Count) {
    $bandRows | Group-Object band | ForEach-Object {
        $o = [ordered]@{ draws = $_.Name }
        foreach ($r in $_.Group) { $o[$r.run] = "$($r.ms) ($($r.n))" }
        [pscustomobject]$o
    } | Format-Table -AutoSize | Out-String -Width 220
}
