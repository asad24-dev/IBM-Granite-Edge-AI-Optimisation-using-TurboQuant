$ErrorActionPreference = 'Stop'
$directory = Join-Path ([IO.Path]::GetTempPath()) ('granite-control-test-' + [guid]::NewGuid().ToString('N'))
$oldLocalAppData = $env:LOCALAPPDATA
[void][IO.Directory]::CreateDirectory($directory)
$env:LOCALAPPDATA = $directory
function Get-AppxPackage { param([string] $Name) [pscustomobject]@{ Version='1.0.5.2'; InstallLocation=$directory; PackageFamilyName='test-family' } }
function Get-CimInstance { param([string] $ClassName) if ($ClassName -eq 'Win32_OperatingSystem') { [pscustomobject]@{ FreePhysicalMemory=1000; TotalVisibleMemorySize=2000 } } }
$script = Join-Path $PSScriptRoot '../../../scripts/testing/8gb/Experiment.ps1'
$results = Join-Path $directory 'results'
try {
    # Exercise real Windows PowerShell -File parameter binding without creating a session.
    # An absent package or absent run is expected; failing in Join-Path is not.
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $defaultOutput = & powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File $script -Action Stop -RunId ('TEST-NO-SESSION-' + [guid]::NewGuid().ToString('N')) 2>&1
    $defaultExit = $LASTEXITCODE
    $ErrorActionPreference = $oldPreference
    $defaultText = $defaultOutput | Out-String
    if ($defaultExit -eq 0 -or $defaultText -notmatch 'Exactly one installed experiment package|The run session file is missing|Close the experimental Granite app') {
        throw "Default results path did not reach the expected session checks: $defaultText"
    }
    & $script -Action Start -RunId TEST-001 -ContextTokens 2048 -ResultsRoot $results
    $marker = Join-Path $directory 'Packages/test-family/LocalState/Granite8gbMeasurement/active-session.json'
    if (-not (Test-Path -LiteralPath $marker)) { throw 'Missing activation marker.' }
    $duplicateRejected = $false
    try { & $script -Action Start -RunId TEST-001 -ContextTokens 2048 -ResultsRoot $results } catch { $duplicateRejected = $true }
    if (-not $duplicateRejected) { throw 'Duplicate run was not rejected.' }
    $sessionPath = Join-Path $results 'TEST-001/session.json'
    $originalSession = Get-Content -LiteralPath $sessionPath -Raw
    $recordedSession = $originalSession | ConvertFrom-Json
    if ($recordedSession.schemaVersion -ne 2 -or @($recordedSession.harnessScriptSha256.PSObject.Properties).Count -ne 4) {
        throw 'Harness provenance hashes were not recorded.'
    }
    $preflight = Get-Content -LiteralPath (Join-Path $results 'TEST-001/preflight.json') -Raw | ConvertFrom-Json
    if ($preflight.schemaVersion -ne 2 -or $preflight.logicalProcessorCount -lt 1) { throw 'Preflight environment metadata was not recorded.' }
    $incompleteSession = $originalSession | ConvertFrom-Json
    $incompleteSession.monitorPid = $null
    $incompleteSession.monitorStartUtc = $null
    $incompleteSession | ConvertTo-Json | Set-Content -LiteralPath $sessionPath -Encoding UTF8
    $incompleteRejected = $false
    try { & $script -Action Stop -RunId TEST-001 -ResultsRoot $results } catch { $incompleteRejected = $true }
    if (-not $incompleteRejected -or -not (Test-Path -LiteralPath $marker)) { throw 'Incomplete monitor identity was not safely retained.' }
    $originalSession | Set-Content -LiteralPath $sessionPath -Encoding UTF8
    $originalMetadata = $originalSession | ConvertFrom-Json
    $watcher = Get-Process -Id $originalMetadata.monitorPid -ErrorAction SilentlyContinue
    if ($null -ne $watcher -and -not $watcher.WaitForExit(15000)) { throw 'Test watcher did not stop.' }
    @{ownerId=[guid]::NewGuid().ToString('D'); status='sampler_exited'} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $results 'TEST-001/monitor-status.json') -Encoding UTF8
    & $script -Action Stop -RunId TEST-001 -ResultsRoot $results
    if (Test-Path -LiteralPath $marker) { throw 'Activation marker remained after stop.' }
    $summary = Get-Content -LiteralPath (Join-Path $results 'TEST-001/summary.json') -Raw | ConvertFrom-Json
    if ($summary.schemaVersion -ne 2 -or $summary.runId -ne 'TEST-001' -or $summary.contextTokens -ne 2048 -or $summary.eventCount -ne 0) { throw 'Unexpected summary.' }
    if ($summary.workloadProfile -ne 'unspecified' -or $summary.promptSuiteId -ne 'unspecified') { throw 'Default protocol identifiers were not retained.' }
    if ('events_missing' -notin $summary.issues -or 'samples_missing' -notin $summary.issues) { throw 'Missing evidence was not flagged.' }
    if ('monitor_status_owner_mismatch' -notin $summary.issues -or $summary.monitorStatus -ne 'missing') { throw 'Foreign monitor status was accepted.' }

    & $script -Action Start -RunId TEST-002 -ContextTokens 4096 -ResultsRoot $results
    $active = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
    $eventFile = Join-Path (Split-Path $marker) ('events-{0}.jsonl' -f $active.ownerId)
    $eventLines = @("{`"runId`":`"OTHER`",`"ownerId`":`"$($active.ownerId)`"}", '{bad',
        "{`"runId`":`"TEST-002`",`"ownerId`":`"$($active.ownerId)`"}")
    $sequence = 0
    foreach ($name in @('model_inspection_started', 'model_inspection_started', 'model_fit_configuration')) {
        $sequence++
        $eventLines += (@{ schemaVersion=1; runId='TEST-002'; ownerId=$active.ownerId; eventName=$name;
            sequence=$sequence; utc='2026-01-01T00:00:00Z'; monotonicTicks=$sequence; monotonicFrequency=1;
            processId=10; prompt=$null; outcome=$null; contextTokens=2048; modelSha256=$null } | ConvertTo-Json -Compress)
    }
    $eventLines += (@{ schemaVersion=1; runId='TEST-002'; ownerId=$active.ownerId; eventName='prompt_accepted';
        sequence='bad'; utc='2026-01-01T00:00:00Z'; monotonicTicks=1; monotonicFrequency=1;
        processId=10; prompt=1; outcome=$null; contextTokens=$null; modelSha256=$null } | ConvertTo-Json -Compress)
    [IO.File]::WriteAllLines($eventFile, [string[]]$eventLines)
    $samplePath = Join-Path $results 'TEST-002/samples.csv'
    @(
        'run_id,owner_id,utc,monotonic_ticks,monotonic_frequency,available_physical_bytes,pid,parent_pid,process_name,start_utc,working_set_bytes,private_bytes,cpu_seconds,logical_cpu_percent,status'
        "TEST-002,$($active.ownerId),2026-01-01T00:00:00Z,1,1,1000,11,10,llama-server,2026-01-01T00:00:00Z,100,50,1,,ok"
        "TEST-002,$($active.ownerId),2026-01-01T00:00:00Z,1,1,1000,12,10,llama-server,2026-01-01T00:00:00Z,100,50,1,,ok"
        "TEST-002,$($active.ownerId),2026-01-01T00:00:01Z,2,1,bad,13,10,llama-server,2026-01-01T00:00:00Z,100,50,1,,ok"
    ) | Set-Content -LiteralPath $samplePath -Encoding UTF8
    & $script -Action Stop -RunId TEST-002 -ResultsRoot $results
    $summary = Get-Content -LiteralPath (Join-Path $results 'TEST-002/summary.json') -Raw | ConvertFrom-Json
    if ('event_owner_mismatch' -notin $summary.issues -or 'event_invalid_or_incomplete_json' -notin $summary.issues) { throw 'Foreign or truncated event was not flagged.' }
    if ('event_schema_incomplete_or_invalid' -notin $summary.issues) { throw 'An incomplete event was not flagged.' }
    if ($summary.eventCount -ne 3) { throw 'Invalid events were accepted or valid events were lost.' }
    if ('overlapping_model_inspection_started' -notin $summary.issues -or 'incomplete_model_inspection_started' -notin $summary.issues) { throw 'Overlapping or incomplete stages were not flagged.' }
    if ('fit_context_differs_from_session' -notin $summary.issues) { throw 'A fit context different from the session selection was not flagged.' }
    if ('sample_numeric_values_invalid' -notin $summary.issues) { throw 'An invalid memory sample was not flagged.' }
    if ($summary.processSampleRows -ne 3 -or $summary.snapshotCount -ne 2) { throw 'Process rows and sampling snapshots were not distinguished.' }

    & $script -Action Start -RunId TEST-003 -ContextTokens 2048 -WorkloadProfile clean-start-v1 -PromptSuiteId baseline-v1 -ResultsRoot $results
    $active = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
    $eventFile = Join-Path (Split-Path $marker) ('events-{0}.jsonl' -f $active.ownerId)
    $timedEvents = @()
    $sequence = 0
    foreach ($item in @(@('prompt_accepted', 10), @('first_response_text', 12), @('response_completed', 15))) {
        $sequence++
        $timedEvents += (@{ schemaVersion=1; runId='TEST-003'; ownerId=$active.ownerId; eventName=$item[0];
            sequence=$sequence; utc='2026-01-01T00:00:00Z'; monotonicTicks=$item[1]; monotonicFrequency=1;
            processId=10; prompt=1; outcome=$null; contextTokens=$null; modelSha256=$null } | ConvertTo-Json -Compress)
    }
    [IO.File]::WriteAllLines($eventFile, [string[]]$timedEvents)
    $samplePath = Join-Path $results 'TEST-003/samples.csv'
    @(
        'run_id,owner_id,utc,monotonic_ticks,monotonic_frequency,available_physical_bytes,pid,parent_pid,process_name,start_utc,working_set_bytes,private_bytes,cpu_seconds,logical_cpu_percent,status'
        "TEST-003,$($active.ownerId),2026-01-01T00:00:00Z,10,1,900,20,10,llama-server,2025-12-31T23:59:59Z,500,300,1,,ok"
    ) | Set-Content -LiteralPath $samplePath -Encoding UTF8
    & $script -Action Stop -RunId TEST-003 -ResultsRoot $results
    $summary = Get-Content -LiteralPath (Join-Path $results 'TEST-003/summary.json') -Raw | ConvertFrom-Json
    if ($summary.workloadProfile -ne 'clean-start-v1' -or $summary.promptSuiteId -ne 'baseline-v1') { throw 'Protocol identifiers were not propagated.' }
    if ($summary.promptMeasurements.Count -ne 1 -or $summary.promptMeasurements[0].timeToFirstTextMs -ne 2000 -or
        $summary.promptMeasurements[0].totalMs -ne 5000 -or $summary.promptMeasurements[0].terminalEvent -ne 'response_completed') {
        throw 'Monotonic prompt duration calculation was incorrect.'
    }
    if ($summary.promptMeasurements[0].processAttribution -ne 'single_server_observed' -or
        $summary.promptMeasurements[0].sampledPeakServerWorkingSetBytes -ne 500 -or
        $summary.promptMeasurements[0].sampledMinimumAvailableBytes -ne 900) {
        throw 'Prompt-window process and memory measurements were incorrect.'
    }

    & $script -Action Start -RunId TEST-004 -ContextTokens 2048 -ResultsRoot $results
    $samplePath = Join-Path $results 'TEST-004/samples.csv'
    @('wrong_column', 'incomplete') | Set-Content -LiteralPath $samplePath -Encoding UTF8
    & $script -Action Stop -RunId TEST-004 -ResultsRoot $results
    $summary = Get-Content -LiteralPath (Join-Path $results 'TEST-004/summary.json') -Raw | ConvertFrom-Json
    if ('samples_invalid' -notin $summary.issues -or 'no_valid_samples' -notin $summary.issues) {
        throw 'A sample file with missing columns was not safely flagged.'
    }
    Write-Output 'Experiment start/stop control checks passed.'
} finally {
    $env:LOCALAPPDATA = $oldLocalAppData
    Remove-Item -LiteralPath $directory -Recurse -Force
}
