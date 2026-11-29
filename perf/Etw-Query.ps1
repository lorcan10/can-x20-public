# One query against the trace loaded in Etw-Server.ps1: start_new_query + perform_query.
#   Etw-Query.ps1 -Trace <id> -Category 'Sampled CPU Usage Data' -Target Samples `
#       -Where @(@('Process.ImageName','Equal','victory.exe')) -Group 'Thread.Id','Thread.Name' `
#       -Agg @(@('ms','Sum','Duration'), @('n','Count','Duration')) [-Save file] [-Max 6000]
param(
    [Parameter(Mandatory)][string]$Trace, [Parameter(Mandatory)][string]$Category, [Parameter(Mandatory)][string]$Target,
    [object[]]$Where = @(), [string[]]$Group = @(), [object[]]$Agg = @(), [string]$Op = 'And', [int]$Max = 6000, [string]$Save = ''
)
$q = [ordered]@{ traceId = $Trace; category = $Category; targetCollection = $Target; logicalOperator = $Op }
if ($Where.Count) { $q.conditions = @($Where | ForEach-Object { @{ property = $_[0]; operator = $_[1]; value = $_[2] } }) }
if ($Group.Count) { $q.groupings = @($Group | ForEach-Object { @{ property = $_ } }) }
if ($Agg.Count) { $q.aggregations = @($Agg | ForEach-Object { @{ name = $_[0]; type = $_[1]; property = $_[2] } }) }
$json = $q | ConvertTo-Json -Depth 10 -Compress
$r = & "$PSScriptRoot\Etw-Ask.ps1" -Name start_new_query -Json $json -Max 100000
$text = ($r | Select-Object -Skip 1) -join "`n"
$m = [regex]::Match($text, '"queryId"\s*:\s*"([0-9a-f-]{36})"')
if (-not $m.Success) { $m = [regex]::Match($text, '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})') }
if (-not $m.Success) { "start_new_query failed: $($text.Substring(0, [math]::Min(1500, $text.Length)))"; exit 1 }
$id = $m.Groups[1].Value
$all = if ($Where.Count) { 'false' } else { 'true' }
$args2 = @{ Name = 'perform_query'; Json = "{`"queryId`":`"$id`",`"allowQueryingAllData`":$all}"; Max = $Max }
if ($Save) { $args2.Save = $Save }
& "$PSScriptRoot\Etw-Ask.ps1" @args2
$null = & "$PSScriptRoot\Etw-Ask.ps1" -Name cancel_query -Json "{`"queryId`":`"$id`"}"
