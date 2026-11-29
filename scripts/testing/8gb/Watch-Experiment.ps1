[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $RunId,
    [Parameter(Mandatory)][guid] $OwnerId,
    [Parameter(Mandatory)][string] $EventFile,
    [Parameter(Mandatory)][string] $ExpectedExecutable,
    [Parameter(Mandatory)][string] $SampleFile,
    [Parameter(Mandatory)][string] $StopFile,
    [Parameter(Mandatory)][string] $StatusFile
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Write-Status([string] $Status) {
    @{ ownerId = $OwnerId.ToString('D'); status = $Status; utc = [DateTimeOffset]::UtcNow.ToString('o') } |
        ConvertTo-Json -Compress | Set-Content -LiteralPath $StatusFile -Encoding UTF8
}
try {
    Write-Status 'waiting_for_app'
    while ($true) {
        if (Test-Path -LiteralPath $StopFile -PathType Leaf) {
            $request = Get-Content -LiteralPath $StopFile -Raw | ConvertFrom-Json
            if ([string]$request.ownerId -eq $OwnerId.ToString('D')) { Write-Status 'stopped_before_app'; exit 0 }
        }
        if (Test-Path -LiteralPath $EventFile -PathType Leaf) {
            # The app may be appending a line at this instant; retry rather than
            # treating an incomplete JSON line as a permanent monitoring failure.
            try { $events = @(Get-Content -LiteralPath $EventFile | ForEach-Object { $_ | ConvertFrom-Json }) }
            catch { Start-Sleep -Seconds 1; continue }
            $started = @($events | Where-Object {
                $_.eventName -eq 'app_started' -and $_.runId -ceq $RunId -and $_.ownerId -eq $OwnerId.ToString('D')
            })
            if ($started.Count -gt 1) { throw 'Multiple app processes claimed the session.' }
            if ($started.Count -eq 1) {
                $processId = [int]$started[0].processId
                $process = Get-CimInstance Win32_Process -Filter "ProcessId=$processId"
                if ($null -eq $process -or -not [string]::Equals([string]$process.ExecutablePath, $ExpectedExecutable, [StringComparison]::OrdinalIgnoreCase)) {
                    throw 'The recorded app process could not be verified against the installed experiment package.'
                }
                $start = ([DateTimeOffset]$process.CreationDate).ToUniversalTime()
                if ($start -gt [DateTimeOffset]$started[0].utc) { throw 'The app PID appears to have been reused.' }
                Write-Status 'sampling'
                & (Join-Path $PSScriptRoot 'Measure-ProcessTree.ps1') -RootProcessId $processId -RootStartUtc $start -OutputFile $SampleFile -StopFile $StopFile -OwnerId $OwnerId -RunId $RunId
                Write-Status 'sampler_exited'
                exit 0
            }
        }
        Start-Sleep -Seconds 1
    }
} catch {
    # Record only bounded diagnostic identifiers, not error messages, command
    # lines, prompts, response contents, or absolute paths.
    $safeId = ([string]$_.FullyQualifiedErrorId -replace '[^A-Za-z0-9_.-]', '_')
    if ($safeId.Length -gt 160) { $safeId = $safeId.Substring(0, 160) }
    $safeScript = [IO.Path]::GetFileName([string]$_.InvocationInfo.ScriptName)
    $safeScript = $safeScript -replace '[^A-Za-z0-9_.-]', '_'
    @{ ownerId = $OwnerId.ToString('D'); status = ('error:' + $_.Exception.GetType().Name);
       utc = [DateTimeOffset]::UtcNow.ToString('o'); errorId = $safeId;
       scriptName = $safeScript; line = $_.InvocationInfo.ScriptLineNumber } |
        ConvertTo-Json -Compress | Set-Content -LiteralPath $StatusFile -Encoding UTF8
    exit 1
}
