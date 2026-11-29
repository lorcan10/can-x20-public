# Read-only: splits the "preparing" time of heavy windows into the stages the runtime reports.
# Usage: powershell -File Parse-Breakdown.ps1 -Path <log> [-MinDraws 3000] [-MaxDraws 4200]
# Detail lines are printed just before the frame line of the same report; they are paired by order.
param(
    [Parameter(Mandatory = $true)][string[]]$Path,
    [int]$MinDraws = 3000,
    [int]$MaxDraws = 4200
)
$inv = [Globalization.CultureInfo]::InvariantCulture
function Num([string]$s) { [double]::Parse($s, $inv) }
function Pct($values, [double]$p) {
    $a = @($values | Where-Object { $null -ne $_ } | Sort-Object)
    if ($a.Count -eq 0) { return $null }
    $i = [math]::Max(0, [math]::Ceiling($p * $a.Count) - 1)
    [math]::Round($a[$i], 1)
}
$reAnsi = [regex]'\x1b\[[0-9;]*m'
$reFrame = [regex]'([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing: copies ([\d.]+) ms ([\d.]+) MB, textures ([\d.]+) ms ([\d.]+) MB; ([\d.]+) on the GPU; ([\d.]+) copying back ([\d.]+) MB\), (\d+) draws/frame, dropped (\d+) without a host pipeline \((\d+) being made\) and (\d+) indirect(?:; heap buffers ([\d.]+) passes ([\d.]+) ms)?'
$reMap = [regex]"changes of title memory's mapping per frame: (\d+), ([\d.]+) ms of them waiting for reads in place, ([\d.]+) ms under way"
$reTex = [regex]'texture refreshes per frame, all threads: ([\d.]+) ms, of them ([\d.]+) ms waiting.*?, ([\d.]+) ms asking the write watch'
$reHeap = [regex]'pass over the heap per frame.*?: ([\d.]+) ms in its\s+pass over textures picked by index; (\d+) buffer slots'
$reRelay = [regex]'the relay per frame.*?: ([\d.]+) flights landed in ([\d.]+) landings.*?waited ([\d.]+) ms for the card with nothing to land.*?was ([\d.]+) ms landing in all'
$reAhead = [regex]'submissions sent ahead per frame: ([\d.]+) in ([\d.]+) settles.*?, ([\d.]+) ms waiting for the card in them'
$reClock = [regex]"nothing of ours queued ([\d.]+) ms \(the card about (\d+)% busy by this count\), ([\d.]+) ms of that while the submitting thread was working"
$reHost = [regex]'per frame: ([\d.]+) MB sent up in (\d+) ranges, (\d+) pieces compared'
$reHash = [regex]'(\d+) hash passes over (\d+) pieces.*?(\d+) compare passes'

foreach ($file in $Path) {
    $rows = New-Object System.Collections.Generic.List[object]
    $cur = @{}
    foreach ($raw in [IO.File]::ReadLines((Resolve-Path $file))) {
        $l = $reAnsi.Replace($raw, '')
        if ($l -notmatch 'victory_gpu::host') { continue }
        $m = $reMap.Match($l);   if ($m.Success) { $cur.map_n = Num $m.Groups[1].Value; $cur.map_ms = Num $m.Groups[3].Value; continue }
        $m = $reTex.Match($l);   if ($m.Success) { $cur.texref_ms = Num $m.Groups[1].Value; $cur.texwatch_ms = Num $m.Groups[3].Value; continue }
        $m = $reHeap.Match($l);  if ($m.Success) { $cur.heaptex_ms = Num $m.Groups[1].Value; $cur.heap_slots = Num $m.Groups[2].Value; continue }
        $m = $reRelay.Match($l); if ($m.Success) { $cur.flights = Num $m.Groups[1].Value; $cur.relay_idle = Num $m.Groups[3].Value; $cur.relay_land = Num $m.Groups[4].Value; continue }
        $m = $reAhead.Match($l); if ($m.Success) { $cur.subs = Num $m.Groups[1].Value; $cur.settle_wait = Num $m.Groups[3].Value; continue }
        $m = $reClock.Match($l); if ($m.Success) { $cur.card_idle = Num $m.Groups[1].Value; $cur.card_busy = Num $m.Groups[2].Value; $cur.idle_behind = Num $m.Groups[3].Value; continue }
        $m = $reHost.Match($l);  if ($m.Success) { $cur.up_mb = Num $m.Groups[1].Value; $cur.up_ranges = Num $m.Groups[2].Value; $cur.cmp_pieces = Num $m.Groups[3].Value; continue }
        $m = $reHash.Match($l);  if ($m.Success) { $cur.hash_passes = Num $m.Groups[1].Value; continue }
        $m = $reFrame.Match($l)
        if ($m.Success) {
            $g = $m.Groups
            $r = [ordered]@{
                ms = Num $g[2].Value; prep = Num $g[3].Value; copies_ms = Num $g[4].Value; copies_mb = Num $g[5].Value
                tex_ms = Num $g[6].Value; tex_mb = Num $g[7].Value; gpu = Num $g[8].Value; back_ms = Num $g[9].Value; back_mb = Num $g[10].Value
                draws = [int]$g[11].Value; dropped = [int]$g[12].Value; making = [int]$g[13].Value; indirect = [int]$g[14].Value
                heapbuf_ms = $(if ($g[16].Success) { Num $g[16].Value })
            }
            foreach ($k in $cur.Keys) { $r[$k] = $cur[$k] }
            $r.prep_other = [math]::Round($r.prep - $r.copies_ms - $r.tex_ms, 1)
            $rows.Add([pscustomobject]$r)
            $cur = @{}
        }
    }
    $sel = @($rows | Where-Object { $_.draws -ge $MinDraws -and $_.draws -le $MaxDraws })
    ''
    "{0}: {1} report windows, {2} with {3}-{4} draws" -f (Split-Path $file -Leaf), $rows.Count, $sel.Count, $MinDraws, $MaxDraws
    if ($sel.Count -eq 0) { continue }
    $fields = 'ms', 'prep', 'copies_ms', 'copies_mb', 'tex_ms', 'tex_mb', 'prep_other', 'heapbuf_ms', 'heaptex_ms', 'map_n', 'map_ms', 'texref_ms', 'texwatch_ms',
    'gpu', 'settle_wait', 'back_ms', 'back_mb', 'relay_land', 'relay_idle', 'subs', 'flights', 'card_idle', 'card_busy', 'idle_behind',
    'up_mb', 'up_ranges', 'cmp_pieces', 'hash_passes', 'draws', 'dropped', 'indirect', 'making'
    $fields | ForEach-Object {
        $v = @($sel | ForEach-Object { $_.$_ }) ; $name = $_
        $v = @($sel | ForEach-Object { $_.$name })
        [pscustomobject]@{ field = $name; p25 = Pct $v 0.25; median = Pct $v 0.5; p75 = Pct $v 0.75; p95 = Pct $v 0.95 }
    } | Format-Table -AutoSize | Out-String -Width 200
    # How strongly each stage moves with the frame time (rank of windows, quick look)
    $slow = @($sel | Sort-Object ms -Descending | Select-Object -First ([math]::Max(1, [int]($sel.Count / 4))))
    $fast = @($sel | Sort-Object ms | Select-Object -First ([math]::Max(1, [int]($sel.Count / 4))))
    'slowest quarter vs fastest quarter of these windows (medians):'
    'ms', 'prep', 'copies_ms', 'copies_mb', 'tex_ms', 'prep_other', 'heapbuf_ms', 'map_n', 'map_ms', 'back_ms', 'relay_land', 'up_ranges' | ForEach-Object {
        $name = $_
        [pscustomobject]@{ field = $name; fast = Pct @($fast | ForEach-Object { $_.$name }) 0.5; slow = Pct @($slow | ForEach-Object { $_.$name }) 0.5 }
    } | Format-Table -AutoSize | Out-String -Width 200
}
