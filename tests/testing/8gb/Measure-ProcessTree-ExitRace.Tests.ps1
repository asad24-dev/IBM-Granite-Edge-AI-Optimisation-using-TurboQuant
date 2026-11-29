$ErrorActionPreference = 'Stop'
$testDirectory = Join-Path ([IO.Path]::GetTempPath()) ('granite-exit-race-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testDirectory)
$owner = [guid]::NewGuid()
$rootStart = (Microsoft.PowerShell.Management\Get-Process -Id $PID).StartTime.ToUniversalTime()
$samplePath = Join-Path $testDirectory 'samples.csv'
$stopPath = Join-Path $testDirectory 'stop.json'
$sampler = Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Measure-ProcessTree.ps1'

function Get-CimInstance {
    param([string] $ClassName)
    if ($ClassName -eq 'Win32_OperatingSystem') { return [pscustomobject]@{ FreePhysicalMemory = 1024 } }
    if ($ClassName -eq 'Win32_Process') {
        return @(
            [pscustomobject]@{ ProcessId = $PID; ParentProcessId = 0; CreationDate = $rootStart },
            [pscustomobject]@{ ProcessId = 2147483647; ParentProcessId = $PID; CreationDate = $rootStart }
        )
    }
    throw 'Unexpected CIM query.'
}

function Get-Process {
    [CmdletBinding()]
    param([int] $Id)
    Microsoft.PowerShell.Management\Get-Process -Id $Id -ErrorAction Stop
}

function Start-Sleep {
    param([int] $Seconds)
    [IO.File]::WriteAllText($stopPath, ('{{"ownerId":"{0}"}}' -f $owner))
}

try {
    & $sampler -RootProcessId $PID -RootStartUtc $rootStart -OutputFile $samplePath -StopFile $stopPath -OwnerId $owner -RunId 'EXIT-RACE-TEST'
    $rows = @(Import-Csv -LiteralPath $samplePath)
    if (@($rows | Where-Object { $_.pid -eq $PID -and $_.status -eq 'ok' }).Count -ne 1 -or
        @($rows | Where-Object { $_.pid -eq '2147483647' -and $_.status -eq 'process_exited' }).Count -ne 1) {
        throw 'An exited child was not recorded without interrupting the root sample.'
    }
    Write-Output 'Exited-child process race check passed.'
} finally {
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
