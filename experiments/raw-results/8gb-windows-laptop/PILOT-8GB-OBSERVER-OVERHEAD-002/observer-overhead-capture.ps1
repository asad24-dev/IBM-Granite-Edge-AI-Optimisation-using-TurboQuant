param([int]$ObserverPid, [string]$OutputPath, [string]$StopPath)
$ErrorActionPreference = 'Stop'
$stream = [IO.File]::Open($OutputPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
$writer = [IO.StreamWriter]::new($stream)
$writer.AutoFlush = $true
$watch = [Diagnostics.Stopwatch]::StartNew()
try {
    $proc = Get-Process -Id $ObserverPid -ErrorAction Stop
    $start = $proc.StartTime.ToUniversalTime()
    $writer.WriteLine('utc,elapsed_seconds,pid,start_utc,working_set_bytes,private_bytes,cpu_seconds,status')
    while (-not (Test-Path -LiteralPath $StopPath)) {
        try {
            $proc.Refresh()
            if ($proc.HasExited -or $proc.StartTime.ToUniversalTime() -ne $start) { break }
            $writer.WriteLine(('{0},{1},{2},{3},{4},{5},{6},ok' -f [DateTimeOffset]::UtcNow.ToString('o'),$watch.Elapsed.TotalSeconds.ToString('F3',[Globalization.CultureInfo]::InvariantCulture),$ObserverPid,$start.ToString('o'),$proc.WorkingSet64,$proc.PrivateMemorySize64,$proc.TotalProcessorTime.TotalSeconds.ToString([Globalization.CultureInfo]::InvariantCulture)))
        } catch { $writer.WriteLine(('{0},{1},{2},{3},,,,unavailable' -f [DateTimeOffset]::UtcNow.ToString('o'),$watch.Elapsed.TotalSeconds.ToString('F3',[Globalization.CultureInfo]::InvariantCulture),$ObserverPid,$start.ToString('o'))); break }
        Start-Sleep -Seconds 1
    }
} finally { $writer.Dispose(); $stream.Dispose() }
