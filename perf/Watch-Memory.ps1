# Light memory watch while the game runs: one line every 5 s into a CSV until victory.exe is gone.
# Read-only (Windows counters). Columns: RAM available, pages read back in from disk a second (hard
# faults), page-file use, the game's memory, the compressed store, reads on the C: and D: disks.
#   powershell -File Watch-Memory.ps1 -Out logs\mem-x.csv
param([Parameter(Mandatory)][string]$Out, [int]$Every = 5)
$counters = @(
    '\Memory\Available MBytes', '\Memory\Pages Input/sec', '\Memory\Page Reads/sec',
    '\Paging File(*)\% Usage',
    '\Process(victory)\Working Set', '\Process(victory)\Private Bytes', '\Process(Memory Compression)\Working Set',
    '\PhysicalDisk(*)\Disk Read Bytes/sec', '\PhysicalDisk(*)\Avg. Disk sec/Read'
)
'time,available_mb,pages_in_s,page_reads_s,pagefile_c_pct,pagefile_d_pct,game_ws_mb,game_private_mb,compressed_mb,c_read_mb_s,d_read_mb_s,c_ms_per_read,d_ms_per_read' | Set-Content -Encoding ascii $Out
$wait = 0
while (-not (Get-Process victory -ErrorAction SilentlyContinue)) { Start-Sleep 1; $wait++; if ($wait -gt 60) { 'The game did not start.'; exit 2 } }
$rows = New-Object System.Collections.Generic.List[object]
while (Get-Process victory -ErrorAction SilentlyContinue) {
    $s = (Get-Counter -Counter $counters -ErrorAction SilentlyContinue).CounterSamples
    if ($s) {
        $v = @{}
        foreach ($c in $s) { $v[($c.Path -replace '^\\\\[^\\]+', '').ToLowerInvariant()] = $c.CookedValue }
        function G([string]$k) { $x = $v.Keys | Where-Object { $_ -like $k } | Select-Object -First 1; if ($x) { $v[$x] } else { 0 } }
        $r = [pscustomobject]@{
            time = (Get-Date -Format 'HH:mm:ss'); avail = [int](G '\memory\available mbytes'); pin = [int](G '\memory\pages input/sec'); prd = [int](G '\memory\page reads/sec')
            pfc = [math]::Round((G '\paging file(*c:*)\% usage'), 2); pfd = [math]::Round((G '\paging file(*d:*)\% usage'), 2)
            ws = [int]((G '\process(victory)\working set') / 1MB); priv = [int]((G '\process(victory)\private bytes') / 1MB); comp = [int]((G '\process(memory compression)\working set') / 1MB)
            cr = [math]::Round((G '\physicaldisk(* c:)\disk read bytes/sec') / 1MB, 1); dr = [math]::Round((G '\physicaldisk(* d:)\disk read bytes/sec') / 1MB, 2)
            cms = [math]::Round(1000 * (G '\physicaldisk(* c:)\avg. disk sec/read'), 2); dms = [math]::Round(1000 * (G '\physicaldisk(* d:)\avg. disk sec/read'), 2)
        }
        $rows.Add($r)
        ('{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12}' -f $r.time, $r.avail, $r.pin, $r.prd, $r.pfc, $r.pfd, $r.ws, $r.priv, $r.comp, $r.cr, $r.dr, $r.cms, $r.dms) | Add-Content -Encoding ascii $Out
    }
    Start-Sleep ([math]::Max(1, $Every - 1))
}
"game ended $(Get-Date -Format 'HH:mm:ss'); $($rows.Count) samples in $Out"
if ($rows.Count) {
    'RAM available: lowest {0:N0} MB, median {1:N0} MB' -f ($rows | Measure-Object avail -Minimum).Minimum, (@($rows.avail | Sort-Object)[[int](($rows.Count - 1) / 2)])
    'game memory at its largest: working set {0:N0} MB, private {1:N0} MB' -f ($rows | Measure-Object ws -Maximum).Maximum, ($rows | Measure-Object priv -Maximum).Maximum
    'compressed store: largest {0:N0} MB' -f ($rows | Measure-Object comp -Maximum).Maximum
    'pages read back in from disk: highest {0:N0} a second, samples over 500 a second: {1} of {2}' -f ($rows | Measure-Object pin -Maximum).Maximum, @($rows | Where-Object pin -gt 500).Count, $rows.Count
    'page file use at its highest: C: {0}%  D: {1}%' -f ($rows | Measure-Object pfc -Maximum).Maximum, ($rows | Measure-Object pfd -Maximum).Maximum
    'D: (hard disk) reads: samples with any {0} of {1}, highest {2} MB/s, slowest {3} ms a read' -f @($rows | Where-Object dr -gt 0).Count, $rows.Count, ($rows | Measure-Object dr -Maximum).Maximum, ($rows | Measure-Object dms -Maximum).Maximum
}
