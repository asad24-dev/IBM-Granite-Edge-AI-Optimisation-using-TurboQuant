#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Join-Path $PSScriptRoot '../../..'
$tool=Join-Path $root 'experiments/scripts/8gb-windows-laptop/Invoke-NativeThreadStudy.ps1'
$errors=$null
$tree=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$null,[ref]$errors)
if($errors){throw ($errors -join [Environment]::NewLine)}
foreach($name in 'Get-RepackArguments','Get-ThreadArguments','Assert-ThreadManifest','Test-ThreadLog','Get-DecodePlan','New-DecodeRequest','Get-SettingsPlan','Assert-E6Manifest','Get-E6Attempt','Get-E6Result'){
    $fn=$tree.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
    . ([scriptblock]::Create($fn.Extent.Text))
}
$id='NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036'
$m=Get-Content (Join-Path $root "experiments/manifests/8gb-windows-laptop/runs/$id.run-manifest.json") -Raw | ConvertFrom-Json -AsHashtable
$hash=(Get-FileHash $tool).Hash
if($m.status -eq 'planned-not-run'){Assert-ThreadManifest $m $id $hash}
$m.status='planned-not-run'
$m.tool_sha256=$hash
$args0='--port','1','--model','old','--ctx-size','4096','--threads','8'
foreach($p in 2,4,6,8){
    foreach($d in 2,4,6,8){
        $m.prompt_threads=$p
        $m.answer_threads=$d
        $m.run_id="NATIVE-8GB-Q3-4K-THREADS-P$p-D$d-R1-999"
        Assert-ThreadManifest $m $m.run_id $hash
        $a=Get-ThreadArguments $args0 'file with spaces.gguf' 5555 $m
        if($a[[array]::IndexOf($a,'--threads')+1] -ne "$d" -or $a[-2] -ne '--threads-batch' -or $a[-1] -ne "$p"){throw 'Wrong thread arguments'}
        $log=@("n_threads = $d (n_threads_batch = $p)",'n_batch = 128','n_ubatch = 128')
        if(!(Test-ThreadLog $log $m) -or (Test-ThreadLog $log[0..1] $m)){throw 'Batch verification failed'}
    }
}
$m.prompt_threads=3
$rejected=$false
try{Assert-ThreadManifest $m $m.run_id $hash}catch{$rejected=$true}
if(!$rejected -or (Test-ThreadLog $log $m)){throw 'Thread mismatch accepted'}
'PASS: thread combinations, log verification and manifest mismatch. No inference.'

$lesson=New-DecodeRequest
if($lesson.cache_prompt -or $lesson.max_tokens -ne 384 -or $lesson.messages.Count -ne 2){throw 'Unexpected workload'}
$seen=@{}
foreach($block in 'Pilot','R1','R2','R3'){
    $ids=@(Get-DecodePlan $block)
    $expected=if($block -eq 'Pilot'){2}else{4}
    if($ids.Count -ne $expected){throw 'Invalid count'}
    $threads=@()
    foreach($id in $ids){
        if($seen.ContainsKey($id) -or $id -notmatch 'P8-D([2468])-'){throw 'Unexpected or duplicate ID'}
        $seen[$id]=1
        $threads+=$Matches[1]
        if($block -eq 'Pilot'){
            $pilot=Get-Content (Join-Path $root "experiments/manifests/8gb-windows-laptop/runs/$id.run-manifest.json") -Raw|ConvertFrom-Json -AsHashtable
            if($pilot.status -eq 'planned-not-run'){Assert-ThreadManifest $pilot $id $hash}
            if($pilot.position -ne $threads.Count -or $pilot.decode_block -ne $block){throw 'Pilot order'}
        }
    }
    if($block -ne 'Pilot' -and ($threads|Sort-Object -Unique) -join '' -ne '2468'){throw 'Unbalanced block'}
}
'PASS: generation schedule, pilot manifests and chat settings'

foreach($block in 'FlashPilot','Micro64Pilot','SettingsR1','SettingsR2','SettingsR3'){
    $position=0
    foreach($id in Get-SettingsPlan $block){
        $position++
        $dir=Join-Path $root "experiments/raw-results/8gb-windows-laptop/$id"
        $plan=Get-Content "$dir/provenance/planned-run-manifest.json" -Raw | ConvertFrom-Json -AsHashtable
        $runnerHash=(Get-FileHash "$dir/provenance/runner.ps1").Hash
        Assert-ThreadManifest $plan $id $runnerHash
        if($plan.position -ne $position -or $plan.settings_block -cne $block){throw "Wrong settings order for $id"}
        $log=Get-Content "$dir/Q3-4096/stderr.log"
        if(!(Test-ThreadLog $log $plan)){throw "Unexpected engine settings for $id"}
        $plan.ubatch_size=256
        if(Test-ThreadLog $log $plan){throw "Accepted wrong microbatch for $id"}
    }
}
'PASS: five settings blocks, archived runners and effective settings'

# Exercise E6 setup and follow-up decisions with temporary records only.
$repository = $root
$protocolDir = Join-Path $root 'experiments/protocols/8gb-windows-laptop'
$catalogPath = Join-Path $protocolDir 'memory-tool-files.json'
$protocolPath = Join-Path $protocolDir 'native-e6-forecast.md'
$predictionPath = Join-Path $protocolDir 'memory-predictions.md'
$referenceRequest = (Get-Item (Join-Path $root 'experiments/raw-results/8gb-windows-laptop/*-037/Q3-4096/request.json')).FullName
$catalog = Get-Content $catalogPath -Raw | ConvertFrom-Json -AsHashtable
$plans = @{}
foreach ($E6 in 123..129) {
    $path = Get-Item (Join-Path $root "experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-E6-*-$E6.run-manifest.json")
    $plan = Get-Content $path.FullName -Raw | ConvertFrom-Json -AsHashtable
    $plans[$E6] = $plan
    $candidate = $catalog.models | Where-Object filename -CEQ $plan.model_file
    $Profile = $plan.profile
    $RepackMode = $plan.repack_mode
    if ($plan.status -eq 'planned-not-run') {
        Assert-E6Manifest $plan $plan.run_id $hash
    } else {
        $evidence = Join-Path $root $plan.evidence.raw_path
        $snapshot = Join-Path $evidence 'provenance/planned-run-manifest.json'
        $plan = Get-Content $snapshot -Raw | ConvertFrom-Json -AsHashtable
        Assert-E6Manifest $plan $plan.run_id (Get-FileHash (Join-Path $evidence 'provenance/runner.ps1')).Hash
    }
    $argsE6 = Get-ThreadArguments ($args0 + @('--batch-size','128','--flash-attn','off')) 'model.gguf' 5555 $plan
    if (($argsE6 -contains '--no-repack') -ne ($E6 -eq 126) -or
        ($argsE6 -contains '--repack') -ne ($E6 -ne 126) -or
        $argsE6[$argsE6.IndexOf('--ctx-checkpoints')+1] -ne '1') {
        throw "Incorrect E6 settings for $E6"
    }
}
function Assert-E6Blocked([scriptblock]$Action,[string]$Message) {
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -notlike "*$Message*") { throw }
        return
    }
    throw "Expected E6 rejection: $Message"
}
function Save-E6Fixture($Attempt,$Outcome,$Reason) {
    $folder = Join-Path $fixture "results/$($Attempt.sessionId)"
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    $record = @{sessionId=$Attempt.sessionId;outcome=$Outcome;reason=$Reason;powerGuardReleased=$true;
        e6Result=Get-E6Result $Outcome $Attempt;e6Attempt=$Attempt}
    $record | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $folder 'session-end.json')
}
$fixture = Join-Path ([IO.Path]::GetTempPath()) ("e6-" + [guid]::NewGuid())
try {
    $first = Get-E6Attempt $plans[123] $fixture
    Save-E6Fixture $first 'stopped-low-memory' 'memory_floor_below_512_MiB'
    Assert-E6Blocked { Get-E6Attempt $plans[124] $fixture } 'Review the previous'
    Assert-E6Blocked { Get-E6Attempt $plans[123] $fixture -Repeat } 'no-result'
    $next = Get-E6Attempt $plans[124] $fixture -ContinueAfterReview
    if (!$next.continueAfterReview -or $next.previousSessionId -cne $first.sessionId -or
        $next.previousOutcome -cne 'stopped-low-memory') { throw 'Missing review record' }
    Save-E6Fixture $next 'failed' 'server_exited'
    $afterFailure = Get-E6Attempt $plans[125] $fixture -ContinueAfterReview
    if ($afterFailure.previousOutcome -ne 'failed') { throw 'Missing failure record' }
    $original = Join-Path $fixture "results/$($next.sessionId)/session-end.json"
    $originalHash = (Get-FileHash $original).Hash
    $retry = Get-E6Attempt $plans[124] $fixture -Repeat
    if ($retry.sessionId -cne "$($next.sessionId)-REPEAT-2" -or $retry.previousSessionId -cne $next.sessionId) {
        throw 'Incorrect retry identity'
    }
    Save-E6Fixture $retry 'stopped-deadline' 'deadline:startup_30_seconds'
    $again = Get-E6Attempt $plans[124] $fixture -Repeat
    if ($again.sessionId -cne "$($next.sessionId)-REPEAT-3") { throw 'Retry overwrites an earlier attempt' }
    Save-E6Fixture $again 'stopped-deadline' 'deadline:count_long_prompt'
    Assert-E6Blocked { Get-E6Attempt $plans[124] $fixture -Repeat } 'no-result'
    if ((Get-FileHash $original).Hash -cne $originalHash) { throw 'Original attempt changed' }
    if ((Get-E6Result 'stopped-deadline' $again) -cne 'not-finished') { throw 'Two-timeout rule failed' }
} finally {
    if (Test-Path -LiteralPath $fixture) {
        $resolved = (Resolve-Path -LiteralPath $fixture).Path
        if ($resolved -cne [IO.Path]::GetFullPath($fixture) -or
            [IO.Path]::GetDirectoryName($resolved) -ne [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')) {
            throw 'Unexpected fixture location.'
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
'PASS: seven E6 setups, review, repeat identity, preserved records and consecutive timeouts'

# Exercise the dispatch loop with no server, sleep or file writes.
$source=Get-Content $tool -Raw
$begin=$source.IndexOf('for($i=0;$i -lt $ids.Count;$i++){', $source.IndexOf('Block summary already exists'))
$end=$source.IndexOf('}finally{$lock.Dispose()}', $begin)
$dispatch=[scriptblock]::Create($source.Substring($begin,$end-$begin))
function Test-Dispatch([bool]$fail){
    $ids=@(Get-DecodePlan Pilot)
    $paths=@('one','two')
    $DecodeBlock='Pilot'
    $blockName='Pilot'
    $WorkRoot='mock'
    $summaryPath='mock'
    $records=@()
    $state=@{seconds=0;calls=0;written=0}
    function Invoke-ThreadSession($id,$path,$position){
        $state.calls++
        if($fail){throw 'mock failure'}
    }
    function Assert-DecodeReady {}
    function Start-Sleep($Seconds){$state.seconds+=$Seconds}
    function Get-Content($Path,[switch]$Raw){'{"inputTokens":170,"predictedTokens":384,"finish":"length","timings":{"predicted_per_second":7},"minimumSampledAvailableBytes":1000000000}'}
    function Write-NewJson($data,$path){$state.written=$data.runs.Count}
    $boot=[DateTimeOffset]::UtcNow
    try{. $dispatch}catch{if(!$fail -or $_.Exception.Message -ne 'mock failure'){throw}}
    if($fail){
        if($state.calls -ne 1 -or $state.written){throw 'Failure did not halt block'}
    }elseif($state.calls -ne 2 -or $state.seconds -ne 60 -or $state.written -ne 2){throw 'Pilot dispatch failed'}
}
Test-Dispatch $false
Test-Dispatch $true
'PASS: simulated cooldown, summary and stop on first failure'
