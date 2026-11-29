$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) ('granite-malformed-process-row-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testDirectory)
$output = Join-Path $testDirectory 'samples.csv'
$stop = Join-Path $testDirectory 'stop.json'
$owner = [guid]::NewGuid()

try {
    $rootProcess = Get-Process -Id $PID
    $rootStart = ([DateTimeOffset]$rootProcess.StartTime).ToUniversalTime()
    $rootRow = [pscustomobject]@{
        ProcessId = $PID
        ParentProcessId = 1
        CreationDate = $rootStart
    }
    $malformedRow = [pscustomobject]@{
        ProcessId = 999999
        ParentProcessId = $null
        CreationDate = [DateTimeOffset]::UtcNow
    }

    function Get-CimInstance {
        param([string] $ClassName)
        if ($ClassName -eq 'Win32_OperatingSystem') {
            # End the test after the first complete snapshot.
            @{ ownerId = $owner } | ConvertTo-Json -Compress | Set-Content -LiteralPath $stop -Encoding UTF8
            return [pscustomobject]@{ FreePhysicalMemory = 1024 }
        }
        if ($ClassName -eq 'Win32_Process') { return @($rootRow, $malformedRow) }
        throw "Unexpected CIM class: $ClassName"
    }

    $sampler = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Measure-ProcessTree.ps1')).Path
    & $sampler -RootProcessId $PID -RootStartUtc $rootStart -OutputFile $output -StopFile $stop -OwnerId $owner -RunId 'MALFORMED-ROW-TEST'

    $rows = @(Import-Csv -LiteralPath $output)
    if (@($rows | Where-Object { $_.pid -eq $PID -and $_.status -eq 'ok' }).Count -ne 1) {
        throw 'The valid root process was not sampled exactly once.'
    }
    if (@($rows | Where-Object { $_.pid -eq '999999' }).Count) {
        throw 'A malformed process row was attributed to the measured process tree.'
    }
    Write-Output 'Malformed process-row check passed.'
} finally {
    Remove-Item Function:\Get-CimInstance -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
