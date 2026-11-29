# Sends one request to Etw-Server.ps1 and prints the answer.
#   Etw-Ask.ps1 -Name process_trace -Json '{"filePath":"...","categoryNames":["..."]}' [-Max 6000] [-Wait 900]
param([Parameter(Mandatory)][string]$Name, [string]$Json = '{}', [int]$Max = 6000, [int]$Wait = 900, [string]$Dir = (Join-Path $env:TEMP 'etw-q'), [string]$Save = '')
$n = '{0:yyyyMMddHHmmssfff}' -f (Get-Date)
$req = Join-Path $Dir "$n.req.json"; $out = Join-Path $Dir "$n.out.txt"
[IO.File]::WriteAllText("$req.tmp", ('{"name":"' + $Name + '","arguments":' + $Json + '}'), (New-Object Text.UTF8Encoding($false)))
Move-Item "$req.tmp" $req
$t = Get-Date
while (-not (Test-Path $out)) { if (((Get-Date) - $t).TotalSeconds -gt $Wait) { 'timeout waiting for the answer'; exit 1 }; Start-Sleep -Milliseconds 300 }
$text = Get-Content $out -Raw
if ($Save) { Copy-Item $out $Save -Force }
"[{0} chars]" -f $text.Length
if ($text.Length -gt $Max) { $text.Substring(0, $Max) + "`n...[cut]" } else { $text }
