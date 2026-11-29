[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Start', 'Stop')][string] $Action,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$')][string] $RunId,
    [ValidateSet(2048, 4096)][int] $ContextTokens = 4096,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$')][string] $WorkloadProfile = 'unspecified',
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$')][string] $PromptSuiteId = 'unspecified',
    [string] $ResultsRoot
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (-not $PSBoundParameters.ContainsKey('ResultsRoot')) {
    $ResultsRoot = Join-Path $PSScriptRoot '../../../experiments/raw-results/8gb-windows-laptop'
}
Import-Module (Join-Path $PSScriptRoot 'SessionOwnership.psm1') -Force
$packages = @(Get-AppxPackage -Name 'GraniteEdgeAI.Asad.Context2048Experiment')
if ($packages.Count -ne 1 -or [version]$packages[0].Version -ne [version]'1.0.5.2') {
    throw 'Exactly one installed experiment package version 1.0.5.2 is required.'
}
$package = $packages[0]
$expectedExecutable = Join-Path $package.InstallLocation 'IBM Granite with TurboQuant (Intel).exe'
$sessionDir = Join-Path $env:LOCALAPPDATA (Join-Path 'Packages' (Join-Path $package.PackageFamilyName 'LocalState\Granite8gbMeasurement'))
$root = [System.IO.Path]::GetFullPath($ResultsRoot)
$runDir = Join-Path $root $RunId
$sessionFile = Join-Path $runDir 'session.json'
$stopFile = Join-Path $runDir 'stop-request.json'
$statusFile = Join-Path $runDir 'monitor-status.json'

function Assert-AppClosed {
    $running = @(Get-CimInstance Win32_Process | Where-Object {
        [string]::Equals([string]$_.ExecutablePath, $expectedExecutable, [StringComparison]::OrdinalIgnoreCase)
    })
    if ($running.Count -ne 0) { throw 'Close the experimental Granite app before starting or stopping a measurement session.' }
}

if ($Action -eq 'Start') {
    Assert-AppClosed
    if (Test-Path -LiteralPath $runDir) { throw 'This run directory already exists; choose a new run ID.' }
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    if ($null -eq $os -or $null -eq $os.FreePhysicalMemory -or $null -eq $os.TotalVisibleMemorySize) {
        throw 'A preflight physical-memory observation could not be obtained.'
    }
    $computerSystem = try { Get-CimInstance -ClassName Win32_ComputerSystem } catch { $null }
    $processors = try { @(Get-CimInstance -ClassName Win32_Processor) } catch { @() }
    $preflight = [ordered]@{ schemaVersion=2; observedUtc=[DateTimeOffset]::UtcNow.ToString('o');
        availablePhysicalBytes=([uint64]$os.FreePhysicalMemory * 1024);
        totalVisiblePhysicalBytes=([uint64]$os.TotalVisibleMemorySize * 1024);
        osCaption=if ($null -ne $os.PSObject.Properties['Caption']) { [string]$os.Caption } else { $null };
        osVersion=if ($null -ne $os.PSObject.Properties['Version']) { [string]$os.Version } else { [Environment]::OSVersion.Version.ToString() };
        osBuildNumber=if ($null -ne $os.PSObject.Properties['BuildNumber']) { [string]$os.BuildNumber } else { [Environment]::OSVersion.Version.Build.ToString() };
        deviceManufacturer=if ($null -ne $computerSystem -and $null -ne $computerSystem.PSObject.Properties['Manufacturer']) { [string]$computerSystem.Manufacturer } else { $null };
        deviceModel=if ($null -ne $computerSystem -and $null -ne $computerSystem.PSObject.Properties['Model']) { [string]$computerSystem.Model } else { $null };
        logicalProcessorCount=[Environment]::ProcessorCount;
        processorNames=@($processors | ForEach-Object { if ($null -ne $_.PSObject.Properties['Name']) { [string]$_.Name } } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) }
    [void][System.IO.Directory]::CreateDirectory($sessionDir)
    if (Test-Path -LiteralPath (Join-Path $sessionDir 'active-session.json')) { throw 'An existing session must be resolved before starting another.' }
    [void][System.IO.Directory]::CreateDirectory($runDir)
    $preflight | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runDir 'preflight.json') -Encoding UTF8
    $session = Start-GraniteSessionOwnership -SessionDirectory $sessionDir -RunId $RunId -ContextTokens $ContextTokens
    $eventFile = Join-Path $sessionDir ('events-{0}.jsonl' -f $session.ownerId)
    $watcher = Join-Path $PSScriptRoot 'Watch-Experiment.ps1'
    $sampleFile = Join-Path $runDir 'samples.csv'
    $scriptFiles = @('Experiment.ps1','SessionOwnership.psm1','Watch-Experiment.ps1','Measure-ProcessTree.ps1')
    $scriptHashes = [ordered]@{}
    foreach ($scriptName in $scriptFiles) {
        $scriptHashes[$scriptName] = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $PSScriptRoot $scriptName)).Hash
    }
    $metadata = [ordered]@{ schemaVersion=2; runId=$RunId; ownerId=$session.ownerId; contextTokens=$ContextTokens;
        workloadProfile=$WorkloadProfile; promptSuiteId=$PromptSuiteId;
        createdUtc=$session.createdUtc; monitorPid=$null; monitorStartUtc=$null; packageVersion='1.0.5.2';
        packageFamilyName=[string]$package.PackageFamilyName;
        installedExecutableSha256=if (Test-Path -LiteralPath $expectedExecutable -PathType Leaf) { (Get-FileHash -Algorithm SHA256 -LiteralPath $expectedExecutable).Hash } else { $null };
        harnessScriptSha256=$scriptHashes }
    $metadata | ConvertTo-Json | Set-Content -LiteralPath $sessionFile -Encoding UTF8
    $argsList = @('-NoProfile','-ExecutionPolicy','RemoteSigned','-File', ('"{0}"' -f $watcher),
        '-RunId', $RunId, '-OwnerId', $session.ownerId, '-EventFile', ('"{0}"' -f $eventFile),
        '-ExpectedExecutable', ('"{0}"' -f $expectedExecutable), '-SampleFile', ('"{0}"' -f $sampleFile),
        '-StopFile', ('"{0}"' -f $stopFile), '-StatusFile', ('"{0}"' -f $statusFile))
    $monitor = Start-Process -FilePath 'powershell.exe' -ArgumentList $argsList -WindowStyle Hidden -PassThru
    $metadata.monitorPid = $monitor.Id
    $metadata.monitorStartUtc = $monitor.StartTime.ToUniversalTime().ToString('o')
    $metadata | ConvertTo-Json | Set-Content -LiteralPath $sessionFile -Encoding UTF8
    Write-Output "Session $RunId started. Open the experimental Granite app; close it before Stop."
    Write-Output "Owner ID: $($session.ownerId)"
    return
}

Assert-AppClosed
if (-not (Test-Path -LiteralPath $sessionFile -PathType Leaf)) { throw 'The run session file is missing.' }
$session = Get-Content -LiteralPath $sessionFile -Raw | ConvertFrom-Json
$markerFile = Join-Path $sessionDir 'active-session.json'
if (-not (Test-Path -LiteralPath $markerFile -PathType Leaf)) { throw 'The activation marker is missing; inspect the interrupted run manually.' }
$marker = Get-Content -LiteralPath $markerFile -Raw | ConvertFrom-Json
if ($session.runId -cne $RunId -or $marker.runId -cne $RunId -or $marker.ownerId -ne $session.ownerId) {
    throw 'Run ownership does not match; nothing was stopped.'
}
if (Test-Path -LiteralPath $stopFile) {
    $request = Get-Content -LiteralPath $stopFile -Raw | ConvertFrom-Json
    if ($request.ownerId -ne $session.ownerId) { throw 'The existing stop request belongs to another session.' }
} else {
    $temporaryStop = Join-Path $runDir ('stop-' + [guid]::NewGuid().ToString('N') + '.tmp')
    @{ownerId=$session.ownerId} | ConvertTo-Json -Compress | Set-Content -LiteralPath $temporaryStop -Encoding UTF8
    [IO.File]::Move($temporaryStop, $stopFile)
}
if ($null -eq $session.monitorPid -or [string]::IsNullOrWhiteSpace([string]$session.monitorStartUtc)) {
    throw 'Monitor identity was not recorded; the stop request and evidence were retained. Inspect the interrupted session before recovery.'
}
$monitor = Get-Process -Id ([int]$session.monitorPid) -ErrorAction SilentlyContinue
if ($null -ne $monitor -and $monitor.StartTime.ToUniversalTime().ToString('o') -eq $session.monitorStartUtc) {
    if (-not $monitor.WaitForExit(15000)) { throw 'Sampler did not stop; marker and evidence were retained for recovery.' }
}
$summaryFile = Join-Path $runDir 'summary.json'
if (Test-Path -LiteralPath $summaryFile -PathType Leaf) {
    $existing = Get-Content -LiteralPath $summaryFile -Raw | ConvertFrom-Json
    if ($existing.runId -cne $RunId -or $existing.ownerId -ne $session.ownerId) { throw 'The existing summary belongs to another session.' }
    $null = Stop-GraniteSessionOwnership -SessionDirectory $sessionDir -RunId $RunId -OwnerId $session.ownerId
    Write-Output "Recovered completed session $RunId without replacing its evidence."
    return
}
$eventFile = Join-Path $sessionDir ('events-{0}.jsonl' -f $session.ownerId)
$errorFile = Join-Path $sessionDir ('logging-error-{0}.txt' -f $session.ownerId)
foreach ($pair in @(@($eventFile, 'events.jsonl'), @($errorFile, 'logging-error.txt'))) {
    if (-not (Test-Path -LiteralPath $pair[0] -PathType Leaf)) { continue }
    $destination = Join-Path $runDir $pair[1]
    if (Test-Path -LiteralPath $destination) {
        if ((Get-FileHash -LiteralPath $pair[0]).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) { throw 'Existing evidence differs; it was not overwritten.' }
    } else { Copy-Item -LiteralPath $pair[0] -Destination $destination }
}
$issues = [System.Collections.Generic.List[string]]::new()
$events = @()
$eventPath = Join-Path $runDir 'events.jsonl'
if (Test-Path -LiteralPath $eventPath) {
    foreach ($line in (Get-Content -LiteralPath $eventPath)) {
        try {
            $event = $line | ConvertFrom-Json -ErrorAction Stop
            if ($event.runId -cne $RunId -or $event.ownerId -ne $session.ownerId) { $issues.Add('event_owner_mismatch'); continue }
            $requiredFields = @('schemaVersion', 'eventName', 'sequence', 'utc', 'monotonicTicks', 'monotonicFrequency', 'processId', 'prompt', 'outcome', 'contextTokens', 'modelSha256')
            $missingFields = @($requiredFields | Where-Object { $null -eq $event.PSObject.Properties[$_] })
            if ($missingFields.Count -or $event.schemaVersion -ne 1 -or [string]::IsNullOrWhiteSpace([string]$event.eventName)) {
                $issues.Add('event_schema_incomplete_or_invalid')
                continue
            }
            $sequenceNumber = 0L; $processNumber = 0L; $ticks = 0L; $frequency = 0L
            $timestamp = [DateTimeOffset]::MinValue
            if (-not [long]::TryParse([string]$event.sequence, [ref]$sequenceNumber) -or $sequenceNumber -le 0 -or
                -not [long]::TryParse([string]$event.processId, [ref]$processNumber) -or $processNumber -le 0 -or
                -not [long]::TryParse([string]$event.monotonicTicks, [ref]$ticks) -or $ticks -lt 0 -or
                -not [long]::TryParse([string]$event.monotonicFrequency, [ref]$frequency) -or $frequency -le 0 -or
                -not [DateTimeOffset]::TryParse([string]$event.utc, [ref]$timestamp)) {
                $issues.Add('event_schema_incomplete_or_invalid')
                continue
            }
            $events += $event
        } catch { $issues.Add('event_invalid_or_incomplete_json') }
    }
} else { $issues.Add('events_missing') }
$samples = @()
$samplePath = Join-Path $runDir 'samples.csv'
if (Test-Path -LiteralPath $samplePath) {
    try {
        $samples = @(Import-Csv -LiteralPath $samplePath -ErrorAction Stop)
        if ($samples.Count) {
            $sampleFields = @('run_id','owner_id','status','available_physical_bytes','working_set_bytes','private_bytes','pid','start_utc','process_name','utc')
            if (@($sampleFields | Where-Object { $null -eq $samples[0].PSObject.Properties[$_] }).Count) {
                throw 'Sample columns are incomplete.'
            }
        }
        if (@($samples | Where-Object { $_.run_id -cne $RunId -or $_.owner_id -ne $session.ownerId }).Count) {
            $issues.Add('sample_owner_mismatch')
            $samples = @($samples | Where-Object { $_.run_id -ceq $RunId -and $_.owner_id -eq $session.ownerId })
        }
    } catch { $issues.Add('samples_invalid'); $samples = @() }
} else { $issues.Add('samples_missing') }
$goodSamples = @(foreach ($sample in $samples) {
    if ($sample.status -ne 'ok') { continue }
    $available = [uint64]0; $workingSet = [uint64]0; $privateBytes = [uint64]0
    if (-not [uint64]::TryParse([string]$sample.available_physical_bytes, [ref]$available) -or
        -not [uint64]::TryParse([string]$sample.working_set_bytes, [ref]$workingSet) -or
        -not [uint64]::TryParse([string]$sample.private_bytes, [ref]$privateBytes)) {
        $issues.Add('sample_numeric_values_invalid')
        continue
    }
    $sample
})
$minimumAvailable = if ($goodSamples.Count) { ($goodSamples | ForEach-Object { [uint64]$_.available_physical_bytes } | Measure-Object -Minimum).Minimum } else { $null }
$snapshotTimes = @(@(foreach ($group in ($samples | Group-Object utc)) {
    $parsed = [DateTimeOffset]::MinValue
    if ([DateTimeOffset]::TryParse([string]$group.Name, [ref]$parsed)) { $parsed }
}) | Sort-Object)
$cadenceGaps = @()
for ($index = 1; $index -lt $snapshotTimes.Count; $index++) {
    $gap = ($snapshotTimes[$index] - $snapshotTimes[$index - 1]).TotalSeconds
    if ($gap -ge 0) { $cadenceGaps += $gap }
}
$samplingCadence = if ($cadenceGaps.Count) {
    [ordered]@{
        intervalCount = $cadenceGaps.Count
        minimumSeconds = [math]::Round(($cadenceGaps | Measure-Object -Minimum).Minimum, 3)
        meanSeconds = [math]::Round(($cadenceGaps | Measure-Object -Average).Average, 3)
        maximumSeconds = [math]::Round(($cadenceGaps | Measure-Object -Maximum).Maximum, 3)
    }
} else { $null }
function Read-InvariantDouble($Value) {
    if ([string]::IsNullOrWhiteSpace([string]$Value)) { return $null }
    $parsed = 0.0
    if ([double]::TryParse([string]$Value, [Globalization.NumberStyles]::Float,
        [Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) { return $parsed }
    $null
}
$processPeaks = @(foreach ($group in ($goodSamples | Group-Object { '{0}:{1}' -f $_.pid,$_.start_utc })) {
    $cpuValues = @($group.Group | ForEach-Object { Read-InvariantDouble $_.logical_cpu_percent } | Where-Object { $null -ne $_ })
    [pscustomobject]@{ pid=$group.Group[0].pid; processName=$group.Group[0].process_name; startUtc=$group.Group[0].start_utc;
        sampledPeakWorkingSetBytes=($group.Group | ForEach-Object { [uint64]$_.working_set_bytes } | Measure-Object -Maximum).Maximum;
        sampledPeakPrivateBytes=($group.Group | ForEach-Object { [uint64]$_.private_bytes } | Measure-Object -Maximum).Maximum;
        sampledPeakCpuEquivalentPercent=if ($cpuValues.Count) { ($cpuValues | Measure-Object -Maximum).Maximum } else { $null } }
})
$treeCpuBySnapshot = @(foreach ($group in ($goodSamples | Group-Object utc)) {
    $cpuValues = @($group.Group | ForEach-Object { Read-InvariantDouble $_.logical_cpu_percent } | Where-Object { $null -ne $_ })
    if ($cpuValues.Count) { ($cpuValues | Measure-Object -Sum).Sum }
})
$treeCpu = if ($treeCpuBySnapshot.Count) {
    [ordered]@{
        sampledMeanCpuEquivalentPercent = [math]::Round(($treeCpuBySnapshot | Measure-Object -Average).Average, 2)
        sampledPeakCpuEquivalentPercent = [math]::Round(($treeCpuBySnapshot | Measure-Object -Maximum).Maximum, 2)
        definition = 'Sum of process CPU time divided by elapsed wall time; 100 percent equals one fully occupied logical processor and values can exceed 100.'
    }
} else { $null }
function Duration-Milliseconds($Start, $End) {
    if ($null -eq $Start -or $null -eq $End -or $Start.processId -ne $End.processId -or
        $Start.monotonicFrequency -ne $End.monotonicFrequency -or $Start.monotonicFrequency -le 0 -or
        $End.monotonicTicks -lt $Start.monotonicTicks) { return $null }
    [math]::Round(($End.monotonicTicks - $Start.monotonicTicks) * 1000.0 / $Start.monotonicFrequency, 2)
}
$durations = @()
foreach ($pair in @(@('model_inspection_started','model_inspection_finished'), @('hardware_inspection_started','hardware_inspection_finished'), @('fit_assessment_started','fit_assessment_finished'), @('model_load_started','model_load_ready'))) {
    $pending = $null
    foreach ($event in $events) {
        if ($event.eventName -eq $pair[0]) {
            if ($null -ne $pending) { $issues.Add('overlapping_' + $pair[0]) }
            $pending = $event
        }
        elseif ($event.eventName -eq $pair[1] -and $null -ne $pending) {
            $durations += [pscustomobject]@{ start=$pair[0]; end=$pair[1]; milliseconds=(Duration-Milliseconds $pending $event); outcome=$event.outcome }
            $pending = $null
        }
        elseif ($event.eventName -eq $pair[1]) { $issues.Add('unmatched_' + $pair[1]) }
    }
    if ($null -ne $pending) { $issues.Add('incomplete_' + $pair[0]) }
}
$promptMeasurements = @(foreach ($start in ($events | Where-Object { $_.eventName -eq 'prompt_accepted' })) {
    $related = @($events | Where-Object { $_.prompt -eq $start.prompt -and $_.sequence -gt $start.sequence })
    $first = $related | Where-Object { $_.eventName -eq 'first_response_text' } | Select-Object -First 1
    $end = $related | Where-Object { $_.eventName -in @('response_completed','response_stopped','response_failed','response_interrupted') } | Select-Object -First 1
    if ($null -eq $end) { $issues.Add('prompt_terminal_missing') }
    $windowSamples = @()
    if ($null -ne $end) {
        $windowStart = [DateTimeOffset]$start.utc
        $windowEnd = [DateTimeOffset]$end.utc
        $windowSamples = @($goodSamples | Where-Object {
            $sampleTime = [DateTimeOffset]::MinValue
            [DateTimeOffset]::TryParse([string]$_.utc, [ref]$sampleTime) -and
                $sampleTime -ge $windowStart -and $sampleTime -le $windowEnd
        })
    }
    $serverSamples = @($windowSamples | Where-Object { $_.process_name -eq 'llama-server' })
    $serverIdentities = @($serverSamples | Group-Object { '{0}:{1}' -f $_.pid,$_.start_utc })
    $attribution = if ($serverIdentities.Count -eq 1) { 'single_server_observed' }
        elseif ($serverIdentities.Count -eq 0) { 'server_not_observed' }
        else { 'multiple_servers_observed' }
    if ($null -ne $end -and $serverIdentities.Count -eq 0) { $issues.Add('prompt_server_not_observed') }
    if ($serverIdentities.Count -gt 1) { $issues.Add('prompt_server_attribution_ambiguous') }
    $serverCpu = @($serverSamples | ForEach-Object { Read-InvariantDouble $_.logical_cpu_percent } | Where-Object { $null -ne $_ })
    [pscustomobject]@{
        prompt=$start.prompt
        timeToFirstTextMs=(Duration-Milliseconds $start $first)
        totalMs=(Duration-Milliseconds $start $end)
        terminalEvent=if ($null -ne $end) { $end.eventName } else { $null }
        processAttribution=$attribution
        serverIdentities=@($serverIdentities | ForEach-Object { [pscustomobject]@{ pid=$_.Group[0].pid; startUtc=$_.Group[0].start_utc } })
        serverProcessRows=$serverSamples.Count
        sampledMinimumAvailableBytes=if ($windowSamples.Count) { ($windowSamples | ForEach-Object { [uint64]$_.available_physical_bytes } | Measure-Object -Minimum).Minimum } else { $null }
        sampledPeakServerWorkingSetBytes=if ($serverSamples.Count) { ($serverSamples | ForEach-Object { [uint64]$_.working_set_bytes } | Measure-Object -Maximum).Maximum } else { $null }
        sampledPeakServerPrivateBytes=if ($serverSamples.Count) { ($serverSamples | ForEach-Object { [uint64]$_.private_bytes } | Measure-Object -Maximum).Maximum } else { $null }
        sampledPeakServerCpuEquivalentPercent=if ($serverCpu.Count) { ($serverCpu | Measure-Object -Maximum).Maximum } else { $null }
    }
})
$status = $null
if (Test-Path -LiteralPath $statusFile -PathType Leaf) {
    try {
        $candidateStatus = Get-Content -LiteralPath $statusFile -Raw | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $candidateStatus.PSObject.Properties['ownerId'] -or
            $null -eq $candidateStatus.PSObject.Properties['status'] -or
            [string]::IsNullOrWhiteSpace([string]$candidateStatus.status)) {
            $issues.Add('monitor_status_invalid')
        } elseif ($candidateStatus.ownerId -ne $session.ownerId) {
            $issues.Add('monitor_status_owner_mismatch')
        } else {
            $status = $candidateStatus
        }
    } catch { $issues.Add('monitor_status_invalid') }
}
if ($events.Count -eq 0) { $issues.Add('no_valid_events') }
if ($goodSamples.Count -eq 0) { $issues.Add('no_valid_samples') }
if ($null -eq $status -or $status.status -ne 'sampler_exited') { $issues.Add('monitor_not_completed_normally') }
if (Test-Path -LiteralPath $errorFile) { $issues.Add('event_logging_error') }
if (@($events | Where-Object { $_.eventName -eq 'app_started' }).Count -ne 1) { $issues.Add('app_start_missing_or_ambiguous') }
if (@($events | Where-Object { $_.eventName -eq 'response_interrupted' }).Count) { $issues.Add('response_interrupted') }
if (@($samples | Where-Object { $_.status -in @('process_exited', 'access_denied', 'process_reused', 'root_reused') }).Count) { $issues.Add('process_sample_unavailable') }
$fitConfigurations = @($events | Where-Object { $_.eventName -eq 'model_fit_configuration' })
$runtimeConfigurations = @($events | Where-Object { $_.eventName -eq 'model_load_started' })
if (@($fitConfigurations | Where-Object { $_.contextTokens -ne $session.contextTokens }).Count) {
    $issues.Add('fit_context_differs_from_session')
}
if (@($runtimeConfigurations | Where-Object { $_.contextTokens -ne $session.contextTokens }).Count) {
    $issues.Add('runtime_context_differs_from_session')
}
if ($runtimeConfigurations.Count -and -not $fitConfigurations.Count) { $issues.Add('fit_configuration_evidence_missing') }
foreach ($runtime in $runtimeConfigurations) {
    if (@($fitConfigurations | Where-Object { $_.modelSha256 -eq $runtime.modelSha256 -and $_.contextTokens -eq $runtime.contextTokens }).Count -eq 0) {
        $issues.Add('runtime_configuration_not_matched_to_fit')
    }
}
if ($runtimeConfigurations.Count -and @($goodSamples | Where-Object { $_.process_name -eq 'llama-server' }).Count -eq 0) {
    $issues.Add('llama_server_not_observed_in_samples')
}
$terminationObservations = @($samples | Where-Object { $_.status -in @('root_exited','root_reused','root_missing_or_reused') } | Select-Object -Last 1)
$summary = [ordered]@{ schemaVersion=2; runId=$RunId; ownerId=$session.ownerId; contextTokens=$session.contextTokens;
    workloadProfile=if ($null -ne $session.PSObject.Properties['workloadProfile']) { $session.workloadProfile } else { 'unspecified' };
    promptSuiteId=if ($null -ne $session.PSObject.Properties['promptSuiteId']) { $session.promptSuiteId } else { 'unspecified' };
    eventCount=$events.Count; processSampleRows=$samples.Count; successfulProcessSampleRows=$goodSamples.Count;
    snapshotCount=$snapshotTimes.Count; samplingCadenceSeconds=$samplingCadence;
    sampledMinimumAvailableBytesWholeSession=$minimumAvailable; sampledTreeCpu=$treeCpu;
    sampledProcessPeaks=$processPeaks; stageDurations=$durations; promptMeasurements=$promptMeasurements;
    monitorStatus=if ($null -ne $status) { $status.status } else { 'missing' };
    appTerminationObservation=if ($terminationObservations.Count) { $terminationObservations[0].status } else { $null };
    loggingErrorPresent=(Test-Path -LiteralPath $errorFile); issues=@($issues.ToArray() | Sort-Object -Unique); limitations=@('Sampled peaks can miss short spikes.','Runtime context is the requested configuration, not independent native-engine verification.','Process CPU is sampled CPU-time usage; 100 percent equals one logical processor and values may exceed 100.','Whole-session minimum available memory is not an inference-only measurement.','Review missing or interrupted events before interpreting results.') }
if (Test-Path -LiteralPath $summaryFile) { throw 'A summary already exists; it was not overwritten.' }
$summary | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $summaryFile -Encoding UTF8
$null = Stop-GraniteSessionOwnership -SessionDirectory $sessionDir -RunId $RunId -OwnerId $session.ownerId
Write-Output "Session $RunId stopped. Review $runDir and summary.json before using the data."
