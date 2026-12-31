#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$tool=Join-Path $repository 'experiments/scripts/8gb-windows-laptop/Invoke-NativeSmallModelCheck.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
foreach($name in @('Get-SmallModelPrediction','Assert-SmallModelFile','Close-SmallModelResources','New-SmallModelChatRequest','Get-SmallModelChatCount','Get-SmallModelChatResult')){
    $helper=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw 'Prediction/identity helper missing.'}
    Invoke-Expression $helper[0].Extent.Text
}
function Assert-Rejected([scriptblock]$Action,[string]$Pattern){try{& $Action|Out-Null}catch{if($_.Exception.Message -notmatch $Pattern){throw};return};throw "Expected rejection: $Pattern"}
$catalog=Get-Content (Join-Path $repository 'experiments/protocols/8gb-windows-laptop/small-model-candidates.json') -Raw|ConvertFrom-Json -AsHashtable
if($catalog.models.Count -ne 2){throw 'Expected exactly two bounded candidates.'}
foreach($candidate in $catalog.models){
    if($candidate.gguf_repository -notmatch '^ibm-granite/granite-4\.0-h-(1b|350m)-GGUF$' -or $candidate.gguf_revision -notmatch '^[a-f0-9]{40}$' -or $candidate.config_revision -notmatch '^[a-f0-9]{40}$' -or $candidate.license -cne 'apache-2.0'){throw 'Official source/version/licence identity missing.'}
    if($candidate.download_url -cne "https://huggingface.co/$($candidate.gguf_repository)/resolve/$($candidate.gguf_revision)/$($candidate.filename)"){throw 'Candidate URL is not pinned to the declared revision.'}
    $path=Join-Path $repository $candidate.config_path
    if((Get-FileHash $path).Hash -cne $candidate.config_sha256){throw 'Config input changed.'}
    $config=Get-Content $path -Raw|ConvertFrom-Json -AsHashtable
    $prediction=Get-SmallModelPrediction $config
    $runId=if($candidate.profile -ceq 'H1B-4096'){'NATIVE-8GB-H1B-Q4-4K-COMPAT-018'}else{'NATIVE-8GB-H350M-Q4-4K-COMPAT-019'}
    $manifest=Get-Content (Join-Path $repository "experiments/manifests/8gb-windows-laptop/runs/$runId.run-manifest.json") -Raw|ConvertFrom-Json -AsHashtable
    if($manifest.status -cnotin @('planned-not-run','completed-needs-review','completed') -or $manifest.run_id -cne $runId -or $manifest.profile -cne $candidate.profile -or
       $manifest.model_sha256 -cne $candidate.sha256 -or
       $manifest.prediction.kv_bytes -ne $prediction.kv_bytes -or $manifest.prediction.base_recurrent_bytes -ne $prediction.base_recurrent_bytes){throw 'Manifest identity or pre-run predictions changed.'}
    if($manifest.status -ceq 'planned-not-run' -and ($manifest.ContainsKey('outcome') -or $manifest.ContainsKey('observations'))){throw 'A planned manifest contains observations.'}
    if($manifest.status -ceq 'planned-not-run' -and ($manifest.tool_sha256 -cne (Get-FileHash $tool).Hash -or $manifest.request_format -cne 'chat')){throw 'Planned check does not freeze the current chat checker.'}
    if($manifest.status -cne 'planned-not-run' -and (-not $manifest.ContainsKey('observations') -or -not $manifest.ContainsKey('evidence'))){throw 'A completed manifest lacks its observed result/evidence index.'}
    # Independent dimensional expectations: H1B R=1,437,696 B and S=56,623,104 B;
    # H350M R=602,112 B and S=22,020,096 B. One cell, F32 state, F16 K and V.
    $expected=if($candidate.profile -ceq 'H1B-4096'){@(33554432L,1437696L,56623104L,36)}else{@(16777216L,602112L,22020096L,28)}
    if($prediction.kv_bytes -ne $expected[0] -or $prediction.recurrent_r_bytes -ne $expected[1] -or $prediction.recurrent_s_bytes -ne $expected[2] -or $prediction.recurrent_layers -ne $expected[3] -or $prediction.attention_layers -ne 4){throw 'Independent KV/recurrent arithmetic mismatch.'}
    if($null -ne $prediction.repack_prediction -or $null -ne $prediction.total_memory_prediction){throw 'Unmeasured REPACK/total was invented.'}
    $changed=$config.Clone();$changed.num_hidden_layers++
    Assert-Rejected {Get-SmallModelPrediction $changed} 'layer layout'
    $changed=$config.Clone();$changed.mamba_expand++
    Assert-Rejected {Get-SmallModelPrediction $changed} 'inner dimension'
}
$temporary=Join-Path ([IO.Path]::GetTempPath()) ('small-model-identity-'+[guid]::NewGuid().ToString('N')+'.bin')
try{
    [IO.File]::WriteAllBytes($temporary,[byte[]]@(1,2,3,4))
    $candidate=@{bytes=4;sha256=(Get-FileHash $temporary).Hash}
    Assert-SmallModelFile $candidate $temporary -Hash
    $candidate.sha256='0'*64
    Assert-Rejected {Assert-SmallModelFile $candidate $temporary -Hash} 'SHA-256'
    $candidate.bytes=5
    Assert-Rejected {Assert-SmallModelFile $candidate $temporary} 'size'
}finally{if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary}}
$resources=@{}
foreach($name in @('server','samples','client','guard')){
    $resource=[pscustomobject]@{name=$name;attempted=$false}
    $resource|Add-Member ScriptMethod Dispose {$this.attempted=$true;if($this.name -ne 'guard'){throw 'Injected cleanup failure'}}
    $resources[$name]=$resource
}
$closed=Close-SmallModelResources $resources
if($closed.failures.Count -ne 3 -or -not $closed.powerGuardReleased -or @($resources.Values|Where-Object {-not $_.attempted}).Count){throw 'A disposal failure prevented remaining cleanup or power release.'}
$request=New-SmallModelChatRequest 'Explain what a computer network is in three sentences.'
if($request.messages.Count -ne 1 -or $request.messages[0].role -cne 'user' -or $request.stream -ne $false -or $request.temperature -ne 0 -or $request.max_tokens -ne 128 -or $request.ContainsKey('prompt')){throw 'Chat request does not isolate structured user input.'}
Assert-Rejected {New-SmallModelChatRequest ' '} 'nonempty'
$count=Get-SmallModelChatCount ('{"object":"response.input_tokens","input_tokens":24}'|ConvertFrom-Json -AsHashtable)
if($count -ne 24){throw 'Real JSON integer token count was rejected.'}
Assert-Rejected {Get-SmallModelChatCount @{object='response.input_tokens';input_tokens='24'}} 'token-count'
Assert-Rejected {Get-SmallModelChatCount @{object='wrong';input_tokens=24}} 'token-count'
$response='{"choices":[{"message":{"role":"assistant","content":"A network connects computers."},"finish_reason":"stop"}],"usage":{"prompt_tokens":24,"completion_tokens":7}}'|ConvertFrom-Json -AsHashtable
$evidence=Get-SmallModelChatResult $response 24
if(-not $evidence.responseNonempty -or $evidence.tokensPredicted -ne 7 -or $evidence.ContainsKey('content') -or $null -ne $evidence.timings){throw 'Chat response was misread or answer text leaked into timing evidence.'}
$response.choices[0].message.content=''
if((Get-SmallModelChatResult $response 24).responseNonempty){throw 'Empty chat answer was marked nonempty.'}
Assert-Rejected {Get-SmallModelChatResult $response 25} 'mismatch'
$response.choices[0].finish_reason='tool_calls'
Assert-Rejected {Get-SmallModelChatResult $response 24} 'finish reason'
$followUp=Get-Content (Join-Path $repository 'experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-COMPAT-018.run-manifest.json') -Raw|ConvertFrom-Json -AsHashtable
$followUpTool = if ($followUp.status -ceq 'completed') {
    Join-Path $repository "$($followUp.evidence.raw_path)/provenance/checker.ps1"
} else { $tool }
if($followUp.status -cnotin @('planned-not-run','completed') -or $followUp.request_format -cne 'chat' -or $followUp.tool_sha256 -cne (Get-FileHash $followUpTool).Hash -or -not $followUp.ContainsKey('review_gate')){throw '018 request/source identity changed.'}
'PASS: source/config/manifest identities, independent predictions, size/hash rejection, cleanup failures and chat request/count/response contracts. No model weights downloaded or executed.'
