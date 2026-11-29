$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) ('granite-churn-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testDirectory)
$owner = [guid]::NewGuid()
$output = Join-Path $testDirectory 'samples.csv'
$stop = Join-Path $testDirectory 'stop.json'
$errors = Join-Path $testDirectory 'errors.txt'
$root = $null
$observer = $null
try {
    # A disposable test root repeatedly starts short-lived child processes.
    $program = 'Start-Sleep -Seconds 2; 1..40 | ForEach-Object { & cmd.exe /d /c exit; Start-Sleep -Milliseconds 150 }; Start-Sleep -Seconds 2'
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($program))
    $root = Start-Process powershell.exe -ArgumentList @('-NoProfile','-EncodedCommand',$encoded) -WindowStyle Hidden -PassThru
    $rootInfo = Get-CimInstance Win32_Process -Filter "ProcessId=$($root.Id)"
    if ($null -eq $rootInfo) { throw 'Test root process disappeared before sampling.' }
    $start = ([DateTimeOffset]$rootInfo.CreationDate).ToUniversalTime().ToString('o')
    $sampler = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Measure-ProcessTree.ps1')).Path
    $argsList = @('-NoProfile','-ExecutionPolicy','RemoteSigned','-File',('"{0}"' -f $sampler),
        '-RootProcessId',$root.Id,'-RootStartUtc',$start,'-OutputFile',('"{0}"' -f $output),
        '-StopFile',('"{0}"' -f $stop),'-OwnerId',$owner,'-RunId','CHURN-TEST')
    $observer = Start-Process powershell.exe -ArgumentList $argsList -WindowStyle Hidden -PassThru -RedirectStandardError $errors
    if (-not $root.WaitForExit(30000)) { throw 'Test root did not finish.' }
    if (-not $observer.WaitForExit(15000)) { throw 'Observer did not finish after the test root exited.' }
    $observer.Refresh()
    $errorText = Get-Content -LiteralPath $errors -Raw
    if (($null -ne $observer.ExitCode -and $observer.ExitCode -ne 0) -or $errorText) { throw "Observer failed during process churn: $errorText" }
    $samples = @(Import-Csv -LiteralPath $output)
    if (@($samples | Where-Object { $_.pid -eq $root.Id -and $_.status -eq 'ok' }).Count -lt 2) { throw 'Too few root samples were collected.' }
    if (@($samples | Where-Object { $_.status -eq 'root_exited' }).Count -ne 1) { throw 'The stopped root was not recorded as a normal exit.' }
    if (@($samples | Where-Object { $_.status -eq 'root_reused' }).Count) { throw 'A normal root exit was mislabeled as PID reuse.' }
    Write-Output "Process-churn check passed with $($samples.Count) rows."
} finally {
    if ($null -ne $observer -and -not $observer.HasExited) { $observer.Kill(); $observer.WaitForExit() }
    if ($null -ne $root -and -not $root.HasExited) { $root.Kill(); $root.WaitForExit() }
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
