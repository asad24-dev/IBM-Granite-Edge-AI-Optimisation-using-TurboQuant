#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Validate','Prepare','Run')][string]$Action,
    [Parameter(Mandatory)][string]$WorkRoot,
    [ValidateSet('Q3','H1B')][string]$Model,
    [ValidateSet('Pilot','R1','R2','R3')][string]$Block,
    [switch]$RequireFreshRestart
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$repository = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$WorkRoot = [IO.Path]::GetFullPath($WorkRoot)
$study = '8gb-windows-laptop'
$manifestRoot = Join-Path $repository "experiments/manifests/$study/runs"
$protocol = Join-Path $repository "experiments/protocols/$study/native-repack-residency.md"
$memoryHelper = Join-Path $PSScriptRoot 'NativeResidencyMemory.cs'
$toolHash = (Get-FileHash $PSCommandPath).Hash
$helperHash = (Get-FileHash $memoryHelper).Hash
$protocolHash = (Get-FileHash $protocol).Hash
$body = [ordered]@{
    model = 'local-granite'
    messages = @(
        [ordered]@{role='system'; content="You are Granite Edge AI, a concise general-purpose assistant. Answer the user's question directly and accurately. Distinguish facts from uncertainty and state when you are unsure."}
        [ordered]@{role='user'; content='Explain what a computer network is in three sentences.'}
    )
    max_tokens = 128
    temperature = 0
    seed = 42
    cache_prompt = $false
    stream = $false
}
$requestJson = ConvertTo-Json $body -Depth 8 -Compress
$requestHash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($requestJson)))
$models = @{
    Q3 = @{profile='Q3-4096'; bytes=1555472032; sha256='BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29'; repack=352.125}
    H1B = @{profile='H1B-4096'; bytes=901162208; sha256='DA3D737121A96F3C9A316685212376257A7F167B74380855666DD488D6AF3BCB'; repack=632.55}
}
function Get-ResidencyPlan([string]$Name, [string]$Round) {
    $order = @{Pilot='ABC'; R1='ABC'; R2='BCA'; R3='CAB'}
    $offset = @{Pilot=0; R1=3; R2=6; R3=9}
    $first = 85 + $offset[$Round]
    if ($Name -eq 'H1B') { $first += 12 }
    for ($i=0; $i -lt 3; $i++) {
        $condition = [string]$order[$Round][$i]
        $id = 'NATIVE-8GB-{0}-4K-RESIDENCY-{1}-{2}-{3:000}' -f $Name,$condition,$Round,$($first+$i)
        $path = Join-Path $manifestRoot "$id.run-manifest.json"
        $m = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json -AsHashtable
        $candidate = $models[$Name]
        $mode = if ($condition -eq 'B') {'off'} else {'on'}
        if ($m.run_id -cne $id -or $m.status -cne 'planned-not-run' -or
            $m.profile -cne $candidate.profile -or $m.model_bytes -ne $candidate.bytes -or
            $m.model_sha256 -cne $candidate.sha256 -or $m.tool_sha256 -cne $toolHash -or
            $m.helper_sha256 -cne $helperHash -or $m.protocol_sha256 -cne $protocolHash -or
            $m.request_sha256 -cne $requestHash -or $m.request_format -cne 'chat' -or
            $m.block -cne $Round -or $m.position -ne ($i+1) -or $m.condition -cne $condition -or
            $m.repack_mode -cne $mode -or $m.mmap -ne ($condition -ne 'C') -or
            $m.conditions.restart -ne ($i -eq 0) -or $m.conditions.shared_boot -ne ($i -gt 0) -or
            $m.conditions.cooldown_before_seconds -ne $(if ($i) {60} else {0}) -or
            $m.conditions.settling_seconds -ne 180 -or !$m.conditions.ac -or
            $m.conditions.available_floor_mib -ne 512 -or $m.deadline_seconds -ne 120 -or
            $m.capture_sha256 -cne $captureHash -or $m.runtime.server_sha256 -cne $serverHash -or
            $m.runtime.source_commit -cne $base.sourceCommit) {
            throw "Manifest differs from the planned condition $id"
        }
        [pscustomobject]@{Id=$id; Path=$path; Condition=$condition; Position=$i+1; Mode=$mode}
    }
}
function Sample-Now([switch]$Force) {
    if (!$Force -and $script:clock.Elapsed.TotalSeconds -lt $script:nextSample) { return }
    $memory = Read-Memory
    $self.Refresh()
    $sample = [ordered]@{
        utc = [DateTimeOffset]::UtcNow.ToString('o')
        elapsedSeconds = $script:clock.Elapsed.TotalSeconds
        phase = $script:phase
        availableBytes = $memory.availableBytes
        committedBytes = $memory.committedBytes
        systemCacheBytes = $memory.systemCacheBytes
        observerWorkingSetBytes = $self.WorkingSet64
        observerPrivateBytes = $self.PrivateMemorySize64
    }
    if ($null -ne $script:server) {
        $process = $script:server.Process
        if ($process.HasExited) { throw "server_exited:$($process.ExitCode)" }
        $snapshot = [NativeResidencyMemory]::Read($process)
        if ($snapshot.PrivateWorkingSetBytes -gt $snapshot.WorkingSetBytes) { throw 'Invalid resident counters' }
        $sample.serverPid = $process.Id
        $sample.serverStartUtc = $process.StartTime.ToUniversalTime().ToString('o')
        $sample.workingSetBytes = $snapshot.WorkingSetBytes
        $sample.privateWorkingSetBytes = $snapshot.PrivateWorkingSetBytes
        $sample.nonPrivateWorkingSetBytes = $snapshot.WorkingSetBytes - $snapshot.PrivateWorkingSetBytes
        $sample.privateBytes = $snapshot.PrivateCommitBytes
        $sample.pageFaultCount = $snapshot.PageFaultCount
        $sample.readTransferBytes = $snapshot.ReadTransferBytes
    }
    $script:samples.WriteLine(($sample | ConvertTo-Json -Compress))
    $script:minimumAvailable = [math]::Min($script:minimumAvailable, [double]$memory.availableBytes)
    $script:nextSample = $script:clock.Elapsed.TotalSeconds + 1
    if ($memory.availableBytes -lt 512MB) { throw 'memory_floor_below_512_MiB' }
    if ([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1) { throw 'AC power lost' }
    return $sample
}
function Wait-ResidencyHealth([double]$Start) {
    $deadline = $Start + 30
    while ($script:clock.Elapsed.TotalSeconds -lt $deadline) {
        try {
            $health = Request-Json '/health' $null 1
            if ($health.status -eq 'ok' -and $script:clock.Elapsed.TotalSeconds -lt $deadline) {
                return
            }
        } catch {
            # A single probe can time out while the engine loads. Propagate sampling
            # and safety failures, including unexpected Windows counter errors.
            $errorCause = $_.Exception
            while ($errorCause -is [Management.Automation.MethodInvocationException] -and $errorCause.InnerException) {
                $errorCause = $errorCause.InnerException
            }
            if ($errorCause -is [Net.Http.HttpRequestException]) {
                if ($null -ne $errorCause.StatusCode -and [int]$errorCause.StatusCode -ne 503) { throw }
            } elseif ($errorCause -isnot [OperationCanceledException] -and $_.Exception.Message -cne 'deadline:load') {
                throw
            }
        }
        Sample-Now | Out-Null
        Start-Sleep -Milliseconds 100
    }
    throw 'deadline:startup_30_seconds'
}
function Assert-ResidencyLog($Lines, $Condition, $Candidate) {
    $mapped = if ($Condition -eq 'C') {'false'} else {'true'}
    foreach ($pattern in @("mmap = $mapped\b", 'n_threads = 8 \(n_threads_batch = 8\)',
        'n_ctx\s*=\s*4096\b', 'n_batch\s*=\s*128\b', 'n_ubatch\s*=\s*128\b', 'flash_attn\s*=\s*disabled')) {
        if (!($Lines -match $pattern)) { throw "Missing engine setting $pattern" }
    }
    $alloc = Read-NativeAllocations $Lines
    if ($alloc.issues.Count -or ($Condition -ne 'B' -and $null -eq $alloc.values.repackMiB) -or ($Condition -eq 'B' -and $null -ne $alloc.values.repackMiB) -or
        ($Condition -ne 'B' -and [math]::Abs($alloc.values.repackMiB - $Candidate.repack) -gt 0.006)) {
        throw 'Unexpected engine allocations'
    }
    return $alloc
}
function Invoke-ResidencySession($Plan, $Candidate, $ModelPath) {
    $sessionRoot = Join-Path $WorkRoot "results/$($Plan.Id)"
    $runRoot = Join-Path $sessionRoot $Candidate.profile
    $guardPath = Join-Path $WorkRoot "power-guards/$($Plan.Id).json"
    $script:server = $null
    $script:samples = $null
    $client = $null
    $self = [Diagnostics.Process]::GetCurrentProcess()
    $script:clock = [Diagnostics.Stopwatch]::StartNew()
    $script:nextSample = 0
    $script:minimumAvailable = [double]::PositiveInfinity
    $script:phase = 'before_start'
    $row = [ordered]@{
        profile=$Candidate.profile; condition=$Plan.Condition; repackMode=$Plan.Mode
        requestFormat='chat'; context=4096; outcome='incomplete'; reason=$null
        checkpoints=[ordered]@{}; requests=@(); trimSucceeded=$false
    }
    $power = [ordered]@{
        sessionId=$Plan.Id; startedUtc=[DateTimeOffset]::UtcNow.ToString('o')
        lastBootUtc=$boot.ToString('o'); acLineStatus=1; scriptSha256=$toolHash
        manifestSha256=(Get-FileHash $Plan.Path).Hash; released=$false
    }
    [IO.Directory]::CreateDirectory($runRoot) | Out-Null
    [IO.Directory]::CreateDirectory((Split-Path $guardPath)) | Out-Null
    Write-NewJson $power $guardPath
    $sessionGuard = $null
    try {
        $sessionGuard = [GraniteNativeStudy.IdleSleepGuard]::new()
        $power.activePowerScheme = (& powercfg.exe /GETACTIVESCHEME) -join ' '
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the power scheme.' }
        Write-NewJson @{
            sessionId=$Plan.Id; block=$Block; position=$Plan.Position; condition=$Plan.Condition
            startedUtc=$power.startedUtc; os=($os | Select-Object Caption,Version,BuildNumber,LastBootUpTime)
            model=$Candidate; runtimeSourceCommit=$base.sourceCommit; serverSha256=$serverHash
            captureSha256=$captureHash; helperSha256=$helperHash; requestSha256=$requestHash
            reuse=@{diagnosticSha256=$nativeHash; awakeSha256=$awakeHash; smallModelSha256=$smallHash; repackSha256=$repackHash}
            availableMemoryStopMiB=512; sampleIntervalSeconds=1; requestDeadlineSeconds=120
            cacheCondition='Fresh server per condition, file cache uncontrolled'
        } (Join-Path $sessionRoot 'environment.json')
        $file = [IO.File]::Open((Join-Path $runRoot 'samples.jsonl'), 'CreateNew', 'Write', 'Read')
        $script:samples = [IO.StreamWriter]::new($file, [Text.UTF8Encoding]::new($false))
        $script:samples.AutoFlush = $true
        $row.checkpoints.beforeStart = Sample-Now -Force
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
        $listener.Start()
        try { $port = $listener.LocalEndpoint.Port } finally { $listener.Stop() }
        $arguments = Get-RepackArguments $capture.arguments $Plan.Mode $ModelPath $port
        if ($Plan.Condition -eq 'C') { $arguments += '--no-mmap' }
        $executable = $runtime[0].staged
        Write-NewJson @{executable=$executable; arguments=$arguments; sourceCaptureSha256=$captureHash} (Join-Path $runRoot 'command.json')
        $handler = [Net.Http.SocketsHttpHandler]::new()
        $handler.UseProxy = $false
        $handler.AllowAutoRedirect = $false
        $client = [Net.Http.HttpClient]::new($handler)
        $client.BaseAddress = [Uri]"http://127.0.0.1:$port/"
        $client.Timeout = [Threading.Timeout]::InfiniteTimeSpan
        $script:phase = 'load'
        $start = $script:clock.Elapsed.TotalSeconds
        $script:server = [NativeStudyServer]::new($executable, $arguments, $runRoot)
        Wait-ResidencyHealth $start
        $row.healthReadySeconds = $script:clock.Elapsed.TotalSeconds - $start
        $script:phase = 'after_load'
        $row.checkpoints.afterLoad = Sample-Now -Force
        $row.allocations = Assert-ResidencyLog (Get-Content (Join-Path $runRoot 'stderr.log')) $Plan.Condition $Candidate
        $script:phase = 'count_prompt'
        $count = Get-SmallModelChatCount (Request-Json '/v1/chat/completions/input_tokens' $body 30)
        if ($count + 128 -gt 4096) { throw 'Chat exceeds context' }
        $requestPath = Join-Path $runRoot 'request.json'
        [IO.File]::WriteAllText($requestPath, $requestJson, [Text.UTF8Encoding]::new($false))
        foreach ($turn in 1,2) {
            $script:phase = "chat_$turn"
            $start = $script:clock.Elapsed.TotalSeconds
            $answer = Request-Json '/v1/chat/completions' $body 120
            $duration = $script:clock.Elapsed.TotalSeconds - $start
            $script:phase = "after_chat_$turn"
            $row.checkpoints["afterChat$turn"] = Sample-Now -Force
            Write-NewJson $answer (Join-Path $runRoot "response-$turn.json")
            $result = Get-SmallModelChatResult $answer $count
            $result.requestWallSeconds = $duration
            $row.requests += $result
            $timing = $result.timings
            if (!$result.responseNonempty -or $result.tokensPredicted -le 0 -or !$timing -or
                $timing.cache_n -ne 0 -or $timing.prompt_n -ne $count -or
                $timing.predicted_n -ne $result.tokensPredicted -or $timing.prompt_ms -le 0 -or
                $timing.predicted_ms -le 0 -or $timing.prompt_per_second -le 0 -or $timing.predicted_per_second -le 0) {
                throw "Incomplete chat or timing evidence for request $turn"
            }
            if ($turn -eq 1) {
                $script:phase = 'before_trim'
                $row.checkpoints.beforeTrim = Sample-Now -Force
                [NativeResidencyMemory]::ClearWorkingSet($script:server.Process)
                $row.trimSucceeded = $true
                $script:phase = 'after_trim'
                $row.checkpoints.afterTrim = Sample-Now -Force
                if ($row.checkpoints.afterTrim.workingSetBytes -ge $row.checkpoints.beforeTrim.workingSetBytes) {
                    throw 'Working set did not fall after clearing'
                }
            }
        }
        $row.outcome = 'completed'
    } catch {
        $row.reason = $_.Exception.Message
        $row.outcome = if ($row.reason -match 'memory_floor') {'stopped-low-memory'} else {'failed'}
    } finally {
        $cleanup = Close-SmallModelResources @{server=$script:server; samples=$null; client=$client; guard=$sessionGuard}
        $script:server = $null
        $row.cleanupFailures = $cleanup.failures
        if ($cleanup.failures.Count) { $row.outcome = 'cleanup-failed-needs-review' }
        try {
            $script:phase = 'after_stop'
            if ($script:samples) { $row.checkpoints.afterStop = Sample-Now -Force }
        } catch {
            if (!$row.reason) {
                $row.reason = $_.Exception.Message
                $row.outcome = 'stopped-needs-review'
            }
        } finally {
            if ($script:samples) { $script:samples.Dispose() }
        }
        $row.minimumSampledAvailableBytes = if ([double]::IsFinite($script:minimumAvailable)) {$script:minimumAvailable}
        $power.endedUtc = [DateTimeOffset]::UtcNow.ToString('o')
        $power.released = $cleanup.powerGuardReleased
        [IO.File]::WriteAllText($guardPath, ($power | ConvertTo-Json -Depth 8))
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        Write-NewJson @{sessionId=$Plan.Id; outcome=$row.outcome; endedUtc=$power.endedUtc; powerGuardReleased=$power.released} (Join-Path $sessionRoot 'session-end.json')
    }
    Write-Host "$($Plan.Id) $($row.outcome) $($row.reason)"
    if ($row.outcome -ne 'completed') { throw "Review $sessionRoot before proceeding." }
    return $row
}
if(-not $IsWindows -or -not [Environment]::Is64BitProcess){throw 'Use 64-bit PowerShell 7 on Windows.'}
$native=Join-Path $PSScriptRoot 'Invoke-NativeMemoryStudy.ps1'
$awake=Join-Path $PSScriptRoot 'Invoke-AwakeNativeMemoryStudy.ps1'
$nativeHash=(Get-FileHash -LiteralPath $native).Hash;$awakeHash=(Get-FileHash -LiteralPath $awake).Hash
if($nativeHash -cne 'E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE' -or
   $awakeHash -cne '2AC9E75693E409AE3CF73EE1D7C4C516C65989BF48EDDC239C10A8EE8D45E446'){throw 'Reviewed diagnostic helper source changed.'}
# Reuse the tested sampler, request deadlines and owned-process cleanup without
# invoking either existing entry point or changing its H-Micro allow-list.
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($native,[ref]$tokens,[ref]$errors)
foreach($name in @('Write-NewJson','Read-Memory','Read-Options','Assert-CpuOptions','Read-NativeAllocations','Wait-Observed','Request-Json')){
    $definition=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($definition.Count -ne 1){throw "Missing reviewed native helper: $name"}
    . ([scriptblock]::Create($definition[0].Extent.Text))
}
foreach($pair in @(@($ast,'public static class NativeStudy'),@([Management.Automation.Language.Parser]::ParseFile($awake,[ref]$tokens,[ref]$errors),'public static class PowerStatus'))){
    $source=@($pair[0].FindAll({param($n)$n -is [Management.Automation.Language.StringConstantExpressionAst]},$true)|Where-Object {$_.Value.Contains($pair[1])})
    if($source.Count -ne 1){throw 'Reviewed Windows helper source unavailable.'}
    Add-Type -TypeDefinition $source[0].Value
}
$basePath=Join-Path $WorkRoot 'prepared.json'
$base=Get-Content -LiteralPath $basePath -Raw|ConvertFrom-Json -AsHashtable
$runtime=@($base.runtimeFiles|Where-Object name -ceq 'llama-server.exe')
if($base.sourceCommit -cne '519f0c594a8e31467d2e2f2cf17054c9e7e11536' -or $runtime.Count -ne 1 -or
   $runtime[0].sha256 -cne 'D7629CEDF44EFA2F0ED0B7A5E700B4A05B890728F18C436979E0770D1CF09917'){throw 'Prepared runtime is not the pinned packaged CPU engine.'}
foreach($file in $base.runtimeFiles){if((Get-FileHash -LiteralPath $file.staged).Hash -cne $file.sha256){throw 'Staged runtime closure changed.'}}
$small = Join-Path $PSScriptRoot 'Invoke-NativeSmallModelCheck.ps1'
$repack = Join-Path $PSScriptRoot 'Invoke-NativeRepackComparison.ps1'
$smallHash = (Get-FileHash $small).Hash
$repackHash = (Get-FileHash $repack).Hash
if ($smallHash -cne 'CF67E13573F2D6F8326593E128AA6C76FF93383281F701254783B24FEE7FD5A1' -or
    $repackHash -cne '0654D0AB9321C1916B78206D9947B19D8C210584EF58985E2DD787A50F2A4609') {
    throw 'Reviewed model or argument helpers changed'
}
foreach ($path in $small,$repack) {
    $tree = [Management.Automation.Language.Parser]::ParseFile($path,[ref]$null,[ref]$null)
    foreach ($name in 'Assert-SmallModelFile','Close-SmallModelResources','Get-SmallModelChatCount','Get-SmallModelChatResult','Get-RepackArguments') {
        $fn = $tree.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name},$true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
    }
}
Add-Type -Path $memoryHelper
$serverHash = $runtime[0].sha256
$capturePath = Join-Path $WorkRoot 'captured-settings/Q3-4096.json'
$captureHash = (Get-FileHash $capturePath).Hash
if ($captureHash -cne 'E9B5E5C36E47978B0D9ADB5DCF46E69F94FA0D34FD8D0A4821FBE2977135D1F5') { throw 'Q3 capture changed' }
$capture = Get-Content $capturePath -Raw | ConvertFrom-Json -AsHashtable
Assert-CpuOptions (Read-Options $capture.arguments)
$paths = @{
    Q3 = $base.models.Q3.path
    H1B = Join-Path $WorkRoot 'small-model-checks/models/granite-4.0-h-1b-Q4_K_M.gguf'
}
$plans = @{}
foreach ($name in 'Q3','H1B') {
    foreach ($round in 'Pilot','R1','R2','R3') {
        if ($Action -eq 'Run' -and ($name -ne $Model -or $round -ne $Block)) { continue }
        $plans["$name-$round"] = @(Get-ResidencyPlan $name $round)
    }
}
$receipt = Join-Path $WorkRoot "e9-residency/prepared-$($toolHash.Substring(0,12)).json"
if ($Action -ne 'Run') {
    $snapshot = [NativeResidencyMemory]::Read([Diagnostics.Process]::GetCurrentProcess())
    if ($snapshot.PrivateWorkingSetBytes -eq 0 -or $snapshot.PrivateWorkingSetBytes -gt $snapshot.WorkingSetBytes) {
        throw 'Private working set unavailable'
    }
    $guard = [GraniteNativeStudy.IdleSleepGuard]::new()
    try { $ac = [GraniteNativeStudy.PowerStatus]::ReadACLineStatus() } finally { $guard.Dispose() }
    Write-Host "Verified 24 manifests, pinned runtime, Windows counters and power guard. AC status $ac."
    if ($Action -eq 'Prepare') {
        $verified = @{}
        foreach ($name in 'Q3','H1B') {
            Assert-SmallModelFile $models[$name] $paths[$name] -Hash
            $verified[$name] = @{path=$paths[$name]; lastWriteUtc=(Get-Item $paths[$name]).LastWriteTimeUtc.ToString('o')}
            Write-Host "Verified $name model SHA-256 and size."
        }
        [IO.Directory]::CreateDirectory((Split-Path $receipt)) | Out-Null
        Write-NewJson @{models=$verified; toolSha256=$toolHash; helperSha256=$helperHash; protocolSha256=$protocolHash} $receipt
        Write-Host "Prepared $receipt"
    }
    return
}
if (!$RequireFreshRestart -or !$Model -or !$Block) { throw 'Run requires Model, Block and RequireFreshRestart' }
$plan = $plans["$Model-$Block"]
$prepared = Get-Content $receipt -Raw | ConvertFrom-Json -AsHashtable
if ($prepared.toolSha256 -cne $toolHash -or $prepared.helperSha256 -cne $helperHash -or
    $prepared.protocolSha256 -cne $protocolHash -or $prepared.models[$Model].path -cne $paths[$Model] -or
    $prepared.models[$Model].lastWriteUtc -cne (Get-Item $paths[$Model]).LastWriteTimeUtc.ToString('o')) {
    throw 'Preparation changed. Verify inputs before restarting.'
}
Assert-SmallModelFile $models[$Model] $paths[$Model]
$os = Get-CimInstance Win32_OperatingSystem
$boot = ([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime()
foreach ($path in @($receipt,$PSCommandPath,$memoryHelper,$protocol,$capturePath) + $plan.Path) {
    if ((Get-Item $path).LastWriteTimeUtc -ge $boot.UtcDateTime) { throw 'Use Windows Restart after preparation' }
}
$lock = [IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),'OpenOrCreate','ReadWrite','None')
$guard = $null
try {
    Write-Host 'Waiting for 180 seconds of uptime if needed.'
    while (([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180) {
        if ([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1) { throw 'Connect AC power' }
        Start-Sleep -Seconds 1
    }
    foreach ($folder in 'results','power-guards') {
        $filter = if ($folder -eq 'results') {'environment.json'} else {'*.json'}
        foreach ($record in Get-ChildItem (Join-Path $WorkRoot $folder) -Recurse -File -Filter $filter) {
            $prior = Get-Content $record.FullName -Raw | ConvertFrom-Json -AsHashtable
            $started = if ($folder -eq 'results') {$prior.os.LastBootUpTime} else {$prior['lastBootUtc']}
            if ($started -and ([DateTimeOffset]$started).UtcTicks -eq $boot.UtcTicks) { throw 'Native study already run on this boot. Restart Windows.' }
        }
    }
    $blockPath = Join-Path $WorkRoot "e9-residency/$($plan[0].Id).block.json"
    if (Test-Path $blockPath) { throw 'Block already exists' }
    foreach ($item in $plan) {
        if ((Test-Path (Join-Path $WorkRoot "results/$($item.Id)")) -or
            (Test-Path (Join-Path $WorkRoot "power-guards/$($item.Id).json"))) { throw "Existing run $($item.Id)" }
    }
    $records = @()
    foreach ($item in $plan) {
        if ($item.Position -gt 1) {
            Write-Host 'Waiting 60 seconds between servers.'
            $guard = [GraniteNativeStudy.IdleSleepGuard]::new()
            Start-Sleep -Seconds 60
            $guard.Dispose()
            $guard = $null
        }
        if ([Diagnostics.Process]::GetProcessesByName('llama-server').Count -or
            [Diagnostics.Process]::GetProcessesByName('IBM Granite with TurboQuant (Intel)').Count) { throw 'Close Granite and existing servers' }
        if ([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1) { throw 'Connect AC power' }
        Write-Host "Starting $($item.Id)"
        $result = Invoke-ResidencySession $item $models[$Model] $paths[$Model]
        $records += @{id=$item.Id; position=$item.Position; condition=$item.Condition
            residentProxyBytes=$result.checkpoints.afterChat2.nonPrivateWorkingSetBytes
            minimumAvailableBytes=$result.minimumSampledAvailableBytes}
    }
    Write-NewJson @{model=$Model; block=$Block; bootUtc=$boot.ToString('o'); runs=$records} $blockPath

} finally {
    try { if ($guard) { $guard.Dispose() } } finally { $lock.Dispose() }
}
Write-Host "Block complete. Review $blockPath"
