# Talks to Microsoft's ETW analysis server (Microsoft.Windows.EventTracing.MCP) over stdin/stdout,
# so a trace can be queried from a script. One process per call; requests are run in order.
#   -List                         print the tools it offers
#   -Calls @(@{name='x'; arguments=@{...}}, ...)   call tools, print each result's text
param(
    [switch]$List,
    [object[]]$Calls = @(),
    [int]$TimeoutSec = 600,
    [string]$Version = '0.7.29'
)
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = 'C:\Program Files\dotnet\dotnet.exe'
$psi.Arguments = "tool exec Microsoft.Windows.EventTracing.MCP@$Version --yes"
$psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
$psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
$psi.StandardOutputEncoding = [Text.Encoding]::UTF8
$p = [Diagnostics.Process]::Start($psi)
$errTask = $p.StandardError.ReadToEndAsync()
$utf8 = New-Object Text.UTF8Encoding($false)
$stdin = New-Object IO.StreamWriter($p.StandardInput.BaseStream, $utf8)
$stdin.NewLine = "`n"; $stdin.AutoFlush = $true

function Send($obj) { $stdin.WriteLine(($obj | ConvertTo-Json -Depth 20 -Compress)) }
function Receive([int]$id) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $task = $p.StandardOutput.ReadLineAsync()
        while (-not $task.Wait(500)) { if ((Get-Date) -ge $deadline -or $p.HasExited) { break } }
        if (-not $task.IsCompleted) { break }
        $line = $task.Result
        if ($null -eq $line) { break }
        if (-not $line.TrimStart().StartsWith('{')) { continue }
        $msg = $line | ConvertFrom-Json
        if ($msg.id -eq $id) { return $msg }
    }
    return $null
}

try {
    Send @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ protocolVersion = '2025-03-26'; capabilities = @{}; clientInfo = @{ name = 'perf-script'; version = '1' } } }
    $init = Receive 1
    if (-not $init) { Write-Host 'No answer to initialize.'; Write-Host $errTask.Result; exit 1 }
    "server: $($init.result.serverInfo.name) $($init.result.serverInfo.version)"
    Send @{ jsonrpc = '2.0'; method = 'notifications/initialized' }
    $id = 1
    if ($List) {
        $id++; Send @{ jsonrpc = '2.0'; id = $id; method = 'tools/list' }
        $r = Receive $id
        foreach ($t in $r.result.tools) {
            ''
            "## $($t.name)"
            $t.description
            'args: ' + ($t.inputSchema | ConvertTo-Json -Depth 12 -Compress)
        }
    }
    foreach ($c in $Calls) {
        $id++; Send @{ jsonrpc = '2.0'; id = $id; method = 'tools/call'; params = @{ name = $c.name; arguments = $c.arguments } }
        $r = Receive $id
        ''
        "=== $($c.name) $($c.arguments | ConvertTo-Json -Depth 8 -Compress)"
        if (-not $r) { 'no answer (timeout or server exit)'; continue }
        if ($r.error) { "error: $($r.error | ConvertTo-Json -Depth 6 -Compress)"; continue }
        foreach ($part in $r.result.content) { if ($part.text) { $part.text } }
    }
}
finally {
    try { $stdin.Close() } catch {}
    if (-not $p.WaitForExit(5000)) { try { $p.Kill() } catch {} }
}
