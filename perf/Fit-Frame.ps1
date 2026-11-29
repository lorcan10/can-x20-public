# Asks one log what the frame time goes with: draws, submissions a frame, depth-twin copies a frame,
# minutes into the session. Read-only. Settled world windows only (1,500-9,000 draws, no pipeline being
# made, under 250 ms). Each line is a least-squares fit: what is left unexplained (rms), then ms per unit
# of each thing with its standard error in brackets.
#   powershell -File Fit-Frame.ps1 -Path logs\a.log
#   d = thousand draws, s = submissions a frame, tw = twin copies a frame (both ways), min = minutes of
#   settled play, alive = depth twins alive
param([Parameter(Mandatory)][string]$Path)
$inv = [Globalization.CultureInfo]::InvariantCulture
$reA = [regex]'\x1b\[[0-9;]*m'
$reF = [regex]'^(\S+)\s+INFO victory_gpu::host: [\d.]+ fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?; ([\d.]+) copying back.*?(\d+) draws/frame, dropped \d+ without a host pipeline \((\d+) being made\).*?passes ([\d.]+) ms.*?depth twins: (\d+) alive.*?twin copies per frame: ([\d.]+) into depth textures, ([\d.]+) into twins'
$reQ = [regex]'^(\S+)\s+INFO victory_gpu::queue::behind: .*?: ([\d.]+) in [\d.]+ presents'
$F = New-Object System.Collections.Generic.List[object]; $Q = New-Object System.Collections.Generic.List[object]
foreach ($raw in [IO.File]::ReadLines((Resolve-Path $Path).Path)) {
    if ($raw.IndexOf('ms/frame') -ge 0) {
        $m = $reF.Match($reA.Replace($raw, ''))
        if ($m.Success) {
            $g = $m.Groups
            $F.Add([pscustomobject]@{ t = [datetime]::Parse($g[1].Value, $inv, 'AdjustToUniversal'); ms = [double]::Parse($g[2].Value, $inv); prep = [double]::Parse($g[3].Value, $inv); back = [double]::Parse($g[4].Value, $inv); d = [int]$g[5].Value / 1000.0; making = [int]$g[6].Value; heap = [double]::Parse($g[7].Value, $inv); alive = [int]$g[8].Value; tw = [double]::Parse($g[9].Value, $inv) + [double]::Parse($g[10].Value, $inv) })
        }
    }
    elseif ($raw.IndexOf('queue::behind') -ge 0) {
        $m = $reQ.Match($reA.Replace($raw, ''))
        if ($m.Success) { $Q.Add([pscustomobject]@{ t = [datetime]::Parse($m.Groups[1].Value, $inv, 'AdjustToUniversal'); s = [double]::Parse($m.Groups[2].Value, $inv) }) }
    }
}
$set = @($F | Where-Object { $_.d -ge 1.0 -and $_.making -eq 0 })
if (-not $set.Count) { Write-Host 'No settled world windows.'; exit 1 }
$s0 = $set[0].t
$qi = 0
$rows = @(foreach ($f in $set) {
        while ($qi -lt $Q.Count -and $Q[$qi].t -le $f.t.AddSeconds(-6)) { $qi++ }
        $j = $qi; $ss = 0.0; $n = 0
        while ($j -lt $Q.Count -and $Q[$j].t -le $f.t) { $ss += $Q[$j].s; $n++; $j++ }
        if ($n -and $f.ms -lt 250 -and $f.d -ge 1.5 -and $f.d -le 9) {
            [pscustomobject]@{ min = ($f.t - $s0).TotalMinutes; ms = $f.ms; d = $f.d; s = $ss / $n; tw = $f.tw; alive = $f.alive; prep = $f.prep; back = $f.back; heap = $f.heap }
        }
    })
function Med($v) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) / 2)], 1) } }
function Fit($rows, [string[]]$vars) {
    $p = $vars.Count + 1; $n = $rows.Count; $w = 2 * $p
    $X = New-Object 'double[]' ($p * $w); $xty = New-Object 'double[]' $p
    foreach ($r in $rows) {
        $v = @(1.0) + @($vars | ForEach-Object { [double]$r.$_ })
        for ($i = 0; $i -lt $p; $i++) { $xty[$i] += $v[$i] * $r.ms; for ($j = 0; $j -lt $p; $j++) { $X[$i * $w + $j] += $v[$i] * $v[$j] } }
    }
    for ($i = 0; $i -lt $p; $i++) { $X[$i * $w + $p + $i] = 1.0 }
    for ($i = 0; $i -lt $p; $i++) {
        $piv = $X[$i * $w + $i]
        for ($j = 0; $j -lt $w; $j++) { $X[$i * $w + $j] /= $piv }
        for ($k = 0; $k -lt $p; $k++) {
            if ($k -eq $i) { continue }
            $fct = $X[$k * $w + $i]
            if ($fct -ne 0) { for ($j = 0; $j -lt $w; $j++) { $X[$k * $w + $j] -= $fct * $X[$i * $w + $j] } }
        }
    }
    $beta = New-Object 'double[]' $p
    for ($i = 0; $i -lt $p; $i++) { for ($j = 0; $j -lt $p; $j++) { $beta[$i] += $X[$i * $w + $p + $j] * $xty[$j] } }
    $sse = 0.0
    foreach ($r in $rows) {
        $v = @(1.0) + @($vars | ForEach-Object { [double]$r.$_ })
        $pred = 0.0; for ($i = 0; $i -lt $p; $i++) { $pred += $beta[$i] * $v[$i] }
        $sse += [math]::Pow($r.ms - $pred, 2)
    }
    $s2 = $sse / ($n - $p)
    $out = 'rms {0,5:N1} | const {1,6:N1}' -f [math]::Sqrt($sse / $n), $beta[0]
    for ($i = 1; $i -lt $p; $i++) {
        $var = $X[$i * $w + $p + $i]
        $se = [math]::Sqrt($s2 * $var)
        $out += ' | {0} {1:N2} ({2:N2})' -f $vars[$i - 1], $beta[$i], $se
    }
    $out
}
"windows: $($rows.Count), settled from $($s0.ToLocalTime().ToString('HH:mm:ss'))"
Fit $rows @('d')
Fit $rows @('d', 'min')
Fit $rows @('d', 's')
Fit $rows @('d', 'tw')
Fit $rows @('d', 's', 'tw')
Fit $rows @('d', 's', 'tw', 'min')
Fit $rows @('d', 's', 'tw', 'alive')
''
'By 5-minute block (medians):'
$last = [int][math]::Floor(($rows | Measure-Object min -Maximum).Maximum / 5)
0..$last | ForEach-Object {
    $k = $_; $b = @($rows | Where-Object { [math]::Floor($_.min / 5) -eq $k })
    if ($b.Count) { [pscustomobject]@{ block = "$($k * 5)-$($k * 5 + 5)"; n = $b.Count; ms = Med $b.ms; draws = [int](1000 * (Med $b.d)); subs = Med $b.s; 'twin copies' = Med $b.tw; 'twins alive' = Med $b.alive; heap = Med $b.heap; back = Med $b.back; prep = Med $b.prep } }
} | Format-Table -AutoSize | Out-String -Width 200
'Frame time by twin copies a frame, 4,000-7,000 draws:'
$rows | Where-Object { $_.d -ge 4 -and $_.d -lt 7 } | Group-Object { if ($_.tw -lt 4.5) { 'a  up to 4.5' } elseif ($_.tw -lt 8) { 'b  4.5-8' } elseif ($_.tw -lt 14) { 'c  8-14' } else { 'd  14 and more' } } | Sort-Object Name | ForEach-Object {
    '{0}: {1} windows, median {2:N1} ms, draws {3:N0}, submissions {4:N1}, minutes {5:N0}-{6:N0}' -f $_.Name, $_.Count, (Med $_.Group.ms), (1000 * ($_.Group | Measure-Object d -Average).Average), ($_.Group | Measure-Object s -Average).Average, ($_.Group | Measure-Object min -Minimum).Minimum, ($_.Group | Measure-Object min -Maximum).Maximum
}
