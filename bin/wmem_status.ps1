# Emit one JSON event per cycle with memory health (TA-wmem status input).
. (Join-Path $PSScriptRoot 'wmem_common.ps1')
$st = Get-WMemStatus
Write-WMemJson $st
