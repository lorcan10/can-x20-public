# Compares runs on their settled world windows: 1,000+ draws with no pipeline being made. Read-only.
#   powershell -File Compare-Settled.ps1 -Path logs\a.log,logs\b.log [-Minutes 10]
# Per run: launch-to-world time, how long pipelines were still being made, then median frame ms by
# thousand draws (windows), the fitted line frame ms = fixed + per1k x draws/1000 with its value at
# 4,000 and 7,000 draws, preparing / on-GPU / copy-back medians, list cost per call, hitch windows.
# -Minutes N   use only the first N minutes of the settled part (to match runs of different length)
param([Parameter(Mandatory)][string[]]$Path, [double]$Minutes = 0, [double]$HitchMs = 250)
$inv = [Globalization.CultureInfo]::InvariantCulture
$reAnsi = [regex]'\x1b\[[0-9;]*m'
$reFrame = [regex]'^(\S+)\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing: copies ([\d.]+) ms.*?; ([\d.]+) on the GPU; ([\d.]+) copying back.*?(\d+) draws/frame, dropped (\d+) without a host pipeline \((\d+) being made\)'
$reThin = [regex]'^(\S+)\s+INFO victory_gpu::list::thin: list calls translated by threads of ours per frame \(VICTORY_THIN\): (\d+) in ([\d.]+) ms'
function Med($v) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) / 2)], 1) } }
function T([string]$s) { [datetime]::Parse($s, $inv, 'AdjustToUniversal') }
$bands = @(); $rows = foreach ($file in $Path) {
    $full = (Resolve-Path $file).Path
    $tmp = Join-Path $env:TEMP ('set-' + [IO.Path]::GetFileName($full)); Copy-Item $full $tmp -Force
    $f = New-Object System.Collections.Generic.List[object]; $thin = New-Object System.Collections.Generic.List[object]; $build = ''; $start = $null
    foreach ($raw in [IO.File]::ReadLines($tmp)) {
        if ($raw.StartsWith('# build ')) { $build = $raw.Substring(8); continue }
        if ($raw.StartsWith('# variant ') -and $raw -match 'started (\S+)') { $start = [datetime]::Parse($Matches[1], $inv, 'AdjustToUniversal'); continue }
        $l = $reAnsi.Replace($raw, '')
        $m = $reFrame.Match($l)
        if ($m.Success) { $g = $m.Groups; $f.Add([pscustomobject]@{ t = T $g[1].Value; ms = [double]::Parse($g[3].Value, $inv); prep = [double]::Parse($g[4].Value, $inv); gpu = [double]::Parse($g[6].Value, $inv); back = [double]::Parse($g[7].Value, $inv); draws = [int]$g[8].Value; dropped = [int]$g[9].Value; making = [int]$g[10].Value }); continue }
        $m = $reThin.Match($l)
        if ($m.Success -and [int]$m.Groups[2].Value -ge 15000) { $thin.Add([pscustomobject]@{ t = T $m.Groups[1].Value; us = 1000.0 * [double]::Parse($m.Groups[3].Value, $inv) / [int]$m.Groups[2].Value }) }
    }
    Remove-Item $tmp -Force
    $name = (Split-Path $full -Leaf) -replace '\.log$', ''
    $world = @($f | Where-Object draws -ge 1000)
    if (-not $world.Count) { [pscustomobject]@{ run = $name; note = 'no world windows' }; continue }
    $set = @($world | Where-Object making -eq 0)
    if (-not $set.Count) { [pscustomobject]@{ run = $name; note = 'pipelines were being made throughout' }; continue }
    $s0 = $set[0].t
    if ($Minutes -gt 0) { $set = @($set | Where-Object { ($_.t - $s0).TotalMinutes -le $Minutes }) }
    $fit = @($set | Where-Object { $_.draws -ge 1500 -and $_.draws -le 9000 -and $_.ms -lt $HitchMs })
    $a = $null; $b = $null
    if ($fit.Count -ge 8) {
        $n = $fit.Count; $sx = ($fit | ForEach-Object { $_.draws / 1000.0 } | Measure-Object -Sum).Sum; $sy = ($fit | Measure-Object ms -Sum).Sum
        $sxx = ($fit | ForEach-Object { [math]::Pow($_.draws / 1000.0, 2) } | Measure-Object -Sum).Sum; $sxy = ($fit | ForEach-Object { ($_.draws / 1000.0) * $_.ms } | Measure-Object -Sum).Sum
        $den = $n * $sxx - $sx * $sx; if ($den -ne 0) { $b = ($n * $sxy - $sx * $sy) / $den; $a = ($sy - $b * $sx) / $n }
    }
    foreach ($k in 1..8) { $z = @($set | Where-Object { [math]::Floor($_.draws / 1000) -eq $k -and $_.ms -lt $HitchMs }); if ($z.Count) { $bands += [pscustomobject]@{ run = $name; band = "$k-$($k + 1)k"; cell = "$(Med $z.ms) ($($z.Count))" } } }
    $us = @($thin | Where-Object { $_.t -ge $s0 -and $_.t -le $set[-1].t } | ForEach-Object us)
    [pscustomobject]@{
        run = $name; build = ($build -replace '\s*\(.*$', '')
        'to world s' = $(if ($start) { [int]($world[0].t - $start.ToUniversalTime()).TotalSeconds })
        'making s' = [int]($s0 - $world[0].t).TotalSeconds
        'settled min' = [math]::Round(($set[-1].t - $s0).TotalMinutes, 1); n = $set.Count
        ms = Med $fit.ms; draws = Med $fit.draws
        '@4k' = $(if ($null -ne $a) { [math]::Round($a + 4 * $b, 1) }); '@7k' = $(if ($null -ne $a) { [math]::Round($a + 7 * $b, 1) })
        prep = Med $fit.prep; gpu = Med $fit.gpu; back = Med $fit.back; 'us/call' = Med $us
        hitch = "$(@($set | Where-Object ms -ge $HitchMs).Count) of $($set.Count)"; dropped = Med $set.dropped
    }
}
$rows = @($rows)
$rows | Select-Object run, build, 'to world s', 'making s', 'settled min', n, ms, draws, '@4k', '@7k' | Format-Table -AutoSize | Out-String -Width 230
$rows | Select-Object run, prep, gpu, back, 'us/call', hitch, dropped | Format-Table -AutoSize | Out-String -Width 230
if ($bands.Count) {
    $bands | Group-Object band | Sort-Object Name | ForEach-Object { $o = [ordered]@{ draws = $_.Name }; foreach ($r in $_.Group) { $o[$r.run] = $r.cell }; [pscustomobject]$o } | Format-Table -AutoSize | Out-String -Width 230
}
