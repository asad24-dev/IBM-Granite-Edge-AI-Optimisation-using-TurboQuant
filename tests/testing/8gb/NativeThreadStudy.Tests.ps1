#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Join-Path $PSScriptRoot '../../..'
$tool=Join-Path $root 'experiments/scripts/8gb-windows-laptop/Invoke-NativeThreadStudy.ps1'
$errors=$null
$tree=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$null,[ref]$errors)
if($errors){throw ($errors -join [Environment]::NewLine)}
foreach($name in 'Get-RepackArguments','Get-ThreadArguments','Assert-ThreadManifest','Test-ThreadLog','Get-DecodePlan','New-DecodeRequest','Get-SettingsPlan'){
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
