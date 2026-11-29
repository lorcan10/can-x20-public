# Read-only summary of a VIctory log. Usage:
#   powershell -File Parse-VictoryLog.ps1 -Path <log> [-Csv <out.csv>] [-Markdown]
# Classes by draws/frame: menu < 50, light < 1000, heavy >= 1000.
# Note: each frame line covers only the last ~1 s before it was printed.
param(
    [Parameter(Mandatory = $true)][string[]]$Path,
    [string]$Csv,
    [switch]$Markdown,
    [double]$TargetMs = 66.7
)

$inv = [Globalization.CultureInfo]::InvariantCulture
function Num([string]$s) { [double]::Parse($s, $inv) }
function Pct($values, [double]$p) {
    $a = @($values | Sort-Object)
    if ($a.Count -eq 0) { return $null }
    $i = [math]::Ceiling($p * $a.Count) - 1
    if ($i -lt 0) { $i = 0 }
    [math]::Round($a[$i], 1)
}

$reFrame = [regex]'^(\S+)\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing: copies ([\d.]+) ms ([\d.]+) MB, textures ([\d.]+) ms ([\d.]+) MB; ([\d.]+) on the GPU; ([\d.]+) copying back ([\d.]+) MB\), (\d+) draws/frame, dropped (\d+) without a host pipeline \((\d+) being made\) and (\d+) indirect'
$reClock = [regex]"^(\S+)\s+INFO victory_gpu::host: the card's clock per frame: nothing of ours queued ([\d.]+) ms \(the card about (\d+)% busy by this count\), ([\d.]+) ms of that while the submitting thread was working.*stood waiting for the card ([\d.]+) ms"
$reAnsi = [regex]'\x1b\[[0-9;]*m'

foreach ($file in $Path) {
    $rows = New-Object System.Collections.Generic.List[object]
    $clock = $null
    $flags = New-Object System.Collections.Generic.List[string]
    $ports = @{}
    $relayLines = 0
    $exit = $null
    $settings = New-Object System.Collections.Generic.List[string]

    foreach ($raw in [IO.File]::ReadLines((Resolve-Path $file))) {
        $line = $reAnsi.Replace($raw, '')
        if ($line.StartsWith('# VICTORY_') -or $line.StartsWith('# variant')) { $settings.Add($line.Substring(2)); continue }
        $m = $reClock.Match($line)
        if ($m.Success) {
            $clock = [pscustomobject]@{ t = [datetime]::Parse($m.Groups[1].Value, $inv, 'AdjustToUniversal'); idle = Num $m.Groups[2].Value; busy = [int]$m.Groups[3].Value; behind = Num $m.Groups[4].Value; stood = Num $m.Groups[5].Value }
            continue
        }
        $m = $reFrame.Match($line)
        if ($m.Success) {
            $g = $m.Groups
            $t = [datetime]::Parse($g[1].Value, $inv, 'AdjustToUniversal')
            $draws = [int]$g[12].Value
            $class = if ($draws -lt 50) { 'menu' } elseif ($draws -lt 1000) { 'light' } else { 'heavy' }
            $c = if ($clock -and ($t - $clock.t).TotalSeconds -lt 2.5) { $clock } else { $null }
            $rows.Add([pscustomobject]@{
                    time = $t.ToString('HH:mm:ss'); class = $class; fps = Num $g[2].Value; ms = Num $g[3].Value
                    prep = Num $g[4].Value; copies_ms = Num $g[5].Value; copies_mb = Num $g[6].Value
                    tex_ms = Num $g[7].Value; tex_mb = Num $g[8].Value; gpu_wait = Num $g[9].Value
                    back_ms = Num $g[10].Value; back_mb = Num $g[11].Value; draws = $draws
                    dropped = [int]$g[13].Value; making = [int]$g[14].Value; indirect = [int]$g[15].Value
                    card_idle = $(if ($c) { $c.idle }); card_busy_pct = $(if ($c) { $c.busy })
                    idle_behind_cpu = $(if ($c) { $c.behind }); stood_waiting = $(if ($c) { $c.stood })
                })
            continue
        }
        if ($line -match 'renderer port (\d)') { $k = "port$($Matches[1])"; $ports[$k] = 1 + [int]$ports[$k] }
        if ($line -match 'the relay per frame') { $relayLines++ }
        if ($line -match 'device removed') { if (-not $flags.Contains('DEVICE REMOVED')) { $flags.Add('DEVICE REMOVED') } }
        if ($line -match 'first-chance exception (0x[0-9a-f]+)') { $f = "exception $($Matches[1])"; if (-not $flags.Contains($f)) { $flags.Add($f) } }
        if ($line -match 'slow host submission') { if (-not $flags.Contains('slow submission')) { $flags.Add('slow submission') } }
        if ($line -match '^Exit code: (-?\d+)') { $exit = $Matches[1] }
    }

    if ($Csv) { $rows | Export-Csv -NoTypeInformation -Path $Csv }

    $name = Split-Path $file -Leaf
    $portText = if ($ports.Count) { ($ports.Keys | Sort-Object | ForEach-Object { "$_ x$($ports[$_])" }) -join ', ' } else { 'none logged' }
    $head = "{0}: {1} windows; exit {2}; flags: {3}; port lines: {4}; relay lines: {5}" -f $name, $rows.Count, $(if ($null -ne $exit) { $exit } else { 'none (closed by user or still running)' }), $(if ($flags.Count) { $flags -join ', ' } else { 'none' }), $portText, $relayLines
    if ($Markdown) { "### $name"; ''; $head; '' } else { ''; $head }
    foreach ($s in $settings) { "    $s" }

    $summary = foreach ($class in 'menu', 'light', 'heavy') {
        $r = @($rows | Where-Object class -eq $class)
        if ($r.Count -eq 0) { continue }
        $idle = @($r | Where-Object { $null -ne $_.card_idle })
        [pscustomobject]@{
            class = $class; n = $r.Count
            'ms med' = Pct $r.ms 0.5; 'ms p95' = Pct $r.ms 0.95
            'fps med' = [math]::Round(1000 / (Pct $r.ms 0.5), 1)
            'under target' = "{0}%" -f [math]::Round(100 * @($r | Where-Object ms -le $TargetMs).Count / $r.Count)
            draws = Pct $r.draws 0.5; prep = Pct $r.prep 0.5; tex = Pct $r.tex_ms 0.5
            'gpu wait' = Pct $r.gpu_wait 0.5; back = Pct $r.back_ms 0.5
            'card idle' = $(if ($idle.Count) { Pct $idle.card_idle 0.5 }); 'busy %' = $(if ($idle.Count) { Pct $idle.card_busy_pct 0.5 })
            dropped = Pct $r.dropped 0.5; 'making max' = ($r.making | Measure-Object -Maximum).Maximum
        }
    }
    if ($Markdown) {
        $cols = 'class', 'n', 'ms med', 'ms p95', 'fps med', 'under target', 'draws', 'prep', 'tex', 'gpu wait', 'back', 'card idle', 'busy %', 'dropped', 'making max'
        '| ' + ($cols -join ' | ') + ' |'
        '|' + (($cols | ForEach-Object { '---' }) -join '|') + '|'
        foreach ($s in $summary) { '| ' + (($cols | ForEach-Object { $s.$_ }) -join ' | ') + ' |' }
        ''
    }
    else { $summary | Format-Table -AutoSize | Out-String -Width 250 }
}
