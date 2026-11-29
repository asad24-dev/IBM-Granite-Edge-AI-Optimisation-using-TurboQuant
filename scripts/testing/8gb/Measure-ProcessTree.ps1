[CmdletBinding()]
param(
    [Parameter(Mandatory)][int] $RootProcessId,
    [Parameter(Mandatory)][DateTimeOffset] $RootStartUtc,
    [Parameter(Mandatory)][string] $OutputFile,
    [Parameter(Mandatory)][string] $StopFile,
    [Parameter(Mandatory)][guid] $OwnerId,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$')][string] $RunId,
    [ValidateRange(1, 60)][int] $IntervalSeconds = 1
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# The output is deliberately CreateNew: a restarted sampler must never append
# measurements to an earlier run as though they belonged to the same session.
$stream = [System.IO.File]::Open($OutputFile, [System.IO.FileMode]::CreateNew,
    [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
$writer = [System.IO.StreamWriter]::new($stream, [System.Text.UTF8Encoding]::new($false))
$writer.AutoFlush = $true
$previous = @{}
try {
    $writer.WriteLine('run_id,owner_id,utc,monotonic_ticks,monotonic_frequency,available_physical_bytes,pid,parent_pid,process_name,start_utc,working_set_bytes,private_bytes,cpu_seconds,logical_cpu_percent,status')
    while ($true) {
        if (Test-Path -LiteralPath $StopFile -PathType Leaf) {
            $stop = Get-Content -LiteralPath $StopFile -Raw | ConvertFrom-Json
            $stopOwner = [guid]::Empty
            if ([guid]::TryParse([string]$stop.ownerId, [ref]$stopOwner) -and $stopOwner -eq $OwnerId) { break }
        }
        $now = [DateTimeOffset]::UtcNow
        $ticks = [System.Diagnostics.Stopwatch]::GetTimestamp()
        $frequency = [System.Diagnostics.Stopwatch]::Frequency
        $available = [uint64](Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1024
        $processes = @(Get-CimInstance Win32_Process)
        $root = $processes | Where-Object { $_.ProcessId -eq $RootProcessId } | Select-Object -First 1
        if ($null -eq $root) {
            # The operating procedure closes the app before Stop. Once the
            # verified root disappears, record a normal terminal observation.
            $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},,,,,,,,root_exited' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$RootProcessId))
            break
        }
        if (([DateTimeOffset]$root.CreationDate).ToUniversalTime().Ticks -ne $RootStartUtc.ToUniversalTime().Ticks) {
            # The PID exists but belongs to a different process lifetime.
            $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},,,,,,,,root_reused' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$RootProcessId))
            break
        }
        $included = @{ $RootProcessId = $true }
        do {
            $added = $false
            foreach ($entry in $processes) {
                $candidateProcessId = 0
                $candidateParentId = 0
                if (-not [int]::TryParse([string]$entry.ProcessId, [ref]$candidateProcessId) -or
                    -not [int]::TryParse([string]$entry.ParentProcessId, [ref]$candidateParentId)) {
                    # A system-wide CIM snapshot can contain a transient or
                    # provider-generated row without a usable identity. It
                    # cannot be attributed safely, so exclude it rather than
                    # terminating the app's measurement session.
                    continue
                }
                if ($included.ContainsKey($candidateParentId) -and -not $included.ContainsKey($candidateProcessId)) {
                    $included[$candidateProcessId] = $true
                    $added = $true
                }
            }
        } while ($added)
        foreach ($entry in $processes) {
            $processId = 0
            $parentProcessId = 0
            if (-not [int]::TryParse([string]$entry.ProcessId, [ref]$processId) -or
                -not [int]::TryParse([string]$entry.ParentProcessId, [ref]$parentProcessId)) {
                continue
            }
            if (-not $included.ContainsKey($processId)) { continue }
            try {
                $process = Get-Process -Id $processId -ErrorAction Stop
                $start = ([DateTimeOffset]$process.StartTime).ToUniversalTime()
                $snapshotStart = ([DateTimeOffset]$entry.CreationDate).ToUniversalTime()
                # CIM and Process may expose different sub-millisecond precision.
                if ([math]::Abs(($start - $snapshotStart).TotalMilliseconds) -ge 1) {
                    $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},{7},,,,,,,process_reused' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$processId,$parentProcessId))
                    continue
                }
                $cpu = $process.TotalProcessorTime.TotalSeconds
                $key = '{0}:{1}' -f $processId, $start.Ticks
                $percent = ''
                if ($previous.ContainsKey($key)) {
                    $elapsed = ($ticks - $previous[$key].ticks) / [double]$frequency
                    if ($elapsed -gt 0) { $percent = [math]::Round((($cpu - $previous[$key].cpu) / $elapsed) * 100, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
                }
                $previous[$key] = @{ ticks = $ticks; cpu = $cpu }
                $safeName = $process.ProcessName -replace '[^A-Za-z0-9_.-]', '_'
                $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12},{13},ok' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$processId,$parentProcessId,$safeName,$start.ToString('o'),$process.WorkingSet64,$process.PrivateMemorySize64,$cpu.ToString([System.Globalization.CultureInfo]::InvariantCulture),$percent))
            } catch [Microsoft.PowerShell.Commands.ProcessCommandException] {
                if ($_.CategoryInfo.Category -ne [System.Management.Automation.ErrorCategory]::ObjectNotFound) { throw }
                # A child can exit between the CIM snapshot and Get-Process.
                # Record that missed sample; do not stop sampling the app.
                $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},{7},,,,,,,process_exited' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$processId,$parentProcessId))
            } catch [System.InvalidOperationException] {
                $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},{7},,,,,,,process_exited' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$processId,$parentProcessId))
            } catch [System.ComponentModel.Win32Exception] {
                $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},{7},,,,,,,access_denied' -f $RunId,$OwnerId,$now.ToString('o'),$ticks,$frequency,$available,$processId,$parentProcessId))
            }
        }
        Start-Sleep -Seconds $IntervalSeconds
    }
} finally {
    $writer.Dispose()
    $stream.Dispose()
}
