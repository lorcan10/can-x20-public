# Reads victory-rhi (and RAZDA4A) logs for the layer-1 comparison. Read-only.
#   powershell -File Read-RhiLog.ps1 -Path logs\a.log,logs\b.log
# Per log: world reached (first frame line with 1,000+ draws), ERROR / exception / device-removed lines,
# median ms and draws over the first 16 world windows, over settled windows (1,000+ draws, no pipeline being made),
# preparing and on-GPU medians, and for victory-rhi the layer-1 line (heap sync ms, notifications, check counts).
param([Parameter(Mandatory)][string[]]$Path)
$inv = [Globalization.CultureInfo]::InvariantCulture
$reAnsi = [regex]'\x1b\[[0-9;]*m'
$reFrame = [regex]'^(\S+)\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing: copies ([\d.]+) ms.*?; ([\d.]+) on the GPU; ([\d.]+) copying back.*?(\d+) draws/frame, dropped (\d+) without a host pipeline \((\d+) being made\)'
$reL1 = [regex]'layer 1, descriptors \(VICTORY_LAYER_DESCRIPTORS=(\w+)\): per frame (\d+) notifications \((\d+) outside the watched heaps\), (\d+) records synced from them; (\d+) heap pages not write-watched.*?; heap sync ([\d.]+) ms a frame'
$reChk = [regex]'descriptor part, changes the watch found per frame: ([\d.]+) notified, ([\d.]+) written by a device method only, ([\d.]+) UNNOTIFIED \(since the start: (\d+) device-only, (\d+) unnotified\)'
$reSync = [regex]'^(\S+)\s+INFO victory_gpu::descriptor.*?heap'
function Med($v) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) / 2)], 1) } else { '-' } }
foreach ($file in $Path) {
    $full = (Resolve-Path $file).Path
    $tmp = Join-Path $env:TEMP ('rhi-' + [IO.Path]::GetFileName($full)); Copy-Item $full $tmp -Force
    $f = New-Object System.Collections.Generic.List[object]; $bad = New-Object System.Collections.Generic.List[string]
    $l1 = New-Object System.Collections.Generic.List[object]; $lastChk = $null; $notes = New-Object System.Collections.Generic.List[string]
    $start = $null; $firstLine = $null
    foreach ($raw in [IO.File]::ReadLines($tmp)) {
        if ($raw.StartsWith('# variant ') -and $raw -match 'started (\S+)') { $start = [datetime]::Parse($Matches[1], $inv, 'AdjustToUniversal'); continue }
        $l = $reAnsi.Replace($raw, '')
        $m = $reFrame.Match($l)
        if ($m.Success) { $g = $m.Groups; $f.Add([pscustomobject]@{ t = [datetime]::Parse($g[1].Value, $inv, 'AdjustToUniversal'); ms = [double]::Parse($g[3].Value, $inv); prep = [double]::Parse($g[4].Value, $inv); gpu = [double]::Parse($g[6].Value, $inv); draws = [int]$g[8].Value; making = [int]$g[10].Value }); continue }
        $m = $reL1.Match($l)
        if ($m.Success) {
            $o = [pscustomobject]@{ n = [int]$m.Groups[2].Value; synced = [int]$m.Groups[4].Value; pages = [int]$m.Groups[5].Value; sync = [double]::Parse($m.Groups[6].Value, $inv); esc = $null }
            $c = $reChk.Match($l); if ($c.Success) { $o.esc = [double]::Parse($c.Groups[3].Value, $inv); $lastChk = $c }
            $l1.Add($o); continue
        }
        if ($l -match 'ERROR|exception|device removed|DEVICE_REMOVED|0x887A000|panicked|not installed') { if ($bad.Count -lt 12) { $bad.Add($l.Substring(0, [math]::Min(400, $l.Length))) } }
        if ($l -match 'layer 1 \(descriptors\)|layer 1: the main heap|layer 1 check: record changed' -and $notes.Count -lt 6) { $notes.Add($l.Substring(0, [math]::Min(300, $l.Length))) }
        if ($l -match '^Exit code|^Closed by the launcher|^Window closed') { $notes.Add($l) }
    }
    Remove-Item $tmp -Force
    $world = @($f | Where-Object draws -ge 1000)
    "== $(Split-Path $full -Leaf)"
    if ($world.Count) {
        $w0 = $world[0].t; $span = ($f[-1].t - $w0).TotalSeconds
        $settled = @($world | Where-Object making -eq 0)
        $first16 = @($world | Select-Object -First 16)
        "world at {0:HH:mm:ss}{1}; {2} world windows over {3:N0} s after it" -f $w0, $(if ($start) { " ({0:N0} s after start)" -f ($w0 - $start).TotalSeconds } else { '' }), $world.Count, $span
        "first 16 world windows: median {0} ms, {1} draws" -f (Med $first16.ms), (Med $first16.draws)
        $early = @($settled | Where-Object { ($_.t - $w0).TotalSeconds -le 180 })
        "settled windows in the first 180 s of the world: {0}; median {1} ms, {2} draws, preparing {3}" -f $early.Count, (Med $early.ms), (Med $early.draws), (Med $early.prep)
        "settled windows: {0}; median {1} ms, {2} draws, preparing {3}, on the GPU {4}; windows 250 ms+: {5}" -f $settled.Count, (Med $settled.ms), (Med $settled.draws), (Med $settled.prep), (Med $settled.gpu), @($world | Where-Object ms -ge 250).Count
    } else { "no world windows ($($f.Count) frame lines)" }
    if ($l1.Count) {
        $wl = @($l1 | Select-Object -Last ([math]::Min(30, $l1.Count)))
        "layer 1 lines: {0}; last 30: median heap sync {1} ms a frame, {2} notifications, {3} records synced, {4} pages unwatched" -f $l1.Count, (Med $wl.sync), (Med $wl.n), (Med $wl.synced), (Med $wl.pages)
        if ($lastChk) { "check, last line: {0} notified, {1} device-only, {2} UNNOTIFIED per frame; since the start {3} device-only, {4} unnotified" -f $lastChk.Groups[1].Value, $lastChk.Groups[2].Value, $lastChk.Groups[3].Value, $lastChk.Groups[4].Value, $lastChk.Groups[5].Value }
    }
    $notes | ForEach-Object { "note: $_" }
    if ($bad.Count) { $bad | ForEach-Object { "flag: $_" } } else { 'flag: none' }
}
