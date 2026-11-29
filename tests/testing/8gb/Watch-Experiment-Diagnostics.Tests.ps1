$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) ('granite-watch-diagnostic-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testDirectory)
$owner = [guid]::NewGuid()
$events = Join-Path $testDirectory 'events.jsonl'
$status = Join-Path $testDirectory 'status.json'
$samples = Join-Path $testDirectory 'samples.csv'
$stop = Join-Path $testDirectory 'stop.json'
$watcher = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Watch-Experiment.ps1')).Path
$worker = $null
try {
    @{ eventName='app_started'; runId='DIAGNOSTIC-TEST'; ownerId=$owner.ToString('D');
       processId=2147483647; utc=[DateTimeOffset]::UtcNow.ToString('o') } |
       ConvertTo-Json -Compress | Set-Content -LiteralPath $events -Encoding UTF8
    $argsList = @('-NoProfile','-ExecutionPolicy','RemoteSigned','-File',('"{0}"' -f $watcher),
        '-RunId','DIAGNOSTIC-TEST','-OwnerId',$owner,'-EventFile',('"{0}"' -f $events),
        '-ExpectedExecutable',('"{0}"' -f (Join-Path $testDirectory 'unused.exe')),
        '-SampleFile',('"{0}"' -f $samples),'-StopFile',('"{0}"' -f $stop),'-StatusFile',('"{0}"' -f $status))
    $worker = Start-Process powershell.exe -ArgumentList $argsList -WindowStyle Hidden -PassThru
    if (-not $worker.WaitForExit(15000)) { throw 'Diagnostic watcher did not stop.' }
    $result = Get-Content -LiteralPath $status -Raw | ConvertFrom-Json
    if ($result.ownerId -ne $owner.ToString('D') -or $result.status -notlike 'error:*' -or
        [string]::IsNullOrWhiteSpace([string]$result.errorId) -or
        [string]::IsNullOrWhiteSpace([string]$result.scriptName) -or [int]$result.line -le 0) {
        throw 'Watcher failure did not retain the expected bounded diagnostic fields.'
    }
    Write-Output 'Watcher diagnostic check passed.'
} finally {
    if ($null -ne $worker -and -not $worker.HasExited) { $worker.Kill(); $worker.WaitForExit() }
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
