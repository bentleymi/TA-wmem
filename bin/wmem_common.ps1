# Shared collection logic for TA-wmem scripted inputs (memory early warning).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Get-WMemStatus {
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        if ($null -eq $os -or $os.TotalVisibleMemorySize -le 0) {
            return [ordered]@{ status = 'absent'; mem_total_mb = 0; mem_available_mb = 0; mem_available_pct = 0.0; pagefile_total_mb = 0; pagefile_used_mb = 0; pagefile_used_pct = 0.0; top_procs = @(); collected = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
        }
        $totalMb = [int][math]::Round($os.TotalVisibleMemorySize / 1024)
        $availMb = [int][math]::Round($os.FreePhysicalMemory / 1024)
        $availPct = [math]::Round($os.FreePhysicalMemory / $os.TotalVisibleMemorySize * 100, 2)
        $pf = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
        $pfTotal = [int](($pf | Measure-Object AllocatedBaseSize -Sum).Sum)
        $pfUsed = [int](($pf | Measure-Object CurrentUsage -Sum).Sum)
        $pfPct = 0.0
        if ($pfTotal -gt 0) { $pfPct = [math]::Round($pfUsed / $pfTotal * 100, 2) }
        $top = @($os | Out-Null; Get-Process -ErrorAction SilentlyContinue | Sort-Object WorkingSet64 -Descending | Select-Object -First 5 | ForEach-Object { [ordered]@{ name = [string]$_.ProcessName; mb = [int][math]::Round($_.WorkingSet64 / 1MB) } })
        $worst = 'ok'
        if ($availPct -lt 5 -or $pfPct -gt 90) { $worst = 'alarm' }
        return [ordered]@{ status = $worst; mem_total_mb = $totalMb; mem_available_mb = $availMb; mem_available_pct = $availPct; pagefile_total_mb = $pfTotal; pagefile_used_mb = $pfUsed; pagefile_used_pct = $pfPct; top_procs = $top; collected = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
    } catch {
        return [ordered]@{ status = 'error'; error = [string]$_ }
    }
}

function Get-WMemMetrics {
    $st = Get-WMemStatus
    if ($st.Contains('error')) { return $st }
    $topMb = 0
    if ($st.top_procs.Count -gt 0) { $topMb = [int](($st.top_procs | ForEach-Object { $_.mb } | Measure-Object -Maximum).Maximum) }
    return [ordered]@{
        mem_total_mb      = [int]$st.mem_total_mb
        mem_available_mb  = [int]$st.mem_available_mb
        mem_available_pct = [double]$st.mem_available_pct
        pagefile_used_pct = [double]$st.pagefile_used_pct
        top_proc_mb       = $topMb
    }
}

function Write-WMemJson {
    param($obj)
    $obj | ConvertTo-Json -Compress -Depth 8
}
