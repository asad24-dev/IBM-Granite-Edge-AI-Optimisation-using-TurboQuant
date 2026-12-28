#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Predict','Validate','Prepare','Run')][string]$Action,
    [Parameter(Mandatory)][string]$WorkRoot,
    [ValidateSet('H1B-4096')][string]$Profile='H1B-4096',
    [ValidateSet('chat')][string]$RequestFormat='chat',
    [string]$ModelPath,
    [ValidateSet('on','off')][string]$RepackMode,
    [string]$SessionId,
    [string]$RunManifestPath,
    [switch]$RequireFreshRestart
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$WorkRoot=[IO.Path]::GetFullPath($WorkRoot)
function Get-SmallModelPrediction($Config,[int]$Context=4096) {
    $attention=@($Config.layer_types|Where-Object {$_ -ceq 'attention'}).Count
    $recurrent=@($Config.layer_types|Where-Object {$_ -ceq 'mamba'}).Count
    if($attention+$recurrent -ne $Config.num_hidden_layers -or $Config.layer_types.Count -ne $Config.num_hidden_layers){throw 'Unrecognised or inconsistent model layer layout.'}
    if($Config.hidden_size % $Config.num_attention_heads -ne 0){throw 'Attention head dimension is not integral.'}
    $head=[long]($Config.hidden_size/$Config.num_attention_heads)
    $inner=[long]($Config.mamba_n_heads*$Config.mamba_d_head)
    if($inner -ne $Config.hidden_size*$Config.mamba_expand -or $Context -le 0){throw 'Inconsistent recurrent inner dimension or context.'}
    $kv=[long]$attention*$Context*$Config.num_key_value_heads*$head*4L
    $r=[long]$recurrent*($Config.mamba_d_conv-1)*($inner+2L*$Config.mamba_n_groups*$Config.mamba_d_state)*4L
    $s=[long]$recurrent*$inner*$Config.mamba_d_state*4L
    return @{context=$Context;attention_layers=$attention;recurrent_layers=$recurrent;attention_head_dimension=$head;recurrent_inner_dimension=$inner;
        kv_bytes=$kv;recurrent_r_bytes=$r;recurrent_s_bytes=$s;base_recurrent_bytes=($r+$s);
        kv_mib=$kv/1MB;base_recurrent_mib=($r+$s)/1MB;
        basis='F16 K/V on attention layers; single-cell F32 recurrent R/S layout from the pinned runtime. Excludes checkpoint copies.';
        repack_prediction=$null;total_memory_prediction=$null}
}
function Assert-SmallModelFile($Candidate,[string]$Path,[switch]$Hash) {
    $item=Get-Item -LiteralPath $Path
    if($item.Length -ne $Candidate.bytes){throw 'Model size differs from the pinned official file.'}
    if($Hash -and (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $Candidate.sha256){throw 'Model SHA-256 differs from the pinned official file.'}
}
function Close-SmallModelResources($Resources) {
    $failures=[Collections.Generic.List[string]]::new()
    $released=$false
    foreach($name in @('server','samples','client','guard')){
        if($null -eq $Resources[$name]){continue}
        try{$Resources[$name].Dispose();if($name -eq 'guard'){$released=$true}}
        catch{$failures.Add("${name}: $($_.Exception.Message)")}
    }
    return @{failures=$failures.ToArray();powerGuardReleased=$released}
}
function Get-SmallModelChatCount($Response) {
    if($Response.object -cne 'response.input_tokens' -or
       ($Response.input_tokens -isnot [int] -and $Response.input_tokens -isnot [long]) -or
       $Response.input_tokens -lt 1 -or $Response.input_tokens -gt 4096){throw 'Invalid chat-template token-count evidence.'}
    return $Response.input_tokens
}
function Get-SmallModelChatResult($Response,[int]$ExpectedTokens) {
    if($Response.choices -isnot [array] -or $Response.choices.Count -ne 1){throw 'Expected one chat response choice.'}
    $choice=$Response.choices[0]
    if($choice.message.role -cne 'assistant' -or
       ($null -ne $choice.message.content -and $choice.message.content -isnot [string]) -or
       $choice.finish_reason -cnotin @('stop','length')){throw 'Unsupported chat response shape or finish reason.'}
    if(($Response.usage.prompt_tokens -isnot [int] -and $Response.usage.prompt_tokens -isnot [long]) -or $Response.usage.prompt_tokens -ne $ExpectedTokens -or
       ($Response.usage.completion_tokens -isnot [int] -and $Response.usage.completion_tokens -isnot [long]) -or
       $Response.usage.completion_tokens -lt 0 -or $Response.usage.completion_tokens -gt 128){throw 'Chat usage/token-count mismatch.'}
    return @{countedInputTokens=$ExpectedTokens;tokensEvaluated=$Response.usage.prompt_tokens;
        tokensPredicted=$Response.usage.completion_tokens;stopType=$choice.finish_reason;
        truncated=($choice.finish_reason -ceq 'length');
        responseNonempty=(-not [string]::IsNullOrWhiteSpace([string]$choice.message.content));
        timings=$(if($Response.ContainsKey('timings')){$Response.timings}else{$null})}
}
$catalogRelative='experiments/protocols/8gb-windows-laptop/small-model-candidates.json'
$catalogPath=Join-Path $repository $catalogRelative
$catalog=Get-Content -LiteralPath $catalogPath -Raw|ConvertFrom-Json -AsHashtable
$predictions=@(foreach($candidate in $catalog.models){
    $path=Join-Path $repository $candidate.config_path
    if((Get-FileHash -LiteralPath $path).Hash -cne $candidate.config_sha256){throw 'Pinned model config changed.'}
    @{profile=$candidate.profile;prediction=(Get-SmallModelPrediction (Get-Content -LiteralPath $path -Raw|ConvertFrom-Json -AsHashtable))}
})
if($Action -eq 'Predict'){$predictions|ConvertTo-Json -Depth 8;return}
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
foreach($name in @('Write-NewJson','Read-Memory','Read-Options','Assert-CpuOptions','Read-NativeAllocations','Sample-Now','Wait-Observed','Request-Json','Token-Count')){
    $helper=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw "Missing reviewed native helper: $name"}
    Invoke-Expression $helper[0].Extent.Text
}
foreach($pair in @(@($ast,'public static class NativeStudy'),@([Management.Automation.Language.Parser]::ParseFile($awake,[ref]$tokens,[ref]$errors),'public static class PowerStatus'))){
    $source=@($pair[0].FindAll({param($n)$n -is [Management.Automation.Language.StringConstantExpressionAst]},$true)|Where-Object {$_.Value.Contains($pair[1])})
    if($source.Count -ne 1){throw 'Reviewed Windows helper source unavailable.'}
    Add-Type -TypeDefinition $source[0].Value
}
$basePath=Join-Path $WorkRoot 'prepared.json'
$base=Get-Content -LiteralPath $basePath -Raw|ConvertFrom-Json -AsHashtable
$server=@($base.runtimeFiles|Where-Object name -ceq 'llama-server.exe')
if($base.sourceCommit -cne '519f0c594a8e31467d2e2f2cf17054c9e7e11536' -or $server.Count -ne 1 -or
   $server[0].sha256 -cne 'D7629CEDF44EFA2F0ED0B7A5E700B4A05B890728F18C436979E0770D1CF09917'){throw 'Prepared runtime is not the pinned packaged CPU engine.'}
foreach($file in $base.runtimeFiles){if((Get-FileHash -LiteralPath $file.staged).Hash -cne $file.sha256){throw 'Staged runtime closure changed.'}}
$capturePath=Join-Path $WorkRoot 'captured-settings/Q2-4096.json'
if((Get-FileHash -LiteralPath $capturePath).Hash -cne 'D1DE7C85C61CA5C7AFA9B159DD387B8D348DCD777152AEA48F4C0242048A7CFA'){throw 'Baseline 4K argument capture changed.'}
$capture=Get-Content -LiteralPath $capturePath -Raw|ConvertFrom-Json -AsHashtable
Assert-CpuOptions $capture.options
$requestPath=Join-Path $repository 'experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/Q3-4096/request.json'
$requestHash=(Get-FileHash $requestPath).Hash
if($requestHash -cne '3001DA7A076E177F0DDEE834272154E129D9EEEAFA3075A6423BC7441FB37369'){throw 'E10 reference request changed.'}
$body=Get-Content $requestPath -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
$body.stream=$false
if($body.max_tokens -ne 128 -or $body.cache_prompt){throw 'Unexpected request settings.'}
if($Action -eq 'Validate'){
    $memory=Read-Memory
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    try{$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus()}finally{$guard.Dispose()}
    [pscustomobject]@{status='validated-without-inference';availableMiB=$memory.availableBytes/1MB;acLineStatus=$ac;
        runtime='pinned closure verified';models='Not required by Validate; each needs Prepare before Run';profiles=@('H1B-4096')}
    return
}
if(-not $Profile){throw 'Select one bounded small-model profile.'}
$candidate=@($catalog.models|Where-Object {$_['profile'] -ceq $Profile})[0]
$prediction=@($predictions|Where-Object {$_['profile'] -ceq $Profile})[0].prediction
$preparedFolder=Join-Path $WorkRoot 'small-model-checks/prepared'
$sourceHash=(Get-FileHash -LiteralPath $PSCommandPath).Hash
$preparedPath=Join-Path $preparedFolder "$Profile.$RequestFormat.$($sourceHash.Substring(0,12)).json"
if($Action -eq 'Prepare'){
    if(-not $ModelPath){throw 'Prepare needs the downloaded official ModelPath.'}
    $ModelPath=[IO.Path]::GetFullPath($ModelPath)
    if($ModelPath.StartsWith($repository+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Keep model weights outside the repository.'}
    if(Test-Path -LiteralPath $preparedPath){throw 'Model preparation exists; nothing overwritten.'}
    Assert-SmallModelFile $candidate $ModelPath -Hash
    [IO.Directory]::CreateDirectory($preparedFolder)|Out-Null
    $item=Get-Item -LiteralPath $ModelPath
    Write-NewJson @{profile=$Profile;requestFormat=$RequestFormat;preparedUtc=[DateTimeOffset]::UtcNow.ToString('o');modelPath=$ModelPath;modelSha256=$candidate.sha256;
        modelBytes=$item.Length;modelLastWriteUtc=$item.LastWriteTimeUtc.ToString('o');catalogSha256=(Get-FileHash $catalogPath).Hash;
        scriptSha256=(Get-FileHash $PSCommandPath).Hash;prediction=$prediction} $preparedPath
    "Model verified and prepared without execution: $preparedPath. Use Windows Restart before Run."
    return
}
if(-not $RequireFreshRestart -or -not $RunManifestPath -or $SessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$'){throw 'Run needs a new SessionId, RunManifestPath and -RequireFreshRestart.'}
$manifest=Get-Content -LiteralPath $RunManifestPath -Raw|ConvertFrom-Json -AsHashtable
if($manifest.source_request_sha256 -cne $requestHash -or $manifest.position -notin 1,2 -or $manifest.deadline_seconds -ne 900){throw 'Wrong long workload.'}
if($Profile -cne 'H1B-4096' -or $RequestFormat -cne 'chat' -or $RepackMode -cnotin @('on','off') -or $manifest.repack_mode -cne $RepackMode){throw 'E9 requires matching H1B chat and repack mode.'}
if($manifest.status -cne 'planned-not-run' -or $manifest.run_id -cne $SessionId -or $manifest.profile -cne $Profile -or $manifest.request_format -cne $RequestFormat -or
   $manifest.model_sha256 -cne $candidate.sha256 -or $manifest.tool_sha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Planned small-model manifest differs from this execution.'}
$prepared=Get-Content -LiteralPath $preparedPath -Raw|ConvertFrom-Json -AsHashtable
if($prepared.requestFormat -cne $RequestFormat -or $prepared.modelSha256 -cne $candidate.sha256 -or $prepared.catalogSha256 -cne (Get-FileHash $catalogPath).Hash -or
   $prepared.scriptSha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Small-model preparation changed; review and prepare a new condition.'}
Assert-SmallModelFile $candidate $prepared.modelPath
if((Get-Item $prepared.modelPath).LastWriteTimeUtc -ne ([DateTimeOffset]$prepared.modelLastWriteUtc).UtcDateTime){throw 'Model metadata changed; reverify before a new run.'}
$os=Get-CimInstance Win32_OperatingSystem;$boot=([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime()
$latest=[DateTimeOffset]$prepared.preparedUtc
foreach($path in @($PSCommandPath,$RunManifestPath,$catalogPath,$preparedPath)){$modified=[DateTimeOffset](Get-Item $path).LastWriteTimeUtc;if($modified -gt $latest){$latest=$modified}}
if($boot -le $latest -or ([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180){throw 'Restart after final preparation and wait at least three minutes.'}
if(@([Diagnostics.Process]::GetProcessesByName('llama-server')).Count -or @([Diagnostics.Process]::GetProcessesByName('IBM Granite with TurboQuant (Intel)')).Count){throw 'Close Granite and existing model servers first.'}
$prior=@(foreach($record in Get-ChildItem (Join-Path $WorkRoot 'results') -Filter environment.json -Recurse -File){
    $old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable
    if(([DateTimeOffset]$old.os.LastBootUpTime).UtcTicks -eq $boot.UtcTicks){$record.Directory.Name}
})
if($prior.Count -ne ($manifest.position-1)){throw 'Unexpected native run count this boot.'}
if($manifest.position -eq 2){
    if($prior[0] -cne $manifest.previous_run){throw 'Unexpected first run.'}
    $first=Get-Content (Join-Path $WorkRoot "results/$($prior[0])/session-end.json") -Raw|ConvertFrom-Json
    if($first.outcome -ne 'completed' -or !$first.powerGuardReleased -or ([DateTimeOffset]::UtcNow-([DateTimeOffset]$first.endedUtc)).TotalSeconds -lt 60){throw 'First run or cooldown incomplete.'}
}
$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus();if($ac -ne 1){throw 'Connect the charger; confirmed AC power is required.'}
$sessionRoot=Join-Path $WorkRoot "results/$SessionId";$guardPath=Join-Path $WorkRoot "power-guards/$SessionId.json"
if((Test-Path $sessionRoot) -or (Test-Path $guardPath)){throw 'Run ID exists; nothing overwritten.'}
$lock=[IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
$guard=$null;$script:server=$null;$script:samples=$null;$client=$null;$script:minimumAvailable=[double]::PositiveInfinity
$row=[ordered]@{repackMode=$RepackMode;profile=$Profile;requestFormat=$RequestFormat;outcome='incomplete';reason=$null;context=4096;prediction=$prediction;healthReadySeconds=$null;
    inputTokens=$null;predictedTokens=$null;responseNonempty=$null;requestWallSeconds=$null;minimumSampledAvailableBytes=$null}
$power=[ordered]@{sessionId=$SessionId;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');lastBootUtc=$boot.ToString('o');acLineStatus=$ac;
    scriptSha256=(Get-FileHash $PSCommandPath).Hash;manifestSha256=(Get-FileHash $RunManifestPath).Hash;released=$false}
try{
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    $runRoot=Join-Path $sessionRoot $Profile;[IO.Directory]::CreateDirectory($runRoot)|Out-Null
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($guardPath))|Out-Null
    Write-NewJson $power $guardPath
    $power.activePowerScheme=(@(& powercfg.exe /GETACTIVESCHEME)-join ' ').Trim();if($LASTEXITCODE -ne 0){throw 'Could not read the power scheme.'}
    Write-NewJson @{sessionId=$SessionId;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');os=($os|Select-Object Caption,Version,BuildNumber,LastBootUpTime);
        disk=(Get-PSDrive C|Select-Object Used,Free);model=$prepared;candidate=$candidate;runtimeSourceCommit=$base.sourceCommit;prediction=$prediction;
        reuse=@{diagnosticSha256=$nativeHash;awakeSha256=$awakeHash};sampleIntervalSeconds=1;availableMemoryStopMiB=512;
        startupDeadlineSeconds=30;requestDeadlineSeconds=900;requestFormat=$RequestFormat;position=$manifest.position;cacheCondition='Fresh server per condition, file cache uncontrolled'} (Join-Path $sessionRoot 'environment.json')
    $self=[Diagnostics.Process]::GetCurrentProcess();$script:clock=[Diagnostics.Stopwatch]::StartNew();$script:nextSample=0.0;$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='before_start'
    $script:samples=[IO.StreamWriter]::new([IO.File]::Open((Join-Path $runRoot 'samples.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read),[Text.UTF8Encoding]::new($false));$script:samples.AutoFlush=$true
    $before=Sample-Now -Force;$row.availableBeforeBytes=$before.availableBytes
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$port=$listener.LocalEndpoint.Port;$listener.Stop()
    $arguments=[Collections.Generic.List[string]]::new()
    for($i=0;$i -lt $capture.arguments.Count;$i++){$arg=[string]$capture.arguments[$i];$arguments.Add($arg);if($arg -in @('--port','--model','--ctx-size')){$i++;$arguments.Add($(switch($arg){'--port'{[string]$port};'--model'{$prepared.modelPath};'--ctx-size'{'4096'}}))}}
    if(@($arguments | Where-Object {$_ -in @('--repack','--no-repack','-nr')}).Count){throw 'Conflicting repack settings.'}
    $arguments.Add($(if($RepackMode -ceq 'on'){'--repack'}else{'--no-repack'}))
    $arguments.Add('--log-verbosity');$arguments.Add('4')
    $executable=Join-Path $WorkRoot 'runtime-cpu/llama-server.exe'
    Write-NewJson @{executable=$executable;arguments=$arguments.ToArray();sourceCaptureSha256=(Get-FileHash $capturePath).Hash} (Join-Path $runRoot 'command.json')
    $handler=[Net.Http.SocketsHttpHandler]::new();$handler.UseProxy=$false;$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.BaseAddress=[Uri]"http://127.0.0.1:$port/";$client.Timeout=[Threading.Timeout]::InfiniteTimeSpan
    $script:phase='load';$start=$script:clock.Elapsed.TotalSeconds;$script:server=[NativeStudyServer]::new($executable,$arguments.ToArray(),$runRoot);$healthy=$false
    while($script:clock.Elapsed.TotalSeconds-$start -lt 30){try{$health=Request-Json '/health' $null 1;if($health.status -eq 'ok'){$healthy=$true;break}}catch{if($_.Exception.Message -match 'memory_floor|server_exited'){throw}};Sample-Now|Out-Null;[Threading.Thread]::Sleep(100)}
    if(-not $healthy){throw 'deadline:startup_30_seconds'}
    $row.healthReadySeconds=$script:clock.Elapsed.TotalSeconds-$start;$afterLoad=Sample-Now -Force;$row.afterLoadWorkingSetBytes=$afterLoad.workingSetBytes;$row.afterLoadPrivateBytes=$afterLoad.privateBytes
    $script:phase='count_long_prompt'
    $count=Get-SmallModelChatCount (Request-Json '/v1/chat/completions/input_tokens' $body 30)
    if($count -lt 3072 -or $count -gt 3400){throw 'Unexpected long input size.'}
    if($manifest.position -eq 2){
        $previous=Get-Content (Join-Path $WorkRoot "results/$($prior[0])/$Profile/summary.json") -Raw|ConvertFrom-Json
        if($previous.inputTokens -ne $count -or $previous.repackMode -eq $RepackMode){throw 'Pair mismatch.'}
    }
    Write-NewJson $body (Join-Path $runRoot 'request.json')
    Write-Host "Starting H1B repack $RepackMode with $count input tokens."
    $script:phase='long_prompt';Sample-Now -Force|Out-Null;$start=$script:clock.Elapsed.TotalSeconds
    $answer=Request-Json '/v1/chat/completions' $body 900
    $row.requestWallSeconds=$script:clock.Elapsed.TotalSeconds-$start
    $requestEvidence=Get-SmallModelChatResult $answer $count
    $requestEvidence.requestWallSeconds=$row.requestWallSeconds
    Write-NewJson $requestEvidence (Join-Path $runRoot 'long-timings.json')
    $t=$requestEvidence.timings
    if(!$t -or $t.prompt_n -ne $count -or $t.cache_n -ne 0 -or $t.predicted_n -ne $requestEvidence.tokensPredicted -or $t.prompt_ms -le 0 -or $t.predicted_ms -le 0){throw 'Invalid timing or reuse evidence.'}
    $row.inputTokens=$count;$row.predictedTokens=$requestEvidence.tokensPredicted;$row.responseNonempty=$requestEvidence.responseNonempty
    $script:phase='after_long';$afterLong=Sample-Now -Force;$row.afterLongWorkingSetBytes=$afterLong.workingSetBytes;$row.afterLongPrivateBytes=$afterLong.privateBytes
    $row.outcome=if($row.responseNonempty -and $row.predictedTokens -gt 0){'completed'}else{'completed-empty-answer-needs-review'}
}catch{$row.reason=$_.Exception.Message;$row.outcome=if($row.reason -match 'memory_floor'){'stopped-low-memory'}elseif($row.reason -match 'deadline|cancelled|canceled'){'stopped-deadline'}else{'failed'}}finally{
    try{
    $cleanup=Close-SmallModelResources @{server=$script:server;samples=$script:samples;client=$client;guard=$guard}
    $script:server=$null;$power.released=$cleanup.powerGuardReleased;$row.cleanupFailures=$cleanup.failures
    if($cleanup.failures.Count){$row.outcome='cleanup-failed-needs-review'}
    if(Test-Path -LiteralPath $sessionRoot){
        $row.minimumSampledAvailableBytes=if([double]::IsPositiveInfinity($script:minimumAvailable)){$null}else{$script:minimumAvailable}
        $lines=@(foreach($name in @('stdout.log','stderr.log')){if(Test-Path (Join-Path $runRoot $name)){Get-Content (Join-Path $runRoot $name)}})
        $row.allocations=Read-NativeAllocations $lines
        if($row.outcome -eq 'completed' -and $row.allocations.allocationCaptureStatus -ne 'reported-components-extracted'){$row.outcome='completed-allocation-incomplete-needs-review'}
        if($row.outcome -eq 'completed' -and (($RepackMode -eq 'on' -and $row.allocations.values.repackMiB -le 0) -or ($RepackMode -eq 'off' -and $null -ne $row.allocations.values.repackMiB))){$row.outcome='unexpected-repack-needs-review'}
        $row.predictionMatches=@{kv=($null -ne $row.allocations.values.kvMiB -and [math]::Abs($row.allocations.values.kvMiB-$prediction.kv_mib) -le 0.0051);
            baseRecurrent=($null -ne $row.allocations.values.recurrentMiB -and [math]::Abs($row.allocations.values.recurrentMiB-$prediction.base_recurrent_mib) -le 0.0051)}
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        Write-NewJson @{sessionId=$SessionId;endedUtc=[DateTimeOffset]::UtcNow.ToString('o');outcome=$row.outcome;powerGuardReleased=$power.released;scope='Startup and one long native request only; no app, quality, pressure or stability conclusion'} (Join-Path $sessionRoot 'session-end.json')
        $power.endedUtc=[DateTimeOffset]::UtcNow.ToString('o');[IO.File]::WriteAllText($guardPath,($power|ConvertTo-Json -Depth 8)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    }
    }finally{$lock.Dispose()}
}
Write-Output "Finished ${Profile}: $($row.outcome). Review $sessionRoot before another run."
if($row.outcome -ne 'completed'){throw 'Small-model check needs review; do not retry the same ID.'}
