#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '../../..'
Add-Type -Path (Join-Path $root 'experiments/scripts/8gb-windows-laptop/NativeResidencyMemory.cs')

$process = [Diagnostics.Process]::GetCurrentProcess()
$snapshot = [NativeResidencyMemory]::Read($process)
if ($snapshot.WorkingSetBytes -le 0 -or $snapshot.PrivateWorkingSetBytes -le 0 -or
    $snapshot.PrivateWorkingSetBytes -gt $snapshot.WorkingSetBytes -or
    $snapshot.PrivateCommitBytes -le 0) {
    throw 'Process memory counters are inconsistent.'
}

# Use a disposable child rather than trimming the PowerShell process or an app.
$child = Start-Process -FilePath (Get-Process -Id $PID).Path -ArgumentList '-NoProfile', '-Command', 'Start-Sleep -Seconds 30' -PassThru -WindowStyle Hidden
try {
    $null = [NativeResidencyMemory]::Read($child)
    [NativeResidencyMemory]::ClearWorkingSet($child)
    $after = [NativeResidencyMemory]::Read($child)
    if ($after.PrivateWorkingSetBytes -gt $after.WorkingSetBytes) { throw 'Invalid counters after trimming.' }
} finally {
    if (!$child.HasExited) { $child.Kill(); $child.WaitForExit() }
    $child.Dispose()
}
Write-Output 'PASS: private working-set counters and owned-child working-set trim.'

# Exercise the actual health loop and HTTP helpers without loading a model.
$scripts = Join-Path $root 'experiments/scripts/8gb-windows-laptop'
foreach ($name in 'NativeMemoryStudy','NativeRepackResidency') {
    $path = Join-Path $scripts "Invoke-$name.ps1"
    $tree = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$null)
    foreach ($fn in $tree.FindAll({
        param($node)
        $node -is [Management.Automation.Language.FunctionDefinitionAst] -and
            $node.Name -in 'Wait-Observed','Request-Json','Wait-ResidencyHealth'
    }, $true)) {
        . ([scriptblock]::Create($fn.Extent.Text))
    }
}
$script:phase = 'load'
$script:clock = [Diagnostics.Stopwatch]::StartNew()
$script:sampleFailure = $null
function Sample-Now {
    if ($script:sampleFailure) { throw $script:sampleFailure }
}
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
$listener.Start()
$worker = [PowerShell]::Create()
$handler = [Net.Http.SocketsHttpHandler]::new()
$handler.UseProxy = $false
$client = [Net.Http.HttpClient]::new($handler)
$client.BaseAddress = [uri]"http://127.0.0.1:$($listener.LocalEndpoint.Port)/"
try {
    # Hold the first connection past the probe timeout, then report busy and ready.
    $null = $worker.AddScript({
        param($listener)
        foreach ($status in 'slow','503 Service Unavailable','200 OK') {
            $connection = $listener.AcceptTcpClient()
            try {
                $stream = $connection.GetStream()
                $reader = [IO.StreamReader]::new($stream)
                if ($reader.ReadLine() -notmatch '^GET /health ') { throw 'Unexpected endpoint' }
                while ($reader.ReadLine()) {}
                if ($status -eq 'slow') {
                    Start-Sleep -Milliseconds 1400
                    continue
                }
                $body = if ($status.StartsWith('200')) {'{"status":"ok"}'} else {'{}'}
                $headers = "HTTP/1.1 $status`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
                $bytes = [Text.Encoding]::ASCII.GetBytes($headers + $body)
                $stream.Write($bytes, 0, $bytes.Length)
            } finally { $connection.Dispose() }
        }
    }).AddArgument($listener)
    $pending = $worker.BeginInvoke()
    Wait-ResidencyHealth $script:clock.Elapsed.TotalSeconds
    $null = $worker.EndInvoke($pending)
    if ($worker.HadErrors) { throw $worker.Streams.Error[0] }
} finally {
    $listener.Stop()
    $client.Dispose()
    $worker.Dispose()
}
Write-Output 'PASS: slow health probe, HTTP 503 and eventual readiness.'

function Request-Json {
    $script:attempts++
    if ($script:attempts -eq 1) { throw $script:probeError }
    return @{ status='ok' }
}
foreach ($script:probeError in 'deadline:load', [OperationCanceledException]::new('A task was canceled')) {
    $script:attempts = 0
    Wait-ResidencyHealth $script:clock.Elapsed.TotalSeconds
    if ($script:attempts -ne 2) { throw 'Expected a retry' }
}
foreach ($script:probeError in 'memory_floor_below_512_MiB','server_exited:1','AC power lost','Invalid resident counters','Counter failure') {
    $script:attempts = 0
    try { Wait-ResidencyHealth $script:clock.Elapsed.TotalSeconds } catch {
        if ($_.Exception.Message -cne $script:probeError) { throw }
    }
    if ($script:attempts -ne 1) { throw 'Safety failure was retried' }
}
try { Wait-ResidencyHealth ($script:clock.Elapsed.TotalSeconds - 30) } catch {
    if ($_.Exception.Message -cne 'deadline:startup_30_seconds') { throw }
    Write-Output 'PASS: both timeout paths, safety failures and startup deadline.'
    return
}
throw 'Expired startup deadline was accepted'
