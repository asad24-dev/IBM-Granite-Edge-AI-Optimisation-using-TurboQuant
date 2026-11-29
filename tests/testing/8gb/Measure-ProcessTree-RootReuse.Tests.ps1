$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) ('granite-root-reuse-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testDirectory)
$owner = [guid]::NewGuid()
$output = Join-Path $testDirectory 'samples.csv'
$stop = Join-Path $testDirectory 'stop.json'
$errors = Join-Path $testDirectory 'errors.txt'
$observer = $null
try {
    $root = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
    if ($null -eq $root) { throw 'The test root process could not be inspected.' }
    $wrongStart = ([DateTimeOffset]$root.CreationDate).ToUniversalTime().AddSeconds(1).ToString('o')
    $sampler = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Measure-ProcessTree.ps1')).Path
    $arguments = @('-NoProfile','-ExecutionPolicy','RemoteSigned','-File',('"{0}"' -f $sampler),
        '-RootProcessId',$PID,'-RootStartUtc',$wrongStart,'-OutputFile',('"{0}"' -f $output),
        '-StopFile',('"{0}"' -f $stop),'-OwnerId',$owner,'-RunId','ROOT-REUSE-TEST')
    $observer = Start-Process powershell.exe -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardError $errors
    if (-not $observer.WaitForExit(15000)) { throw 'Sampler did not reject the mismatched process lifetime.' }
    $observer.Refresh()
    $errorText = Get-Content -LiteralPath $errors -Raw
    if (($null -ne $observer.ExitCode -and $observer.ExitCode -ne 0) -or $errorText) { throw "Sampler failed: $errorText" }
    $rows = @(Import-Csv -LiteralPath $output)
    if (@($rows | Where-Object { $_.pid -eq $PID -and $_.status -eq 'root_reused' }).Count -ne 1) {
        throw 'A mismatched root process lifetime was not labeled as PID reuse.'
    }
    if (@($rows | Where-Object { $_.status -eq 'root_exited' }).Count) { throw 'PID reuse was mislabeled as normal app exit.' }
    Write-Output 'Root PID reuse check passed.'
} finally {
    if ($null -ne $observer -and -not $observer.HasExited) { $observer.Kill(); $observer.WaitForExit() }
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
