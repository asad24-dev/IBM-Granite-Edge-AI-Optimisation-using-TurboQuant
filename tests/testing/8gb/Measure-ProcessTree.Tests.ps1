$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([System.IO.Path]::GetTempPath()) ('granite-sampler-test-' + [guid]::NewGuid().ToString('N'))
[void][System.IO.Directory]::CreateDirectory($testDirectory)
$owner = [guid]::NewGuid()
$sampler = Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Measure-ProcessTree.ps1'
$output = Join-Path $testDirectory 'samples.csv'
$stop = Join-Path $testDirectory 'stop.json'
$errorFile = Join-Path $testDirectory 'sampler-error.txt'
$start = ([DateTimeOffset](Get-CimInstance Win32_Process -Filter "ProcessId=$PID").CreationDate).ToUniversalTime().ToString('o')
$worker = $null
try {
    $samplerPath = (Resolve-Path -LiteralPath $sampler).Path
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'RemoteSigned', '-File', ('"{0}"' -f $samplerPath),
        '-RootProcessId', $PID, '-RootStartUtc', $start, '-OutputFile', ('"{0}"' -f $output),
        '-StopFile', ('"{0}"' -f $stop), '-OwnerId', $owner, '-RunId', 'TEST-SAMPLER')
    $worker = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardError $errorFile
    Start-Sleep -Seconds 5
    [System.IO.File]::WriteAllText($stop, ('{{"ownerId":"{0}"}}' -f $owner))
    if (-not $worker.WaitForExit(15000)) { throw 'Sampler failed to stop.' }
    $worker.Refresh()
    $workerError = Get-Content -LiteralPath $errorFile -Raw
    if (($null -ne $worker.ExitCode -and $worker.ExitCode -ne 0) -or $workerError) { throw "Sampler failed: $workerError" }
    $rows = @(Import-Csv -LiteralPath $output)
    if ($rows.Count -lt 1 -or @($rows | Where-Object { $_.pid -eq $PID -and $_.status -eq 'ok' }).Count -lt 1) {
        throw 'No successful root-process sample was recorded.'
    }
    if (@($rows | Where-Object { $_.run_id -ne 'TEST-SAMPLER' -or $_.owner_id -ne $owner.ToString('D') }).Count) { throw 'Sample ownership mismatch.' }
    Write-Output 'Process-tree sampler smoke test passed.'
} finally {
    if ($null -ne $worker -and -not $worker.HasExited) { $worker.Kill(); $worker.WaitForExit() }
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
