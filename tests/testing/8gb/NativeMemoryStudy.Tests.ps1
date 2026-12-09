#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $IsWindows){throw 'These native diagnostic tests require Windows.'}
$tool=Join-Path $PSScriptRoot '../../../experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
# Load only the helpers under test; never invoke the experiment entry point.
foreach($name in @('Read-Options','Assert-CpuOptions','Read-NativeAllocations','Get-LongPromptSpec','Token-Count','Sample-Now','Wait-Observed')){
    $function=@($ast.FindAll({param($node)$node -is [Management.Automation.Language.FunctionDefinitionAst]},$true) | Where-Object Name -eq $name)
    if($function.Count -ne 1){throw "Missing helper: $name"}
    Invoke-Expression $function[0].Extent.Text
}
$nativeSource=@($ast.FindAll({param($node)$node -is [Management.Automation.Language.StringConstantExpressionAst] -and $node.Value.Contains('public static class NativeStudy')},$true))
if($nativeSource.Count -ne 1){throw 'Native helper source not found.'}
Add-Type -TypeDefinition $nativeSource[0].Value
function Assert-Throws([scriptblock]$Action,[string]$Pattern){
    $rejected=$false
    try{& $Action | Out-Null}catch{if($_.Exception.Message -notmatch $Pattern){throw};$rejected=$true}
    if(-not $rejected){throw "Expected rejection matching: $Pattern"}
}
$parsed=[NativeStudy]::SplitCommand('"C:\runtime with spaces\llama-server.exe" --model "C:\model folder\file.gguf" --ctx-size 2048')
if($parsed.Count -ne 5 -or $parsed[2] -cne 'C:\model folder\file.gguf'){throw 'Quoted Windows paths were not preserved.'}
Assert-Throws {Read-Options @('--threads','8','--threads','4')} 'duplicate'
Assert-Throws {Read-Options @('--threads')} 'Missing argument'
$baseline=Read-Options @('--host','127.0.0.1','--n-gpu-layers','0','--cache-type-k','f16','--cache-type-v','f16','--parallel','1',
    '--cache-ram','0','--fit','off','--threads','8','--batch-size','128','--flash-attn','off','--no-ui','--no-context-shift','--offline')
Assert-CpuOptions $baseline
$baseline['--n-gpu-layers']='1'
Assert-Throws {Assert-CpuOptions $baseline} 'Expected baseline'
$summarySpec=Get-LongPromptSpec 'notes-summary'
if($summarySpec.outputTokenLimit -ne 32 -or $summarySpec.minimumDecodeTokens -ne 0 -or $summarySpec.suffix -ne '' -or
   $summarySpec.prefix -cne 'Read the following practice notes, then write one short summary sentence. '){throw 'Original summary workload changed.'}
$decodeSpec=Get-LongPromptSpec 'notes-explanation'
if($decodeSpec.outputTokenLimit -ne 128 -or $decodeSpec.minimumDecodeTokens -ne 32 -or
   -not $decodeSpec.suffix.EndsWith('Explanation: A computer network') -or
   $decodeSpec.repeatedUnit -cne $summarySpec.repeatedUnit){throw 'Explanation workload differs from the planned continuation and token caps.'}
Assert-Throws {Get-LongPromptSpec 'unknown'} 'Unsupported'
# Compare named allocations against independent expectations from the four
# retained startup logs. Fixtures contain only their original buffer lines.
$fixtureRoot=Join-Path $PSScriptRoot 'fixtures/native-allocations'
foreach($case in @(
    @('Q2-2048',1166.03,16.0,37.5,$null),
    @('Q2-4096',1166.03,32.0,70.5,$null),
    @('Q3-2048',1480.0,16.0,37.5,352.12),
    @('Q3-4096',1480.0,32.0,70.5,352.12))){
    $lines=@(Get-Content -LiteralPath (Join-Path $fixtureRoot ($case[0]+'.txt')))
    $allocation=Read-NativeAllocations $lines
    if($allocation.allocationCaptureStatus -ne 'reported-components-extracted' -or $allocation.issues.Count){throw "Incomplete fixture: $($case[0])"}
    foreach($pair in @(@('weightsMiB',$case[1]),@('kvMiB',$case[2]),@('computeMiB',$case[3]),@('repackMiB',$case[4]),@('recurrentMiB',73.79),@('outputMiB',0.38))){
        if($allocation.values[$pair[0]] -ne $pair[1]){throw "Allocation mismatch: $($case[0]) / $($pair[0])"}
    }
    $expectedStatus=if($null -eq $case[4]){'not-reported'}else{'reported'}
    if($allocation.componentStatus.repackMiB -ne $expectedStatus){throw 'Missing REPACK was not distinguished from a measured zero.'}
}
$q3Lines=@(Get-Content -LiteralPath (Join-Path $fixtureRoot 'Q3-2048.txt'))
$noOutput=Read-NativeAllocations @($q3Lines | Where-Object {$_ -notmatch 'output buffer size'})
if($noOutput.allocationCaptureStatus -ne 'incomplete-needs-review' -or $null -ne $noOutput.values.outputMiB){throw 'Missing output was silently accepted.'}
$duplicate=Read-NativeAllocations ($q3Lines+@($q3Lines | Where-Object {$_ -match 'CPU_REPACK'}))
if($duplicate.componentStatus.repackMiB -ne 'ambiguous' -or $null -ne $duplicate.values.repackMiB){throw 'Duplicate REPACK was silently summed or selected.'}
$conflicting=Read-NativeAllocations ($q3Lines+@('CPU KV buffer size = 99.00 MiB'))
if($conflicting.allocationCaptureStatus -ne 'incomplete-needs-review' -or $null -ne $conflicting.values.kvMiB){throw 'Conflicting KV was silently selected.'}
$unknown=Read-NativeAllocations ($q3Lines+@('CPU_EXTRA buffer size = 42.00 MiB'))
if($unknown.allocationCaptureStatus -ne 'incomplete-needs-review' -or $unknown.issues.Count -ne 1){throw 'Unrecognised allocation was silently omitted.'}
$priorCulture=[Threading.Thread]::CurrentThread.CurrentCulture
try{
    [Threading.Thread]::CurrentThread.CurrentCulture=[Globalization.CultureInfo]::GetCultureInfo('fr-FR')
    $allocation=Read-NativeAllocations $q3Lines
    if($allocation.values.repackMiB -ne 352.12 -or $allocation.values.outputMiB -ne 0.38){throw 'Native decimal parsing depended on user locale.'}
}finally{[Threading.Thread]::CurrentThread.CurrentCulture=$priorCulture}
# A tokenizer response is accepted only as an actual token array. Verify the
# request asks for special tokens and uses the bounded tokenizer deadline.
$script:tokenizerReply=@{tokens=@(1,2,3)}
function Request-Json($Path,$Body,$Seconds){
    if($Path -ne '/tokenize' -or $Body.content -ne 'fixed input' -or $Body.add_special -ne $true -or $Seconds -ne 30){throw 'Incorrect tokenizer request contract.'}
    return $script:tokenizerReply
}
if((Token-Count 'fixed input') -ne 3){throw 'Wrong tokenizer count.'}
$script:tokenizerReply=@{tokens='not an array'}
Assert-Throws {Token-Count 'fixed input'} 'token_count_unavailable'
$script:tokenizerReply=@{}
Assert-Throws {Token-Count 'fixed input'} 'token_count_unavailable'
$self=[Diagnostics.Process]::GetCurrentProcess()
$script:testAvailable=512MB
function Read-Memory { @{availableBytes=$script:testAvailable;committedBytes=1GB;commitLimitBytes=8GB;systemCacheBytes=1GB} }
$script:samples=[IO.StreamWriter]::new([IO.MemoryStream]::new());$script:samples.AutoFlush=$true
$script:clock=[Diagnostics.Stopwatch]::StartNew();$script:server=$null;$script:nextSample=0.0
$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='test'
try{
    Sample-Now -Force | Out-Null
    $script:testAvailable=511MB
    Assert-Throws {Sample-Now -Force} 'memory_floor_below_512_MiB'
    $script:testAvailable=2GB
    $pending=[Threading.Tasks.TaskCompletionSource[object]]::new()
    Assert-Throws {Wait-Observed $pending.Task 0.01} 'deadline:test'
}finally{$script:samples.Dispose()}
# Exercise real owned-process termination without loading a model. The parent
# test process must remain alive; cleanup must target only the child we started.
$temporary=Join-Path ([IO.Path]::GetTempPath()) ('native-study-test-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($temporary) | Out-Null
$owned=$null
try{
    $owned=[NativeStudyServer]::new((Get-Command pwsh.exe).Source,[string[]]@('-NoProfile','-Command','Start-Sleep -Seconds 60'),$temporary)
    $childId=$owned.Process.Id;$owned.Dispose();$owned=$null
    if(Get-Process -Id $childId -ErrorAction SilentlyContinue){throw 'Owned child was left running.'}
    if(-not(Get-Process -Id $PID -ErrorAction SilentlyContinue)){throw 'Parent process was affected.'}
}finally{
    if($owned){$owned.Dispose()}
    $resolved=[IO.Path]::GetFullPath($temporary)
    if(-not $resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'native-study-test-*'){throw 'Unsafe test cleanup path.'}
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
'PASS: syntax, quoted paths, configuration rejection, long-workload definitions, four allocation fixtures, missing/duplicate/unknown buffer handling, decimal locale, tokenizer contract, memory floor, deadlines and owned-process cleanup. No models loaded.'
