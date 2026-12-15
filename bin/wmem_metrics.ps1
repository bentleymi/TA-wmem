# Emit flat numeric metrics (one JSON event per cycle) for analytics (TA-wmem metrics input).
. (Join-Path $PSScriptRoot 'wmem_common.ps1')
$m = Get-WMemMetrics
Write-WMemJson $m
