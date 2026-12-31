#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Predict','Validate','Prepare','Run')][string]$Action,
    [Parameter(Mandatory)][string]$WorkRoot,
    [ValidateSet('H1B-4096','H350M-4096')][string]$Profile,
    [ValidateSet('raw-completion','chat')][string]$RequestFormat='raw-completion',
    [string]$ModelPath,
    [string]$SessionId,
    [string]$RunManifestPath,
    [switch]$Flash64,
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
function New-SmallModelChatRequest([string]$Prompt) {
    if([string]::IsNullOrWhiteSpace($Prompt)){throw 'Chat input must be nonempty.'}
    # User-only messages isolate chat formatting from additional system text.
    # The app uses these endpoints but also adds its own system instruction.
    return @{model='local-granite';messages=@(@{role='user';content=$Prompt});
        max_tokens=128;temperature=0;seed=42;cache_prompt=$false;stream=$false}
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
if($Action -eq 'Validate'){
    $memory=Read-Memory
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    try{$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus()}finally{$guard.Dispose()}
    [pscustomobject]@{status='validated-without-inference';availableMiB=$memory.availableBytes/1MB;acLineStatus=$ac;
        runtime='pinned closure verified';models='Not required by Validate; each needs Prepare before Run';profiles=$predictions.profile}
    return
}
if(-not $Profile){throw 'Select one bounded small-model profile.'}
$candidate=@($catalog.models|Where-Object {$_['profile'] -ceq $Profile})[0]
$prediction=@($predictions|Where-Object {$_['profile'] -ceq $Profile})[0].prediction
$preparedFolder=Join-Path $WorkRoot 'small-model-checks/prepared'
$sourceHash=(Get-FileHash -LiteralPath $PSCommandPath).Hash
if ($Flash64 -and $RequestFormat -cne 'chat') { throw 'Flash64 requires chat.' }
$setting = if ($Flash64) { '.flash64' } else { '' }
$preparedPath=Join-Path $preparedFolder "$Profile.$RequestFormat$setting.$($sourceHash.Substring(0,12)).json"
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
if($manifest.status -cne 'planned-not-run' -or $manifest.run_id -cne $SessionId -or $manifest.profile -cne $Profile -or $manifest.request_format -cne $RequestFormat -or
   $manifest.model_sha256 -cne $candidate.sha256 -or $manifest.tool_sha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Planned small-model manifest differs from this execution.'}
$expectedId = switch ($Profile) {
    'H1B-4096' { 'NATIVE-8GB-H1B-Q4-4K-U64-FAON-121' }
    'H350M-4096' { 'NATIVE-8GB-H350M-Q4-4K-U64-FAON-122' }
}
if ($Flash64) {
    $protocol = 'experiments/protocols/8gb-windows-laptop/native-settings-confirmation.md'
    $fixed = $manifest.fixed_settings
    if ($SessionId -cne $expectedId -or $manifest.protocol -cne $protocol -or
        $manifest.protocol_sha256 -cne (Get-FileHash (Join-Path $repository $protocol)).Hash -or
        $fixed.effective_microbatch -ne 64 -or $fixed.flash_attention -cne 'on' -or
        $fixed.batch -ne 128 -or $fixed.threads -ne 8 -or $fixed.context_tokens -ne 4096 -or
        $manifest.bounds.available_memory_stop_mib -ne 512 -or $manifest.conditions.settling_seconds -ne 180) {
        throw 'Unexpected Flash64 manifest or protocol.'
    }
} elseif ($SessionId -ceq $expectedId -or $manifest.fixed_settings.flash_attention -ne 'off') {
    throw 'Unexpected model settings. Check the requested profile.'
}
$prepared=Get-Content -LiteralPath $preparedPath -Raw|ConvertFrom-Json -AsHashtable
if($prepared.requestFormat -cne $RequestFormat -or $prepared.modelSha256 -cne $candidate.sha256 -or $prepared.catalogSha256 -cne (Get-FileHash $catalogPath).Hash -or
   $prepared.scriptSha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Small-model preparation changed; review and prepare a new condition.'}
Assert-SmallModelFile $candidate $prepared.modelPath
if((Get-Item $prepared.modelPath).LastWriteTimeUtc -ne ([DateTimeOffset]$prepared.modelLastWriteUtc).UtcDateTime){throw 'Model metadata changed; reverify before a new run.'}
$os=Get-CimInstance Win32_OperatingSystem;$boot=([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime()
$latest=[DateTimeOffset]$prepared.preparedUtc
foreach($path in @($PSCommandPath,$RunManifestPath,$catalogPath,$preparedPath)){$modified=[DateTimeOffset](Get-Item $path).LastWriteTimeUtc;if($modified -gt $latest){$latest=$modified}}
if ($boot -le $latest) { throw 'Restart after final preparation.' }
if ($Flash64) {
    Write-Host 'Waiting for 180 seconds of uptime if needed.'
    while (([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180) {
        if ([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1) { throw 'Connect the charger.' }
        Start-Sleep -Seconds 1
    }
} elseif (([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180) { throw 'Wait at least three minutes after restart.' }
if(@([Diagnostics.Process]::GetProcessesByName('llama-server')).Count -or @([Diagnostics.Process]::GetProcessesByName('IBM Granite with TurboQuant (Intel)')).Count){throw 'Close Granite and existing model servers first.'}
foreach($record in Get-ChildItem (Join-Path $WorkRoot 'results') -Filter environment.json -Recurse -File){$old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable;if(([DateTimeOffset]$old.os.LastBootUpTime).UtcTicks -eq $boot.UtcTicks){throw 'This boot already has a native attempt; Restart for a separate small-model check.'}}
$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus();if($ac -ne 1){throw 'Connect the charger; confirmed AC power is required.'}
$sessionRoot=Join-Path $WorkRoot "results/$SessionId";$guardPath=Join-Path $WorkRoot "power-guards/$SessionId.json"
if((Test-Path $sessionRoot) -or (Test-Path $guardPath)){throw 'Run ID exists; nothing overwritten.'}
$lock=[IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
$guard=$null;$script:server=$null;$script:samples=$null;$client=$null;$script:minimumAvailable=[double]::PositiveInfinity
$row=[ordered]@{profile=$Profile;requestFormat=$RequestFormat;outcome='incomplete';reason=$null;context=4096;prediction=$prediction;healthReadySeconds=$null;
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
        startupDeadlineSeconds=30;shortDeadlineSeconds=120;requestFormat=$RequestFormat;cacheCondition='Restart-first-use; file cache not verified cold; normal engine warmup enabled'} (Join-Path $sessionRoot 'environment.json')
    $self=[Diagnostics.Process]::GetCurrentProcess();$script:clock=[Diagnostics.Stopwatch]::StartNew();$script:nextSample=0.0;$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='before_start'
    $script:samples=[IO.StreamWriter]::new([IO.File]::Open((Join-Path $runRoot 'samples.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read),[Text.UTF8Encoding]::new($false));$script:samples.AutoFlush=$true
    $before=Sample-Now -Force;$row.availableBeforeBytes=$before.availableBytes
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$port=$listener.LocalEndpoint.Port;$listener.Stop()
    $arguments=[Collections.Generic.List[string]]::new()
    for($i=0;$i -lt $capture.arguments.Count;$i++){$arg=[string]$capture.arguments[$i];$arguments.Add($arg);if($arg -in @('--port','--model','--ctx-size')){$i++;$arguments.Add($(switch($arg){'--port'{[string]$port};'--model'{$prepared.modelPath};'--ctx-size'{'4096'}}))}}
    if ($Flash64) {
        $at = $arguments.IndexOf('--flash-attn')
        if ($at -lt 0 -or $arguments[$at+1] -cne 'off' -or $arguments.Contains('--ubatch-size')) {
            throw 'Unexpected captured settings.'
        }
        $arguments[$at+1] = 'on'
        $arguments.Add('--ubatch-size')
        $arguments.Add('64')
    }
    $arguments.Add('--log-verbosity');$arguments.Add('4')
    $executable=Join-Path $WorkRoot 'runtime-cpu/llama-server.exe'
    Write-NewJson @{executable=$executable;arguments=$arguments.ToArray();sourceCaptureSha256=(Get-FileHash $capturePath).Hash} (Join-Path $runRoot 'command.json')
    $handler=[Net.Http.SocketsHttpHandler]::new();$handler.UseProxy=$false;$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.BaseAddress=[Uri]"http://127.0.0.1:$port/";$client.Timeout=[Threading.Timeout]::InfiniteTimeSpan
    $script:phase='load';$start=$script:clock.Elapsed.TotalSeconds;$script:server=[NativeStudyServer]::new($executable,$arguments.ToArray(),$runRoot);$healthy=$false
    while($script:clock.Elapsed.TotalSeconds-$start -lt 30){try{$health=Request-Json '/health' $null 1;if($health.status -eq 'ok'){$healthy=$true;break}}catch{if($_.Exception.Message -match 'memory_floor|server_exited'){throw}};Sample-Now|Out-Null;[Threading.Thread]::Sleep(100)}
    if(-not $healthy){throw 'deadline:startup_30_seconds'}
    $row.healthReadySeconds=$script:clock.Elapsed.TotalSeconds-$start;$afterLoad=Sample-Now -Force;$row.afterLoadWorkingSetBytes=$afterLoad.workingSetBytes;$row.afterLoadPrivateBytes=$afterLoad.privateBytes
    $prompt='Explain what a computer network is in three sentences.';$script:phase='count_short_prompt'
    if($RequestFormat -ceq 'chat'){
        $body=New-SmallModelChatRequest $prompt
        $count=Get-SmallModelChatCount (Request-Json '/v1/chat/completions/input_tokens' $body 30)
        $endpoint='/v1/chat/completions'
    }else{
        $count=Token-Count $prompt
        $body=@{prompt=$prompt;n_predict=128;temperature=0;seed=42;cache_prompt=$false;stream=$false}
        $endpoint='/completion'
    }
    if($count -le 0 -or $count+128 -ge 4096){throw 'short_prompt_token_budget_invalid'}
    Write-NewJson @{prompt=$prompt;requestFormat=$RequestFormat;endpoint=$endpoint;request=$body;countedTokens=$count;
        countMethod=$(if($RequestFormat -ceq 'chat'){'server chat-template input_tokens endpoint'}else{'tokenize with add_special=true'});
        nPredict=128;deadlineSeconds=120;temperature=0;seed=42;cachePrompt=$false} (Join-Path $runRoot 'short-prompt-definition.json')
    $script:phase='short_prompt';Sample-Now -Force|Out-Null;$start=$script:clock.Elapsed.TotalSeconds
    $answer=Request-Json $endpoint $body 120
    $row.requestWallSeconds=$script:clock.Elapsed.TotalSeconds-$start
    $requestEvidence=if($RequestFormat -ceq 'chat'){Get-SmallModelChatResult $answer $count}else{
        if($answer.tokens_evaluated -ne $count){throw 'Tokenizer and evaluated input counts differ.'}
        @{timings=$answer.timings;countedInputTokens=$count;tokensEvaluated=$answer.tokens_evaluated;tokensPredicted=$answer.tokens_predicted;
            stopType=$answer.stop_type;truncated=$answer.truncated;responseNonempty=(-not [string]::IsNullOrWhiteSpace([string]$answer.content))}
    }
    $requestEvidence.requestWallSeconds=$row.requestWallSeconds
    Write-NewJson $requestEvidence (Join-Path $runRoot 'short-timings.json')
    $row.inputTokens=$count;$row.predictedTokens=$requestEvidence.tokensPredicted;$row.responseNonempty=$requestEvidence.responseNonempty
    $script:phase='after_short';$afterShort=Sample-Now -Force;$row.afterShortWorkingSetBytes=$afterShort.workingSetBytes;$row.afterShortPrivateBytes=$afterShort.privateBytes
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
        if ($Flash64 -and $row.outcome -ceq 'completed') {
            $checks = @('llama_context:\s*n_ctx\s*=\s*4096\b','n_batch\s*=\s*128\b','n_ubatch\s*=\s*64\b',
                'flash_attn\s*=\s*enabled\b','n_threads\s*=\s*8\s*\(n_threads_batch\s*=\s*8\)')
            foreach ($pattern in $checks) {
                if (@($lines -match $pattern).Count -ne 1) { $row.outcome='completed-settings-need-review' }
            }
            if ($null -eq $row.allocations.values.computeMiB -or $row.allocations.values.computeMiB -le 0) {
                $row.outcome='completed-compute-buffer-needs-review'
            }
        }
        if($row.outcome -eq 'completed' -and $row.allocations.allocationCaptureStatus -ne 'reported-components-extracted'){$row.outcome='completed-allocation-incomplete-needs-review'}
        $row.predictionMatches=@{kv=($null -ne $row.allocations.values.kvMiB -and [math]::Abs($row.allocations.values.kvMiB-$prediction.kv_mib) -le 0.0051);
            baseRecurrent=($null -ne $row.allocations.values.recurrentMiB -and [math]::Abs($row.allocations.values.recurrentMiB-$prediction.base_recurrent_mib) -le 0.0051)}
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        Write-NewJson @{sessionId=$SessionId;endedUtc=[DateTimeOffset]::UtcNow.ToString('o');outcome=$row.outcome;powerGuardReleased=$power.released;scope='Startup and one short native request only; no app, quality, pressure or stability conclusion'} (Join-Path $sessionRoot 'session-end.json')
        $power.endedUtc=[DateTimeOffset]::UtcNow.ToString('o');[IO.File]::WriteAllText($guardPath,($power|ConvertTo-Json -Depth 8)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    }
    }finally{$lock.Dispose()}
}
Write-Output "Finished ${Profile}: $($row.outcome). Review $sessionRoot before another run."
if($row.outcome -ne 'completed'){throw 'Small-model check needs review; do not retry the same ID.'}
