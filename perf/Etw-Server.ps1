# Keeps Microsoft's ETW analysis server running and answers requests dropped as files in a folder,
# so a processed trace stays loaded between questions.
#   request:  <dir>\<n>.req.json   {"name": "...", "arguments": {...}}
#   answer:   <dir>\<n>.out.txt    the result's text (or "error: ...")
#   stop:     create <dir>\stop
param([string]$Dir = (Join-Path $env:TEMP 'etw-q'), [string]$Version = '0.7.29', [int]$IdleMinutes = 90)
New-Item -ItemType Directory -Force $Dir | Out-Null
Get-ChildItem $Dir -File | Remove-Item -Force
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = 'C:\Program Files\dotnet\dotnet.exe'
$psi.Arguments = "tool exec Microsoft.Windows.EventTracing.MCP@$Version --yes"
$psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
$psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
$psi.StandardOutputEncoding = [Text.Encoding]::UTF8
$p = [Diagnostics.Process]::Start($psi)
$null = $p.StandardError.ReadToEndAsync()
$stdin = New-Object IO.StreamWriter($p.StandardInput.BaseStream, (New-Object Text.UTF8Encoding($false)))
$stdin.NewLine = "`n"; $stdin.AutoFlush = $true
function Send($obj) { $stdin.WriteLine(($obj | ConvertTo-Json -Depth 30 -Compress)) }
function Receive([int]$id) {
    while (-not $p.HasExited) {
        $line = $p.StandardOutput.ReadLine()
        if ($null -eq $line) { return $null }
        if (-not $line.TrimStart().StartsWith('{')) { continue }
        $msg = $line | ConvertFrom-Json
        if ($msg.id -eq $id) { return $msg }
    }
}
Send @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ protocolVersion = '2025-03-26'; capabilities = @{}; clientInfo = @{ name = 'perf-script'; version = '1' } } }
$null = Receive 1
Send @{ jsonrpc = '2.0'; method = 'notifications/initialized' }
Set-Content (Join-Path $Dir 'ready') 'ready'
$id = 1; $last = Get-Date
while (-not $p.HasExited -and -not (Test-Path (Join-Path $Dir 'stop')) -and ((Get-Date) - $last).TotalMinutes -lt $IdleMinutes) {
    $req = Get-ChildItem $Dir -Filter '*.req.json' | Sort-Object Name | Select-Object -First 1
    if (-not $req) { Start-Sleep -Milliseconds 300; continue }
    $last = Get-Date
    $body = Get-Content $req.FullName -Raw | ConvertFrom-Json
    $id++
    Send @{ jsonrpc = '2.0'; id = $id; method = 'tools/call'; params = @{ name = $body.name; arguments = $body.arguments } }
    $r = Receive $id
    $text = if (-not $r) { 'error: no answer (server exited)' }
    elseif ($r.error) { 'error: ' + ($r.error | ConvertTo-Json -Depth 8 -Compress) }
    else { (($r.result.content | Where-Object text | ForEach-Object text) -join "`n") }
    $out = $req.FullName -replace '\.req\.json$', '.out.txt'
    [IO.File]::WriteAllText("$out.tmp", $text, (New-Object Text.UTF8Encoding($false)))
    Remove-Item $req.FullName -Force
    Move-Item "$out.tmp" $out -Force
}
try { $stdin.Close() } catch {}
if (-not $p.WaitForExit(5000)) { try { $p.Kill() } catch {} }
'server stopped'
