#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Validate','Prepare','Run')][string]$Action,
    [Parameter(Mandatory)][string]$WorkRoot,
    [ValidateSet('Q3-4096')][string]$Profile='Q3-4096',
    [ValidateSet('on','off')][string]$RepackMode,
    [ValidateSet('raw-completion')][string]$RequestFormat='raw-completion',
    [string]$ModelPath,
    [string]$SessionId,
    [string]$RunManifestPath,
    [switch]$RequireFreshRestart
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$WorkRoot=[IO.Path]::GetFullPath($WorkRoot)
function Get-RepackArguments([string[]]$Captured,[string]$Mode,[string]$Path,[int]$Port) {
    if($Mode -cnotin @('on','off')){throw 'Unsupported REPACK mode.'}
    if(@($Captured|Where-Object {$_ -in @('--repack','--no-repack','-nr')}).Count){throw 'Baseline already overrides REPACK.'}
    $result=[Collections.Generic.List[string]]::new()
    $seen=@{}
    for($i=0;$i -lt $Captured.Count;$i++){
        $arg=$Captured[$i];$result.Add($arg)
        if($arg -in @('--port','--model','--ctx-size')){
            if($seen.ContainsKey($arg) -or $i+1 -ge $Captured.Count){throw 'Duplicate or missing model/port/context value.'}
            $seen[$arg]=$true;$i++
            $result.Add($(switch($arg){'--port'{[string]$Port};'--model'{$Path};'--ctx-size'{'4096'}}))
        }
    }
    if($seen.Count -ne 3){throw 'Missing required captured arguments.'}
    $result.Add('--log-verbosity');$result.Add('4')
    $result.Add($(if($Mode -ceq 'on'){'--repack'}else{'--no-repack'}))
    return ,$result.ToArray()
}
function Assert-RepackManifest($Manifest,[string]$Id,[string]$Mode,[string]$SourceHash) {
    if($Manifest.status -cne 'planned-not-run' -or $Manifest.run_id -cne $Id -or
       $Manifest.profile -cne 'Q3-4096' -or $Manifest.repack_mode -cne $Mode -or
       $Manifest.tool_sha256 -cne $SourceHash -or $Manifest.request_format -cne 'raw-completion' -or
       $Manifest.model_sha256 -cne 'BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29' -or
       $Manifest.long_deadline_seconds -ne 600){throw 'Planned REPACK condition differs from execution.'}
}
function Get-RepackReportStatus([string]$Mode,$MiB) {
    if($Mode -ceq 'on'){
        if($null -ne $MiB -and [math]::Abs($MiB-352.125) -le 0.0051){return 'expected-buffer-reported'}
    }elseif($Mode -ceq 'off'){
        if($null -eq $MiB){return 'no-buffer-reported'}
        if($MiB -eq 0){return 'zero-buffer-reported'}
    }
    return 'unexpected-repack-report'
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
foreach($name in @('Write-NewJson','Read-Memory','Read-Options','Assert-CpuOptions','Read-NativeAllocations','Sample-Now','Wait-Observed','Request-Json','Token-Count','Get-LongPromptSpec')){
    $helper=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw "Missing reviewed native helper: $name"}
    Invoke-Expression $helper[0].Extent.Text
}
foreach($pair in @(@($ast,'public static class NativeStudy'),@([Management.Automation.Language.Parser]::ParseFile($awake,[ref]$tokens,[ref]$errors),'public static class PowerStatus'))){
    $source=@($pair[0].FindAll({param($n)$n -is [Management.Automation.Language.StringConstantExpressionAst]},$true)|Where-Object {$_.Value.Contains($pair[1])})
    if($source.Count -ne 1){throw 'Reviewed Windows helper source unavailable.'}
    Add-Type -TypeDefinition $source[0].Value
}
$shared=Join-Path $PSScriptRoot 'Invoke-NativeSmallModelCheck.ps1'
if((Get-FileHash $shared).Hash -cne 'CF67E13573F2D6F8326593E128AA6C76FF93383281F701254783B24FEE7FD5A1'){throw 'Shared cleanup/model identity helpers changed.'}
$sharedAst=[Management.Automation.Language.Parser]::ParseFile($shared,[ref]$tokens,[ref]$errors)
foreach($name in @('Assert-SmallModelFile','Close-SmallModelResources')){
    $helper=@($sharedAst.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw 'Shared cleanup helper missing.'};Invoke-Expression $helper[0].Extent.Text
}
$basePath=Join-Path $WorkRoot 'prepared.json'
$base=Get-Content -LiteralPath $basePath -Raw|ConvertFrom-Json -AsHashtable
$server=@($base.runtimeFiles|Where-Object name -ceq 'llama-server.exe')
if($base.sourceCommit -cne '519f0c594a8e31467d2e2f2cf17054c9e7e11536' -or $server.Count -ne 1 -or
   $server[0].sha256 -cne 'D7629CEDF44EFA2F0ED0B7A5E700B4A05B890728F18C436979E0770D1CF09917'){throw 'Prepared runtime is not the pinned packaged CPU engine.'}
foreach($file in $base.runtimeFiles){if((Get-FileHash -LiteralPath $file.staged).Hash -cne $file.sha256){throw 'Staged runtime closure changed.'}}
$capturePath=Join-Path $WorkRoot 'captured-settings/Q3-4096.json'
$capture=Get-Content -LiteralPath $capturePath -Raw|ConvertFrom-Json -AsHashtable
Assert-CpuOptions $capture.options
if($Action -eq 'Validate'){
    $memory=Read-Memory
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    try{$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus()}finally{$guard.Dispose()}
    [pscustomobject]@{status='validated-without-inference';availableMiB=$memory.availableBytes/1MB;acLineStatus=$ac;
        runtime='pinned closure verified';models='Not required by Validate; each needs Prepare before Run';profiles=@('Q3-4096')}
    return
}
$candidate=@{sha256='BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29';bytes=1555472032}
$prediction=@{kv_mib=32;base_recurrent_mib=73.79;repack_bytes=369229824;repack_mib=352.125}
$preparedFolder=Join-Path $WorkRoot 'repack-study/prepared'
$sourceHash=(Get-FileHash $PSCommandPath).Hash
$preparedPath=Join-Path $preparedFolder "Q3-4096.$($sourceHash.Substring(0,12)).json"
if($Action -eq 'Prepare'){
    if(-not $ModelPath){$ModelPath=$base.models.Q3.path}
    $ModelPath=[IO.Path]::GetFullPath($ModelPath)
    if($ModelPath.StartsWith($repository+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Keep model weights outside the repository.'}
    if(Test-Path -LiteralPath $preparedPath){throw 'Model preparation exists; nothing overwritten.'}
    Assert-SmallModelFile $candidate $ModelPath -Hash
    [IO.Directory]::CreateDirectory($preparedFolder)|Out-Null
    $item=Get-Item -LiteralPath $ModelPath
    Write-NewJson @{profile=$Profile;requestFormat=$RequestFormat;preparedUtc=[DateTimeOffset]::UtcNow.ToString('o');modelPath=$ModelPath;modelSha256=$candidate.sha256;
        modelBytes=$item.Length;modelLastWriteUtc=$item.LastWriteTimeUtc.ToString('o');captureSha256=(Get-FileHash $capturePath).Hash;
        scriptSha256=(Get-FileHash $PSCommandPath).Hash;prediction=$prediction} $preparedPath
    "Model verified and prepared without execution: $preparedPath. Use Windows Restart before Run."
    return
}
if(-not $RequireFreshRestart -or -not $RunManifestPath -or $SessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$'){throw 'Run needs a new SessionId, RunManifestPath and -RequireFreshRestart.'}
$manifest=Get-Content -LiteralPath $RunManifestPath -Raw|ConvertFrom-Json -AsHashtable
if(-not $RepackMode){throw 'Select REPACK on or off.'}
Assert-RepackManifest $manifest $SessionId $RepackMode $sourceHash
$prepared=Get-Content -LiteralPath $preparedPath -Raw|ConvertFrom-Json -AsHashtable
if($prepared.requestFormat -cne $RequestFormat -or $prepared.modelSha256 -cne $candidate.sha256 -or $prepared.captureSha256 -cne (Get-FileHash $capturePath).Hash -or $manifest.capture_sha256 -cne (Get-FileHash $capturePath).Hash -or
   $prepared.scriptSha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Small-model preparation changed; review and prepare a new condition.'}
Assert-SmallModelFile $candidate $prepared.modelPath
if((Get-Item $prepared.modelPath).LastWriteTimeUtc -ne ([DateTimeOffset]$prepared.modelLastWriteUtc).UtcDateTime){throw 'Model metadata changed; reverify before a new run.'}
$os=Get-CimInstance Win32_OperatingSystem;$boot=([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime()
$latest=[DateTimeOffset]$prepared.preparedUtc
foreach($path in @($PSCommandPath,$RunManifestPath,$capturePath,$preparedPath)){$modified=[DateTimeOffset](Get-Item $path).LastWriteTimeUtc;if($modified -gt $latest){$latest=$modified}}
if($boot -le $latest -or ([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180){throw 'Restart after final preparation and wait at least three minutes.'}
if(@([Diagnostics.Process]::GetProcessesByName('llama-server')).Count -or @([Diagnostics.Process]::GetProcessesByName('IBM Granite with TurboQuant (Intel)')).Count){throw 'Close Granite and existing model servers first.'}
foreach($record in Get-ChildItem (Join-Path $WorkRoot 'results') -Filter environment.json -Recurse -File){$old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable;if(([DateTimeOffset]$old.os.LastBootUpTime).UtcTicks -eq $boot.UtcTicks){throw 'This boot already has a native attempt; Restart for a separate small-model check.'}}
if(Test-Path (Join-Path $WorkRoot 'power-guards')){
    foreach($record in Get-ChildItem (Join-Path $WorkRoot 'power-guards') -Filter '*.json' -File){
        $old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable
        if($old.ContainsKey('lastBootUtc') -and ([DateTimeOffset]$old.lastBootUtc).UtcTicks -eq $boot.UtcTicks){throw 'This boot already has a study attempt; Restart before another condition.'}
    }
}
$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus();if($ac -ne 1){throw 'Connect the charger; confirmed AC power is required.'}
$sessionRoot=Join-Path $WorkRoot "results/$SessionId";$guardPath=Join-Path $WorkRoot "power-guards/$SessionId.json"
if((Test-Path $sessionRoot) -or (Test-Path $guardPath)){throw 'Run ID exists; nothing overwritten.'}
$lock=[IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
$guard=$null;$script:server=$null;$script:samples=$null;$client=$null;$script:minimumAvailable=[double]::PositiveInfinity
$row=[ordered]@{profile=$Profile;repackMode=$RepackMode;requestFormat=$RequestFormat;outcome='incomplete';reason=$null;context=4096;prediction=$prediction;healthReadySeconds=$null;
    inputTokens=$null;predictedTokens=$null;responseNonempty=$null;requestWallSeconds=$null;minimumSampledAvailableBytes=$null}
$power=[ordered]@{sessionId=$SessionId;repackMode=$RepackMode;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');lastBootUtc=$boot.ToString('o');acLineStatus=$ac;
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
        startupDeadlineSeconds=30;shortDeadlineSeconds=120;longDeadlineSeconds=600;repackMode=$RepackMode;requestFormat=$RequestFormat;cacheCondition='Restart-first-use; file cache not verified cold; normal engine warmup enabled'} (Join-Path $sessionRoot 'environment.json')
    $self=[Diagnostics.Process]::GetCurrentProcess();$script:clock=[Diagnostics.Stopwatch]::StartNew();$script:nextSample=0.0;$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='before_start'
    $script:samples=[IO.StreamWriter]::new([IO.File]::Open((Join-Path $runRoot 'samples.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read),[Text.UTF8Encoding]::new($false));$script:samples.AutoFlush=$true
    $before=Sample-Now -Force;$row.availableBeforeBytes=$before.availableBytes
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$port=$listener.LocalEndpoint.Port;$listener.Stop()
    $arguments=Get-RepackArguments $capture.arguments $RepackMode $prepared.modelPath $port
    $executable=Join-Path $WorkRoot 'runtime-cpu/llama-server.exe'
    Write-NewJson @{executable=$executable;arguments=$arguments;sourceCaptureSha256=(Get-FileHash $capturePath).Hash} (Join-Path $runRoot 'command.json')
    $handler=[Net.Http.SocketsHttpHandler]::new();$handler.UseProxy=$false;$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.BaseAddress=[Uri]"http://127.0.0.1:$port/";$client.Timeout=[Threading.Timeout]::InfiniteTimeSpan
    $script:phase='load';$start=$script:clock.Elapsed.TotalSeconds;$script:server=[NativeStudyServer]::new($executable,$arguments,$runRoot);$healthy=$false
    while($script:clock.Elapsed.TotalSeconds-$start -lt 30){try{$health=Request-Json '/health' $null 1;if($health.status -eq 'ok'){$healthy=$true;break}}catch{if($_.Exception.Message -match 'memory_floor|server_exited'){throw}};Sample-Now|Out-Null;[Threading.Thread]::Sleep(100)}
    if(-not $healthy){throw 'deadline:startup_30_seconds'}
    $row.healthReadySeconds=$script:clock.Elapsed.TotalSeconds-$start;$afterLoad=Sample-Now -Force;$row.afterLoadWorkingSetBytes=$afterLoad.workingSetBytes;$row.afterLoadPrivateBytes=$afterLoad.privateBytes
    $prompt='Explain what a computer network is in three sentences.';$script:phase='count_short_prompt'
    $count=Token-Count $prompt
    $body=@{prompt=$prompt;n_predict=128;temperature=0;seed=42;cache_prompt=$false;stream=$false}
    $endpoint='/completion'
    if($count -le 0 -or $count+128 -ge 4096){throw 'short_prompt_token_budget_invalid'}
    Write-NewJson @{prompt=$prompt;requestFormat=$RequestFormat;endpoint=$endpoint;request=$body;countedTokens=$count;
        countMethod='tokenize with add_special=true';
        nPredict=128;deadlineSeconds=120;temperature=0;seed=42;cachePrompt=$false} (Join-Path $runRoot 'short-prompt-definition.json')
    $script:phase='short_prompt';Sample-Now -Force|Out-Null;$start=$script:clock.Elapsed.TotalSeconds
    $answer=Request-Json $endpoint $body 120
    $row.requestWallSeconds=$script:clock.Elapsed.TotalSeconds-$start
    if($answer.tokens_evaluated -ne $count){throw 'Tokenizer and evaluated input counts differ.'}
    $requestEvidence=@{timings=$answer.timings;countedInputTokens=$count;tokensEvaluated=$answer.tokens_evaluated;tokensPredicted=$answer.tokens_predicted;
        stopType=$answer.stop_type;truncated=$answer.truncated;responseNonempty=(-not [string]::IsNullOrWhiteSpace([string]$answer.content))}
    $requestEvidence.requestWallSeconds=$row.requestWallSeconds
    Write-NewJson $requestEvidence (Join-Path $runRoot 'short-timings.json')
    $row.inputTokens=$count;$row.predictedTokens=$requestEvidence.tokensPredicted;$row.responseNonempty=$requestEvidence.responseNonempty
    $script:phase='after_short';$afterShort=Sample-Now -Force;$row.afterShortWorkingSetBytes=$afterShort.workingSetBytes;$row.afterShortPrivateBytes=$afterShort.privateBytes
    $longSpec=Get-LongPromptSpec 'notes-explanation'
    $script:phase='count_long_prompt';$low=0;$high=3276;$bestText='';$bestCount=0
    while($low -le $high){
        $middle=[int][math]::Floor(($low+$high)/2)
        $text=$longSpec.prefix+($longSpec.repeatedUnit*$middle)+$longSpec.suffix;$count=Token-Count $text
        if($count -le 3276){$bestText=$text;$bestCount=$count;$low=$middle+1}else{$high=$middle-1}
    }
    if($bestCount -lt 3072 -or $bestCount+128 -ge 4096){throw 'long_prompt_token_budget_invalid'}
    Write-NewJson @{prompt=$bestText;countedTokens=$bestCount;nPredict=128;deadlineSeconds=600;temperature=0;seed=42;cachePrompt=$false;workload='notes-explanation'} (Join-Path $runRoot 'long-prompt-definition.json')
    $script:phase='long_prompt';Sample-Now -Force|Out-Null;$longStart=$script:clock.Elapsed.TotalSeconds
    $long=Request-Json '/completion' @{prompt=$bestText;n_predict=128;temperature=0;seed=42;stream=$false;cache_prompt=$false} 600
    $longEvidence=@{timings=$long.timings;countedInputTokens=$bestCount;tokensEvaluated=$long.tokens_evaluated;tokensPredicted=$long.tokens_predicted;stopType=$long.stop_type;truncated=$long.truncated;requestWallSeconds=($script:clock.Elapsed.TotalSeconds-$longStart);responseNonempty=(-not [string]::IsNullOrWhiteSpace([string]$long.content))}
    Write-NewJson $longEvidence (Join-Path $runRoot 'long-timings.json')
    if($long.tokens_evaluated -ne $bestCount){throw 'Long tokenizer/evaluated count differs.'}
    $row.longRequest=$longEvidence
    $script:phase='after_long';$afterLong=Sample-Now -Force
    $row.afterLongWorkingSetBytes=$afterLong.workingSetBytes;$row.afterLongPrivateBytes=$afterLong.privateBytes
    $row.outcome=if($row.responseNonempty -and $row.predictedTokens -gt 0){'completed'}else{'completed-empty-answer-needs-review'}
    if(-not $longEvidence.responseNonempty -or $long.tokens_predicted -lt 32 -or $long.timings.predicted_ms -le 0.1){$row.outcome='completed-decode-coverage-insufficient'}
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
        $row.predictionMatches=@{kv=($null -ne $row.allocations.values.kvMiB -and [math]::Abs($row.allocations.values.kvMiB-$prediction.kv_mib) -le 0.0051);
            baseRecurrent=($null -ne $row.allocations.values.recurrentMiB -and [math]::Abs($row.allocations.values.recurrentMiB-$prediction.base_recurrent_mib) -le 0.0051)}
        $row.repackCheck=Get-RepackReportStatus $RepackMode $row.allocations.values.repackMiB
        if($row.outcome -ceq 'completed' -and ($row.repackCheck -ceq 'unexpected-repack-report' -or -not $row.predictionMatches.kv -or -not $row.predictionMatches.baseRecurrent)){$row.outcome='completed-allocation-mismatch-needs-review'}
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        Write-NewJson @{sessionId=$SessionId;endedUtc=[DateTimeOffset]::UtcNow.ToString('o');outcome=$row.outcome;powerGuardReleased=$power.released;scope='Native REPACK pilot: short and long independent completion requests; no app, quality or reliability conclusion'} (Join-Path $sessionRoot 'session-end.json')
        $power.endedUtc=[DateTimeOffset]::UtcNow.ToString('o');[IO.File]::WriteAllText($guardPath,($power|ConvertTo-Json -Depth 8)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    }
    }finally{$lock.Dispose()}
}
Write-Output "Finished $Profile REPACK ${RepackMode}: $($row.outcome). Reason: $($row.reason). Review $sessionRoot before another run."
if($row.outcome -ne 'completed'){throw 'REPACK study needs review; do not retry the same ID.'}
