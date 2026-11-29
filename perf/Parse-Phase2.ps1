# Medians of RAZDA4A XEN's built-in profiler lines (VICTORY_PHASE2_PROFILE=1 + VICTORY_SUBMIT_TRACE=1). Read-only.
#   powershell -File Parse-Phase2.ps1 -Path logs\razda-prof2-....log [-MinDraws 3000] [-MaxDraws 5500] [-MaxMs 200]
# The profiler prints one block of lines every 5 s; every figure in a block is per presented frame.
# A block is used when its SUBMIT_TRACE line has MinDraws..MaxDraws draws a frame and under MaxMs ms a frame.
param([Parameter(Mandatory)][string]$Path, [int]$MinDraws = 3000, [int]$MaxDraws = 5500, [double]$MaxMs = 200)
$inv = [Globalization.CultureInfo]::InvariantCulture
function N([string]$s) { [double]::Parse($s, $inv) }
function Med($v) { $s = @($v | Sort-Object); if ($s.Count) { [math]::Round($s[[int](($s.Count - 1) / 2)], 2) } }
$tmp = Join-Path $env:TEMP ('p2-' + [IO.Path]::GetFileName($Path)); Copy-Item (Resolve-Path $Path).Path $tmp -Force
$blocks = New-Object System.Collections.Generic.List[object]; $cur = $null
foreach ($l in [IO.File]::ReadLines($tmp)) {
    if ($l -match 'SUBMIT_TRACE: ([\d.]+) fps \(([\d.]+) ms/f\) \| busy=([\d.]+)ms\(run=([\d.]+) pres=([\d.]+) card=([\d.]+) upq=([\d.]+)\).*?draws=(\d+) \| copies=([\d.]+)ms/([\d.]+)MB tex=([\d.]+)ms/([\d.]+)MB heap_buf=([\d.]+)ms') {
        $cur = [ordered]@{ t = $l.Substring(11, 8); fps = N $Matches[1]; frame_ms = N $Matches[2]; submit_run = N $Matches[4]; draws = [int]$Matches[8]; copies_ms = N $Matches[9]; copies_mb = N $Matches[10]; tex_ms = N $Matches[11]; heap_buf = N $Matches[13] }
        $blocks.Add($cur); continue
    }
    if (-not $cur) { continue }
    if ($l -match 'PHASE2_SUB \((\d+)f, ([\d.]+)s\): sub_total=([\d.]+)ms\(([\d.]+)subs\).*? own_cs=([\d.]+) .*? w_once=([\d.]+) w_ask=([\d.]+) filt_stale=([\d.]+) .*?ref_front=([\d.]+) run_def=([\d.]+).*? prel=([\d.]+) .*?card_bef=([\d.]+) heaps_wt=([\d.]+) mk_wait=([\d.]+) exec=([\d.]+).*?pres=([\d.]+) thin_settle=([\d.]+) idle=([\d.]+)') {
        $cur.frames = [int]$Matches[1]; $cur.sub_total = N $Matches[3]; $cur.subs = N $Matches[4]; $cur.own_cs = N $Matches[5]; $cur.w_ask = N $Matches[7]; $cur.ref_front = N $Matches[9]; $cur.run_def = N $Matches[10]; $cur.prel = N $Matches[11]; $cur.card_bef = N $Matches[12]; $cur.heaps_wt = N $Matches[13]; $cur.exec = N $Matches[15]; $cur.thin_settle = N $Matches[17]; $cur.submit_idle = N $Matches[18]; continue
    }
    if ($l -match 'PHASE2_HEAP: hb_state=([\d.]+)ms.*?tex=([\d.]+)\(.*?aside_wt=([\d.]+)\] \| hbp_work=([\d.]+)ms.*?draw_bind=([\d.]+)ms tables=([\d.]+)ms\(fresh_hit=(\d+)/miss=(\d+)\)') {
        $cur.hb_state = N $Matches[1]; $cur.hb_tex = N $Matches[2]; $cur.aside_wt = N $Matches[3]; $cur.hbp_work = N $Matches[4]; $cur.fresh_hit = N $Matches[7]; $cur.fresh_miss = N $Matches[8]; continue
    }
    if ($l -match 'PHASE2_DEEP: .*?rf\[plan=([\d.]+) ask=([\d.]+) tex=([\d.]+) buf=([\d.]+)\].*?bind\[tot=([\d.]+) early_t=([\d.]+) tbl=([\d.]+) listed=([\d.]+) cbv=([\d.]+) read=([\d.]+)\] tblx\[dir=([\d.]+) hash=([\d.]+) mk=([\d.]+) fl=([\d.]+) dyn=([\d.]+) hit=([\d.]+) mir=([\d.]+)\] \| d3d\[alloc=([\d.]+)ms\(([\d.]+)c,([\d.]+)MB\) list_al=([\d.]+)ms\(([\d.]+)c\)') {
        $cur.rf_tex = N $Matches[3]; $cur.rf_buf = N $Matches[4]; $cur.bind_tot = N $Matches[5]; $cur.bind_early_tex = N $Matches[6]; $cur.tables = N $Matches[7]; $cur.tbl_listed = N $Matches[8]; $cur.tbl_cbv = N $Matches[9]; $cur.tbl_readable = N $Matches[10]
        $cur.tbl_direct = N $Matches[11]; $cur.tbl_hash = N $Matches[12]; $cur.tbl_make = N $Matches[13]; $cur.tbl_flush = N $Matches[14]; $cur.tbl_dyn = N $Matches[15]; $cur.tbl_fresh_hit = N $Matches[16]; $cur.tbl_mirror_after = N $Matches[17]
        $cur.d3d_alloc_ms = N $Matches[18]; $cur.d3d_alloc_calls = N $Matches[19]; $cur.d3d_alloc_mb = N $Matches[20]; $cur.list_alloc_ms = N $Matches[21]; $cur.list_alloc_calls = N $Matches[22]; continue
    }
    if ($l -match 'PHASE2_SYNC_RELAY: heap_sync=([\d.]+)ms.*?idle=([\d.]+)\].*?relay_wait=([\d.]+)ms land=([\d.]+)ms \[gather=([\d.]+) fetch=([\d.]+) card=([\d.]+) find_all=([\d.]+) back=([\d.]+) rb=([\d.]+)\]') {
        $cur.heap_sync = N $Matches[1]; $cur.relay_wait = N $Matches[3]; $cur.land = N $Matches[4]; $cur.land_fetch = N $Matches[6]; $cur.land_rb = N $Matches[10]; continue
    }
    if ($l -match 'PHASE2_LOCKS_COM: locks=\[(.*?)\] \| com/f\[cbv=(\d+) srv=(\d+) cpDesc=(\d+)/(\d+)s cpBuf=(\d+) bar=(\d+) disp=(\d+) draw=(\d+) exec=(\d+)\]') {
        $lk = 0.0; foreach ($m in [regex]::Matches($Matches[1], '=([\d.]+)ms')) { $lk += N $m.Groups[1].Value }
        $cur.lock_wait_all = $lk; $cur.locks = $Matches[1]; $cur.copy_desc = N $Matches[4]; $cur.com_dispatch = N $Matches[8]; $cur.com_draw = N $Matches[9]; $cur.com_exec = N $Matches[10]; continue
    }
    if ($l -match 'PHASE2_PACING_STREAM: .*?gpu\[work=([\d.]+)ms cadence=([\d.]+)ms.*?inflight=(\d+) lists/f=([\d.]+)') { $cur.gpu_work = N $Matches[1]; $cur.inflight = N $Matches[3]; $cur.lists = N $Matches[4]; continue }
    if ($l -match 'PHASE2_COPIES_WASTE: upd/f\[c=(\d+) zero=(\d+)\((\d+)%\) mb=([\d.]+)\] cmap/f\[c=(\d+) fb=(\d+) mb=([\d.]+)\] badd/f\[c=(\d+)') { $cur.upd = N $Matches[1]; $cur.upd_zero_pct = N $Matches[3]; $cur.upd_mb = N $Matches[4]; $cur.cmap = N $Matches[5]; $cur.cmap_mb = N $Matches[7]; $cur.badd = N $Matches[8]; continue }
}
Remove-Item $tmp -Force
$all = @($blocks | ForEach-Object { [pscustomobject]$_ })
$use = @($all | Where-Object { $_.draws -ge $MinDraws -and $_.draws -le $MaxDraws -and $_.frame_ms -lt $MaxMs -and $null -ne $_.bind_tot })
"blocks: $($all.Count); used ($MinDraws-$MaxDraws draws, under $MaxMs ms): $($use.Count), from $($use[0].t) to $($use[-1].t)"
if (-not $use.Count) { return }
$keys = 'frame_ms', 'draws', 'lists', 'subs', 'submit_run', 'sub_total', 'ref_front', 'rf_tex', 'rf_buf', 'run_def', 'card_bef', 'own_cs', 'w_ask', 'prel', 'exec', 'thin_settle', 'heaps_wt', 'submit_idle', 'copies_ms', 'copies_mb', 'tex_ms', 'heap_buf', 'hb_state', 'hb_tex', 'hbp_work', 'aside_wt', 'heap_sync', 'relay_wait', 'land', 'land_fetch', 'land_rb',
    'bind_tot', 'bind_early_tex', 'tables', 'tbl_listed', 'tbl_cbv', 'tbl_readable', 'tbl_direct', 'tbl_hash', 'tbl_make', 'tbl_flush', 'tbl_dyn', 'tbl_fresh_hit', 'tbl_mirror_after', 'fresh_hit', 'fresh_miss',
    'd3d_alloc_ms', 'd3d_alloc_calls', 'd3d_alloc_mb', 'list_alloc_ms', 'list_alloc_calls', 'lock_wait_all', 'copy_desc', 'com_dispatch', 'com_draw', 'com_exec', 'gpu_work', 'inflight', 'upd', 'upd_zero_pct', 'upd_mb', 'cmap', 'cmap_mb', 'badd'
foreach ($k in $keys) { $v = @($use | ForEach-Object { $_.$k } | Where-Object { $null -ne $_ }); if ($v.Count) { "{0,-18} median {1,9}   p25 {2,9}   p75 {3,9}" -f $k, (Med $v), ([math]::Round(@($v | Sort-Object)[[int](($v.Count - 1) * 0.25)], 2)), ([math]::Round(@($v | Sort-Object)[[int](($v.Count - 1) * 0.75)], 2)) } }
'--- locks, one typical block'; ($use[[int]($use.Count / 2)]).locks
