#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Validate','Prepare','Run')][string]$Action,
    [Parameter(Mandatory)][string]$WorkRoot,
    [string]$Profile='Q3-4096',
    [ValidateSet('on','off')][string]$RepackMode='on',
    [ValidateSet('chat')][string]$RequestFormat='chat',
    [string]$ModelPath,
    [string]$SessionId,
    [string]$RunManifestPath,
    [ValidateSet("Pilot","R1","R2","R3")][string]$DecodeBlock,
    [ValidateSet('FlashPilot','Micro64Pilot','SettingsR1','SettingsR2','SettingsR3','ConfirmR1','ConfirmR2','ConfirmR3')][string]$SettingsBlock,
    [ValidateRange(123,129)][int]$E6,
    [switch]$Download,
    [switch]$ContinueAfterReview,
    [switch]$Repeat,
    [switch]$RequireFreshRestart
)
$ErrorActionPreference='Stop'
if ($Profile -cne 'Q3-4096' -or ($E6 -and $PSBoundParameters.ContainsKey('Profile'))) {
    throw 'The profile is fixed for this study. E6 selects it from the manifest.'
}
if ($RepackMode -ne 'on' -or ($E6 -and $PSBoundParameters.ContainsKey('RepackMode'))) {
    throw 'Only E6 may use repacking off, as selected by its manifest.'
}
if (($ContinueAfterReview -or $Repeat) -and (!$E6 -or $Action -ne 'Run' -or ($Repeat -and $ContinueAfterReview))) {
    throw 'Choose at most one E6 follow-up switch for Run.'
}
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
function Get-SettingsPlan($Block) {
    switch -CaseSensitive ($Block) {
        'FlashPilot' { return @('NATIVE-8GB-Q3-4K-B128-U128-FAOFF-075', 'NATIVE-8GB-Q3-4K-B128-U128-FAON-076') }
        'Micro64Pilot' { return @('NATIVE-8GB-Q3-4K-B128-U64-FAOFF-077', 'NATIVE-8GB-Q3-4K-B128-U64-FAON-078') }
        'SettingsR1' { return @('NATIVE-8GB-Q3-4K-B128-U64-FAON-079', 'NATIVE-8GB-Q3-4K-B128-U128-FAOFF-080') }
        'SettingsR2' { return @('NATIVE-8GB-Q3-4K-B128-U128-FAOFF-081', 'NATIVE-8GB-Q3-4K-B128-U64-FAON-082') }
        'ConfirmR1' { return @('NATIVE-8GB-Q3-4K-B128-U128-FAOFF-115', 'NATIVE-8GB-Q3-4K-B128-U64-FAON-116') }
        'ConfirmR2' { return @('NATIVE-8GB-Q3-4K-B128-U64-FAON-117', 'NATIVE-8GB-Q3-4K-B128-U128-FAOFF-118') }
        'ConfirmR3' { return @('NATIVE-8GB-Q3-4K-B128-U128-FAOFF-119', 'NATIVE-8GB-Q3-4K-B128-U64-FAON-120') }
        'SettingsR3' { return @('NATIVE-8GB-Q3-4K-B128-U64-FAON-083', 'NATIVE-8GB-Q3-4K-B128-U128-FAOFF-084') }
        default { throw 'Unknown settings block' }
    }
}
function Get-E6Forecast([long]$AvailableBytes, $Plan) {
    if ($AvailableBytes -ge $Plan.fits_from_mib * 1MB) { return 'Fits' }
    if ($AvailableBytes -lt $Plan.does_not_fit_below_mib * 1MB) { return 'Does not fit' }
    return 'Tight'
}
function Get-E6Attempt($Plan, [string]$Root, [switch]$Repeat, [switch]$ContinueAfterReview) {
    $baseId = $Plan.run_id
    $priorId = $null
    $priorOutcome = $null
    $priorReason = $null
    $attempt = 1
    $id = $baseId
    if ($Repeat) {
        $priorId = $baseId
    } elseif ($Plan.e6_run -gt 123) {
        $previous = Get-Item -Path "$repository/experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-E6-*-$($Plan.e6_run-1).run-manifest.json"
        $priorId = (Get-Content -LiteralPath $previous.FullName -Raw | ConvertFrom-Json).run_id
    } elseif ($ContinueAfterReview) {
        throw 'Run 123 has no previous condition to review.'
    }
    if ($priorId) {
        $firstId = $priorId
        $number = 1
        while (Test-Path -LiteralPath "$Root/results/$firstId-REPEAT-$($number+1)") {
            $number++
            $priorId = "$firstId-REPEAT-$number"
        }
        $previousRoot = Join-Path $Root "results/$priorId"
        $endPath = Join-Path $previousRoot 'session-end.json'
        if (!(Test-Path -LiteralPath $endPath)) { throw "Missing complete session record for $priorId." }
        $end = Get-Content -LiteralPath $endPath -Raw | ConvertFrom-Json -AsHashtable
        $priorOutcome = $end.outcome
        if ($end.sessionId -cne $priorId -or !$end.powerGuardReleased -or $priorOutcome -notin @('completed','stopped-low-memory','stopped-deadline','failed','completed-decode-coverage-insufficient','completed-thread-settings-needs-review','completed-allocation-incomplete-needs-review','completed-allocation-mismatch-needs-review')) {
            throw "Review incomplete or unsafe cleanup for $priorId."
        }
        $priorReason = $end['reason']
        if ($end['e6Result'] -notin @('finished','stopped','no-result','not-finished')) {
            throw "Missing E6 result for $priorId."
        }
        if ($Repeat) {
            if ($end.e6Result -ne 'no-result' -or $priorOutcome -in @('completed','stopped-low-memory')) {
                throw 'Repeat requires a no-result attempt.'
            }
            $attempt = $number + 1
            $id = "$baseId-REPEAT-$attempt"
        } elseif ($priorOutcome -ne 'completed' -and !$ContinueAfterReview) {
            throw 'Review the previous E6 run before continuing.'
        } elseif ($priorOutcome -eq 'completed' -and $ContinueAfterReview) {
            throw 'The previous run completed. Continue without the review switch.'
        }
    }
    return [ordered]@{sessionId=$id;plannedId=$baseId;attempt=$attempt;repeat=[bool]$Repeat;
        continueAfterReview=[bool]$ContinueAfterReview;previousSessionId=$priorId;
        previousOutcome=$priorOutcome;previousReason=$priorReason}
}
function Get-E6Result($Outcome, $Attempt) {
    if ($Outcome -eq 'completed') { return 'finished' }
    if ($Outcome -eq 'stopped-low-memory') { return 'stopped' }
    if ($Outcome -eq 'stopped-deadline' -and $Attempt.repeat -and $Attempt.previousOutcome -eq 'stopped-deadline') {
        return 'not-finished'
    }
    return 'no-result'
}
function Assert-E6Manifest($Manifest,$Id,$SourceHash) {
    $plan = $Manifest.e6_run
    $order = @('H1B-Q4_1-ON-4096','H1B-Q4_0-ON-4096','MICRO-Q3_K_L-ON-4096',
        'MICRO-Q4_K_M-OFF-4096','MICRO-Q5_K_M-ON-4096','MICRO-Q8_0-ON-4096','MICRO-Q4_K_M-ON-4096')
    $expectedProfile = $order[$E6-123]
    $family = if ($E6 -le 124) { '1b' } else { 'micro' }
    $quantisation = $expectedProfile.Split('-')[1]
    $expectedFile = "granite-4.0-h-$family-$quantisation.gguf"
    if ($Profile -cne $expectedProfile -or $candidate.filename -cne $expectedFile -or
        !$expectedProfile.EndsWith("-$($RepackMode.ToUpperInvariant())-4096") -or
        $Manifest.catalog_sha256 -cne (Get-FileHash $catalogPath).Hash) {
        throw 'Unexpected E6 model, order or repacking mode.'
    }
    $model = $expectedProfile.Split('-')[0]
    $expectedId = "NATIVE-8GB-E6-$model-$quantisation-4K-$($RepackMode.ToUpperInvariant())-$E6"
    if ($Manifest.run_id -cne $expectedId) { throw 'Unexpected E6 base ID.' }
    if ($Id -cne $expectedId -and $Repeat -and $e6Attempt.plannedId -ceq $expectedId) {
        $expectedId = $e6Attempt.sessionId
    }
    if ($Manifest.status -cne 'planned-not-run' -or $expectedId -cne $Id -or
        $plan -ne $E6 -or $Manifest.profile -cne $Profile -or
        $Manifest.tool_sha256 -cne $SourceHash -or $Manifest.model_sha256 -cne $candidate.sha256 -or
        $Manifest.model_bytes -ne $candidate.bytes -or $Manifest.model_file -cne $candidate.filename -or
        $Manifest.repack_mode -cne $RepackMode -or $Manifest.request_format -cne 'chat' -or
        $Manifest.prompt_threads -ne 8 -or $Manifest.answer_threads -ne 8 -or
        $Manifest.batch_size -ne 128 -or $Manifest.ubatch_size -ne 128 -or
        $Manifest.flash_attention -cne 'off' -or $Manifest.checkpoint_limit -ne 1 -or
        $Manifest.target_input -ne 3276 -or $Manifest.answer_limit -ne 128 -or
        $Manifest.deadline_seconds -ne 900 -or $Manifest.conditions.available_floor_mib -ne 512 -or
        $Manifest.conditions.settling_seconds -ne 180 -or !$Manifest.conditions.restart -or
        !$Manifest.conditions.ac -or $Manifest.conditions.shared_boot -or
        $Manifest.source_request_sha256 -cne (Get-FileHash $referenceRequest).Hash -or
        $Manifest.source_request_sha256 -cne '3001DA7A076E177F0DDEE834272154E129D9EEEAFA3075A6423BC7441FB37369' -or
        $Manifest.protocol_sha256 -cne (Get-FileHash $protocolPath).Hash -or
        $Manifest.predictions_sha256 -cne (Get-FileHash $predictionPath).Hash) {
        throw 'E6 manifest or frozen input mismatch.'
    }
    $rule = ((Get-Content -LiteralPath $predictionPath -Raw) -split '## E6 with one checkpoint')[-1]
    $thresholds = [string]::Format([Globalization.CultureInfo]::InvariantCulture, '| {0} | {1:N0} | {2:N0} |', $Manifest.label,$Manifest.fits_from_mib,$Manifest.does_not_fit_below_mib)
    if (!$rule.Contains($thresholds)) { throw 'Thresholds differ from frozen E6 table.' }
}
function Assert-ThreadManifest($Manifest,$Id,$SourceHash) {
    if ($Manifest.ContainsKey('e6_run')) { Assert-E6Manifest $Manifest $Id $SourceHash; return }
    $decode=$Manifest.ContainsKey('decode_block')
    if($decode -and ($Manifest.workload -cne 'network-lesson-v1' -or $Manifest.prompt_threads -ne 8)){throw 'Invalid generation workload'}
    if($Manifest.ContainsKey('settings_block')){
        $planned=@(Get-SettingsPlan $Manifest.settings_block)
        if($decode -or $Id -cnotin $planned){throw 'Unexpected settings session ID'}
        $first=$Id -ceq $planned[0]
        $small=$Id.Contains('-U64-')
        if($Manifest.position -ne $(if($first){1}else{2}) -or
           $Manifest.flash_attention -cne $(if($Id.Contains('-FAOFF-')){'off'}else{'on'}) -or
           $Manifest.batch_size -ne 128 -or $Manifest.ubatch_size -ne $(if($small){64}else{128}) -or
           $Manifest.source_request_sha256 -cne '3001DA7A076E177F0DDEE834272154E129D9EEEAFA3075A6423BC7441FB37369'){
            throw 'Settings pilot mismatch'
        }
        if ($Manifest.settings_block -clike 'ConfirmR*') {
            $protocol = 'experiments/protocols/8gb-windows-laptop/native-settings-confirmation.md'
            $conditions = $Manifest.conditions
            if ($Manifest.protocol -cne $protocol -or
                $Manifest.protocol_sha256 -cne (Get-FileHash (Join-Path $repository $protocol)).Hash -or
                !$conditions.ac -or !$conditions.shared_boot -or $conditions.restart -ne $first -or
                $conditions.cooldown_before_seconds -ne $(if ($first) {0} else {60}) -or
                $conditions.settling_seconds -ne 180 -or $conditions.available_floor_mib -ne 512) {
                throw 'Unexpected confirmation protocol or boot conditions.'
            }
        }
        $promptThreads=8
        $decodeThreads=8
    }elseif($Id -cnotmatch '^NATIVE-8GB-Q3-4K-THREADS-P([2468])-D([2468])-(PILOT|R[123])-([0-9]{3})$'){
        throw 'Unexpected thread session ID.'
    }else{
        $promptThreads=[int]$Matches[1]
        $decodeThreads=[int]$Matches[2]
    }
    if($Manifest.status -cne 'planned-not-run' -or $Manifest.run_id -cne $Id -or
       $Manifest.profile -cne 'Q3-4096' -or $Manifest.repack_mode -cne 'on' -or
       $Manifest.tool_sha256 -cne $SourceHash -or $Manifest.request_format -cne 'chat' -or
       $Manifest.model_sha256 -cne 'BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29' -or
       $Manifest.capture_sha256 -cne 'E9B5E5C36E47978B0D9ADB5DCF46E69F94FA0D34FD8D0A4821FBE2977135D1F5' -or
       $Manifest.prompt_threads -ne $promptThreads -or $Manifest.answer_threads -ne $decodeThreads -or
       $Manifest.deadline_seconds -ne 900 -or $Manifest.answer_limit -ne $(if($decode){384}else{128}) -or $Manifest.target_input -ne $(if($decode){256}else{3276})){
        throw 'Thread manifest or input identity mismatch.'
    }
}
function Get-ThreadArguments($Captured,$Path,$Port,$Manifest){
    $values=Get-RepackArguments $Captured $Manifest.repack_mode $Path $Port
    if ($Manifest.ContainsKey('e6_run')) {
        if ($values -contains '--ctx-checkpoints') { throw 'Duplicate checkpoint limit.' }
        $values += @('--ctx-checkpoints','1')
    }
    $index=[array]::IndexOf($values,'--threads')
    if($index -lt 0 -or $values[$index+1] -ne '8' -or $values -contains '--threads-batch' -or
        @($values|Where-Object {$_ -eq '--threads'}).Count -ne 1){throw 'Unexpected thread flags'}
    $values[$index+1]=[string]$Manifest.answer_threads
    if($Manifest.ContainsKey('settings_block') -or $Manifest.ContainsKey('e6_run')){
        foreach($flag in '--batch-size','--flash-attn'){
            $at=[array]::IndexOf($values,$flag)
            if($at -lt 0 -or @($values -ceq $flag).Count -ne 1 -or
               $values[$at+1] -cne $(if($flag -eq '--batch-size'){'128'}else{'off'})){throw 'Unexpected baseline batch or flash arguments'}
            $values[$at+1]=if($flag -eq '--batch-size'){[string]$Manifest.batch_size}else{$Manifest.flash_attention}
        }
        if($values -contains '--ubatch-size'){throw 'Duplicate microbatch override'}
        $values+=@('--ubatch-size',[string]$Manifest.ubatch_size)
    }
    return ,($values + @('--threads-batch',[string]$Manifest.prompt_threads))
}
function Test-ThreadLog($Lines,$Manifest){
    $pattern='n_threads\s*=\s*(\d+)\s*\(n_threads_batch\s*=\s*(\d+)\)'
    $info=@($Lines -match $pattern)
    if($info.Count -ne 1 -or $info[0] -notmatch $pattern){return $false}
    if([int]$Matches[1] -ne $Manifest.answer_threads -or [int]$Matches[2] -ne $Manifest.prompt_threads){return $false}
    if ($Manifest.ContainsKey('e6_run') -and
        (-not ($Lines -match 'context checkpoints enabled, max = 1,') -or -not ($Lines -match 'llama_context:\s*n_ctx\s*=\s*4096\b'))) {
        return $false
    }
    if($Manifest.ContainsKey('settings_block') -or $Manifest.ContainsKey('e6_run')){
        $expected=@{n_batch=$Manifest.batch_size;n_ubatch=$Manifest.ubatch_size;flash_attn=$(if($Manifest.flash_attention -eq 'on'){'enabled'}else{'disabled'})}
        foreach($key in $expected.Keys){
            $entries=@($Lines -match "\b$key\s*=")
            if($entries.Count -ne 1 -or $entries[0] -cnotmatch "\b$key\s*=\s*$($expected[$key])\b"){return $false}
        }
        return $true
    }
    return ([int]$Matches[1] -eq $Manifest.answer_threads -and [int]$Matches[2] -eq $Manifest.prompt_threads -and
        ($Lines -match 'n_batch\s*=\s*128\b').Count -ge 1 -and ($Lines -match 'n_ubatch\s*=\s*128\b').Count -ge 1)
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
foreach($name in @('Write-NewJson','Read-Memory','Read-Options','Assert-CpuOptions','Read-NativeAllocations','Wait-Observed','Request-Json','Token-Count','Get-LongPromptSpec')){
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
if((Get-FileHash $shared).Hash -cne '25F2E49A52CE4D5AD0C9E1CD5DE5E417962CE2E9E270C7BF2B5F8690CE6F198A'){throw 'Shared cleanup/model identity helpers changed.'}
$sharedAst=[Management.Automation.Language.Parser]::ParseFile($shared,[ref]$tokens,[ref]$errors)
foreach($name in @('Assert-SmallModelFile','Close-SmallModelResources')){
    $helper=@($sharedAst.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw 'Shared cleanup helper missing.'};Invoke-Expression $helper[0].Extent.Text
}
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ThreadStudyCpu {
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("powrprof.dll")]
    static extern uint CallNtPowerInformation(int level, IntPtr input, int size, [Out] uint[] output, int bytes);
    public static long[] Times() {
        if(!GetSystemTimes(out long idle, out long kernel, out long user))
            throw new System.ComponentModel.Win32Exception();
        return new long[]{idle, kernel+user};
    }
    public static uint[] MHz() {
        int n=Environment.ProcessorCount;
        var data=new uint[6*n];
        var status=CallNtPowerInformation(11,IntPtr.Zero,0,data,4*data.Length);
        if(status!=0) throw new Exception("Processor power information unavailable: "+status);
        var mhz=new uint[n];
        for(int i=0;i<n;i++) mhz[data[i*6]]=data[i*6+2];
        return mhz;
    }
}
"@
$script:performance=[Diagnostics.PerformanceCounter]::new('Processor Information','% Processor Performance','_Total',$true)
$null=$script:performance.NextValue()
$script:previousCpu=$null
function Get-ThreadCpuSample {
    $times=[ThreadStudyCpu]::Times()
    $busy=$null
    if($null -ne $script:previousCpu){
        $total=$times[1]-$script:previousCpu[1]
        $idle=$times[0]-$script:previousCpu[0]
        if($total -gt 0 -and $idle -ge 0 -and $idle -le $total){
            $busy=100.0*($total-$idle)/$total
        }
    }
    $script:previousCpu=$times
    $perf=$script:performance.NextValue()
    [ordered]@{performancePercent=if($null -ne $busy){$perf}else{$null};systemBusyPercent=$busy;idleTicks=$times[0];totalTicks=$times[1];reportedMHz=[ThreadStudyCpu]::MHz()}
}
function Sample-Now([switch]$Force){
    if(-not $Force -and $script:clock.Elapsed.TotalSeconds -lt $script:nextSample){return}
    if([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1){throw 'ac_power_lost'}
    $m=Read-Memory;$self.Refresh()
    $sample=[ordered]@{utc=[DateTimeOffset]::UtcNow.ToString('o');elapsedSeconds=$script:clock.Elapsed.TotalSeconds;phase=$script:phase;
        availableBytes=$m.availableBytes;committedBytes=$m.committedBytes;commitLimitBytes=$m.commitLimitBytes;systemCacheBytes=$m.systemCacheBytes;
        observerWorkingSetBytes=$self.WorkingSet64;observerPrivateBytes=$self.PrivateMemorySize64;observerCpuSeconds=$self.TotalProcessorTime.TotalSeconds}
    if($null -ne $script:server){
        $p=$script:server.Process
        if($p.HasExited){throw "server_exited:$($p.ExitCode)"}
        $p.Refresh();$sample.serverPid=$p.Id;$sample.serverStartUtc=$p.StartTime.ToUniversalTime().ToString('o')
        $sample.workingSetBytes=$p.WorkingSet64;$sample.privateBytes=$p.PrivateMemorySize64;$sample.peakWorkingSetBytes=$p.PeakWorkingSet64;$sample.cpuSeconds=$p.TotalProcessorTime.TotalSeconds
    }
    $sample.cpu=Get-ThreadCpuSample
    $script:samples.WriteLine(($sample | ConvertTo-Json -Compress))
    $script:minimumAvailable=[math]::Min($script:minimumAvailable,[double]$m.availableBytes)
    $script:nextSample=$script:clock.Elapsed.TotalSeconds+1
    if ($E6 -and [GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1) { throw 'AC power lost' }
    if($m.availableBytes -lt 512MB){throw 'memory_floor_below_512_MiB'}
    return [pscustomobject]$sample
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
$sourceHash=(Get-FileHash $PSCommandPath).Hash
if ($Download -and (!$E6 -or $Action -ne 'Prepare')) { throw 'Download requires E6 preparation.' }
if ($E6) {
    if ($SettingsBlock -or $DecodeBlock -or $SessionId -or $RunManifestPath -or $ModelPath) {
        throw 'E6 selects its own model and manifest.'
    }
    $protocolPath = Join-Path $repository 'experiments/protocols/8gb-windows-laptop/native-e6-forecast.md'
    $predictionPath = Join-Path $repository 'experiments/protocols/8gb-windows-laptop/memory-predictions.md'
    $catalogPath = Join-Path $repository 'experiments/protocols/8gb-windows-laptop/memory-tool-files.json'
    if ((Get-FileHash $catalogPath).Hash -cne '55F14C3CD5E343D4339EFC585CEDF33022543DA721DF208C865CAF3FF243C93C' -or
        (Get-FileHash $predictionPath).Hash -cne '8E9A74E7D34F0371A4BB5C88F010BA804536A1981E86AFD20E851239BCF1CFCA') {
        throw 'Frozen E6 inputs changed.'
    }
    $planFile = Get-Item -Path "$repository/experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-E6-*-$E6.run-manifest.json"
    $RunManifestPath = $planFile.FullName
    $plan = Get-Content -LiteralPath $RunManifestPath -Raw | ConvertFrom-Json -AsHashtable
    $SessionId = $plan.run_id
    $Profile = $plan.profile
    $RepackMode = $plan.repack_mode
    $catalog = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json -AsHashtable
    $candidate = $catalog.models | Where-Object filename -CEQ $plan.model_file
    $referenceRequest = Join-Path $repository 'experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/Q3-4096/request.json'
    Assert-E6Manifest $plan $SessionId $sourceHash
    $ModelPath = Join-Path $WorkRoot "e6/models/$($candidate.filename)"
    $healthTool = Join-Path $PSScriptRoot 'Invoke-NativeRepackResidency.ps1'
    if ((Get-FileHash $healthTool).Hash -cne '72C2A9721C5D76EED79CEBD7736002F6CB4F5D0C919F5781CF5DDF3C051F827B') {
        throw 'Reviewed health helper changed.'
    }
    $healthAst = [Management.Automation.Language.Parser]::ParseFile($healthTool,[ref]$null,[ref]$null)
    $healthFn = $healthAst.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Wait-ResidencyHealth'},$true)
    . ([scriptblock]::Create($healthFn.Extent.Text))
}
if($Action -eq 'Validate'){
    $null=Get-ThreadCpuSample;Start-Sleep -Milliseconds 1050;$probe=Get-ThreadCpuSample
    if($null -eq $probe.systemBusyPercent -or $probe.reportedMHz.Count -ne 8){throw "CPU counters unavailable"}
    $memory=Read-Memory
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    try{$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus()}finally{$guard.Dispose()}
    [pscustomobject]@{status='validated-without-inference';cpu=$probe;availableMiB=$memory.availableBytes/1MB;acLineStatus=$ac;
        runtime='pinned closure verified';models='Not required by Validate; each needs Prepare before Run';profiles=@($Profile)}
    return
}
if (!$E6) {
$candidate=@{sha256='BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29';bytes=1555472032}
$prediction=@{kv_mib=32;base_recurrent_mib=73.79;repack_bytes=369229824;repack_mib=352.125}
$preparedFolder=Join-Path $WorkRoot 'e10-threads/prepared'
} else {
    $prediction = $plan.forecast
    $preparedFolder = Join-Path $WorkRoot 'e6/prepared'
}
$preparedPath=Join-Path $preparedFolder "$Profile.$($sourceHash.Substring(0,12)).json"
if($Action -eq 'Prepare'){
    if(-not $ModelPath){$ModelPath=$base.models.Q3.path}
    $ModelPath=[IO.Path]::GetFullPath($ModelPath)
    if($ModelPath.StartsWith($repository+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Keep model weights outside the repository.'}
    if(Test-Path -LiteralPath $preparedPath){throw 'Model preparation exists; nothing overwritten.'}
    if ($E6 -and (Get-PSDrive C).Free -lt 4GB) { throw 'C: has less than 4 GiB free.' }
    if ($Download -and !(Test-Path -LiteralPath $ModelPath)) {
        if ([IO.Path]::GetPathRoot($ModelPath) -ne 'C:\') { throw 'Expected C: for the E6 model store.' }
        $partial = "$ModelPath.partial"
        if (Test-Path -LiteralPath $partial) { throw 'Review the existing partial file first.' }
        $free = (Get-PSDrive C).Free
        if ($free -lt $candidate.bytes + 4GB) { throw 'Download would leave less than 4 GiB free on C:.' }
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($ModelPath)) | Out-Null
        Invoke-WebRequest -Uri $candidate.download_url -OutFile $partial -ErrorAction Stop
        Assert-SmallModelFile $candidate $partial -Hash
        if ((Get-PSDrive C).Free -lt 4GB) { throw 'Review disk space before continuing.' }
        [IO.File]::Move($partial,$ModelPath)
    }
    Assert-SmallModelFile $candidate $ModelPath -Hash
    [IO.Directory]::CreateDirectory($preparedFolder)|Out-Null
    $item=Get-Item -LiteralPath $ModelPath
    Write-NewJson @{profile=$Profile;requestFormat=$RequestFormat;preparedUtc=[DateTimeOffset]::UtcNow.ToString('o');modelPath=$ModelPath;modelSha256=$candidate.sha256;
        modelBytes=$item.Length;modelLastWriteUtc=$item.LastWriteTimeUtc.ToString('o');captureSha256=(Get-FileHash $capturePath).Hash;
        scriptSha256=(Get-FileHash $PSCommandPath).Hash;prediction=$prediction} $preparedPath
    "Model verified and prepared without execution: $preparedPath. Use Windows Restart before Run."
    return
}
function New-DecodeRequest {
    $lesson='Write a study guide for a first-year computing student. Explain how a laptop sends a file to another computer on the same local network. Cover these eight topics in order: network adapters, wireless access points, IP addresses, address resolution, TCP connections, packet delivery, error recovery and file integrity. Give each topic a numbered heading followed by three complete sentences and a practical example. Use the same two students sharing a class project throughout. Define each technical term when it first appears. Write about 450 words. Begin directly with the first topic.'
    [ordered]@{model='local-granite';messages=@(
        [ordered]@{role='system';content='You are Granite Edge AI, a computing tutor. Give clear, accurate explanations for beginners.'},
        [ordered]@{role='user';content=$lesson}
    );stream=$true;max_tokens=384;temperature=0;seed=42;cache_prompt=$false}
}
function Assert-DecodeReady {
    if([GraniteNativeStudy.PowerStatus]::ReadACLineStatus() -ne 1){throw 'Connect charger before testing'}
    if((Read-Memory).availableBytes -lt 512MB){throw 'Memory below safety floor'}
    if(Get-Process -Name 'llama-server','IBM Granite with TurboQuant (Intel)' -ErrorAction SilentlyContinue){throw 'Unexpected live app or server'}
}
function Get-DecodePlan($Block){
    switch -CaseSensitive ($Block){
        'Pilot' {$order=8,6;$first=50;$tag='PILOT'}
        'R1' {$order=6,2,4,8;$first=52;$tag=$Block}
        'R2' {$order=2,8,6,4;$first=56;$tag=$Block}
        'R3' {$order=4,6,8,2;$first=60;$tag=$Block}
        default {throw 'Unknown block'}
    }
    foreach($threads in $order){
        'NATIVE-8GB-Q3-4K-THREADS-P8-D{0}-{1}-{2:000}' -f $threads,$tag,$first
        $first++
    }
}
function Invoke-ThreadSession($SessionId,$RunManifestPath,$position){
$script:previousCpu=$null
if(-not $RequireFreshRestart -or -not $RunManifestPath -or $SessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$'){throw 'Run needs a new SessionId, RunManifestPath and -RequireFreshRestart.'}
$manifest=Get-Content -LiteralPath $RunManifestPath -Raw|ConvertFrom-Json -AsHashtable
if((Get-FileHash $capturePath).Hash -cne $manifest.capture_sha256){throw 'Capture mismatch'}
Assert-ThreadManifest $manifest $SessionId $sourceHash
if([bool]$SettingsBlock -ne $manifest.ContainsKey('settings_block')){throw 'Wrong settings mode'}
if([bool]$DecodeBlock -ne $manifest.ContainsKey('decode_block')){throw 'Wrong experiment mode'}
$prepared=Get-Content -LiteralPath $preparedPath -Raw|ConvertFrom-Json -AsHashtable
if($prepared.requestFormat -cne $RequestFormat -or $prepared.modelSha256 -cne $candidate.sha256 -or $prepared.captureSha256 -cne (Get-FileHash $capturePath).Hash -or $manifest.capture_sha256 -cne (Get-FileHash $capturePath).Hash -or
   $prepared.scriptSha256 -cne (Get-FileHash $PSCommandPath).Hash){throw 'Thread study preparation changed; review and prepare a new condition.'}
Assert-SmallModelFile $candidate $prepared.modelPath
if((Get-Item $prepared.modelPath).LastWriteTimeUtc -ne ([DateTimeOffset]$prepared.modelLastWriteUtc).UtcDateTime){throw 'Model metadata changed; reverify before a new run.'}
$ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus();if($ac -ne 1){throw 'Connect the charger; confirmed AC power is required.'}
$sessionRoot=Join-Path $WorkRoot "results/$SessionId";$guardPath=Join-Path $WorkRoot "power-guards/$SessionId.json"
if((Test-Path $sessionRoot) -or (Test-Path $guardPath)){throw 'Run ID exists; nothing overwritten.'}
$guard=$null;$script:server=$null;$script:samples=$null;$client=$null;$script:minimumAvailable=[double]::PositiveInfinity
$row=[ordered]@{profile=$Profile;repackMode=$RepackMode;requestFormat=$RequestFormat;outcome='incomplete';reason=$null;context=4096;prediction=$prediction;healthReadySeconds=$null;
    inputTokens=$null;predictedTokens=$null;responseNonempty=$null;requestWallSeconds=$null;minimumSampledAvailableBytes=$null}
$power=[ordered]@{sessionId=$SessionId;repackMode=$RepackMode;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');lastBootUtc=$boot.ToString('o');acLineStatus=$ac;
    scriptSha256=(Get-FileHash $PSCommandPath).Hash;manifestSha256=(Get-FileHash $RunManifestPath).Hash;released=$false}
try{
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    if ($E6) {
        $power.e6Attempt = $e6Attempt
        $row.e6Attempt = $e6Attempt
    }
    $runRoot=Join-Path $sessionRoot $Profile;[IO.Directory]::CreateDirectory($runRoot)|Out-Null
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($guardPath))|Out-Null
    Write-NewJson $power $guardPath
    $power.activePowerScheme=(@(& powercfg.exe /GETACTIVESCHEME)-join ' ').Trim();if($LASTEXITCODE -ne 0){throw 'Could not read the power scheme.'}
    $environment = @{sessionId=$SessionId;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');os=($os|Select-Object Caption,Version,BuildNumber,LastBootUpTime);
        disk=(Get-PSDrive C|Select-Object Used,Free);model=$prepared;candidate=$candidate;runtimeSourceCommit=$base.sourceCommit;prediction=$prediction;
        reuse=@{diagnosticSha256=$nativeHash;awakeSha256=$awakeHash};sampleIntervalSeconds=1;availableMemoryStopMiB=512;
        startupDeadlineSeconds=30;longDeadlineSeconds=900;promptThreads=$manifest.prompt_threads;answerThreads=$manifest.answer_threads;repackMode=$RepackMode;requestFormat=$RequestFormat;block=$blockName;position=$position;cacheCondition='Fresh server, normal warmup, OS cache uncontrolled'}
    if ($E6) { $environment.e6Attempt = $e6Attempt }
    Write-NewJson $environment (Join-Path $sessionRoot 'environment.json')
    $self=[Diagnostics.Process]::GetCurrentProcess();$script:clock=[Diagnostics.Stopwatch]::StartNew();$script:nextSample=0.0;$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='before_start'
    $script:samples=[IO.StreamWriter]::new([IO.File]::Open((Join-Path $runRoot 'samples.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read),[Text.UTF8Encoding]::new($false));$script:samples.AutoFlush=$true
    $before=Sample-Now -Force;$row.availableBeforeBytes=$before.availableBytes
    if ($E6) {
        $row.fitForecast = Get-E6Forecast $before.availableBytes $manifest
        Write-NewJson @{availableBeforeBytes=$before.availableBytes;prediction=$row.fitForecast;
            fitsFromMiB=$manifest.fits_from_mib;doesNotFitBelowMiB=$manifest.does_not_fit_below_mib} (Join-Path $runRoot 'prelaunch.json')
    }
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$port=$listener.LocalEndpoint.Port;$listener.Stop()
    $arguments=Get-ThreadArguments $capture.arguments $prepared.modelPath $port $manifest
    $executable=Join-Path $WorkRoot 'runtime-cpu/llama-server.exe'
    Write-NewJson @{executable=$executable;arguments=$arguments;sourceCaptureSha256=(Get-FileHash $capturePath).Hash} (Join-Path $runRoot 'command.json')
    $handler=[Net.Http.SocketsHttpHandler]::new();$handler.UseProxy=$false;$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.BaseAddress=[Uri]"http://127.0.0.1:$port/";$client.Timeout=[Threading.Timeout]::InfiniteTimeSpan
    $script:phase='load';$start=$script:clock.Elapsed.TotalSeconds;$script:server=[NativeStudyServer]::new($executable,$arguments,$runRoot);$healthy=$false
    if ($E6) { Wait-ResidencyHealth $start; $healthy=$true }
    while(!$healthy -and $script:clock.Elapsed.TotalSeconds-$start -lt 30){try{$health=Request-Json '/health' $null 1;if($health.status -eq 'ok'){$healthy=$true;break}}catch{if($_.Exception.Message -match 'memory_floor|server_exited'){throw}};Sample-Now|Out-Null;[Threading.Thread]::Sleep(100)}
    if(-not $healthy){throw 'deadline:startup_30_seconds'}
    $row.healthReadySeconds=$script:clock.Elapsed.TotalSeconds-$start;$afterLoad=Sample-Now -Force;$row.afterLoadWorkingSetBytes=$afterLoad.workingSetBytes;$row.afterLoadPrivateBytes=$afterLoad.privateBytes
    # One independent, cold-history request. Use the model's actual chat template.
    if($SettingsBlock -or $E6){
        $script:phase='count_long_prompt'
        $body=Get-Content -LiteralPath $referenceRequest -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
        try {
            $count=Request-Json '/v1/chat/completions/input_tokens' $body 30
        } catch [OperationCanceledException] {
            throw 'deadline:count_long_prompt'
        }
        $bestCount=$count.input_tokens
        if($count.object -cne 'response.input_tokens' -or $bestCount -ne 3276){throw 'Reference prompt token count changed'}
    }elseif($DecodeBlock){
        $script:phase='count_generation_prompt'
        $body=New-DecodeRequest
        $count=Request-Json '/v1/chat/completions/input_tokens' $body 30
        $bestCount=$count.input_tokens
        if($count.object -cne 'response.input_tokens' -or $bestCount -lt 128 -or $bestCount -gt 256){throw 'Unexpected generation prompt length'}
    }else{
    $spec=Get-LongPromptSpec 'notes-explanation'
    $system="You are Granite Edge AI, a concise general-purpose assistant. Answer the user's question directly and accurately. Distinguish facts from uncertainty and state when you are unsure."
    $script:phase='count_long_prompt'
    $low=0; $high=3276; $bestCount=0
    while($low -le $high){
        $middle=[int][math]::Floor(($low+$high)/2)
        $text=$spec.prefix+($spec.repeatedUnit*$middle)+$spec.suffix
        $candidateBody=[ordered]@{model='local-granite';messages=@(
            @{role='system';content=$system},@{role='user';content=$text}
        );stream=$true;max_tokens=128;temperature=0;seed=42;cache_prompt=$false}
        $count=Request-Json '/v1/chat/completions/input_tokens' $candidateBody 30
        if($count.object -cne 'response.input_tokens' -or $count.input_tokens -lt 1){throw 'Token count unavailable'}
        if($count.input_tokens -le 3276){
            $bestCount=$count.input_tokens; $body=$candidateBody; $low=$middle+1
        }else{$high=$middle-1}
    }
    if($bestCount -lt 3072){throw 'Long input outside target range'}
    }
    if ($E6) { [IO.File]::Copy($referenceRequest,(Join-Path $runRoot 'request.json')) }
    else { Write-NewJson $body (Join-Path $runRoot 'request.json') }
    $row.inputTokens=$bestCount
    Write-Host "Starting chat request with $bestCount input tokens."
    $request=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post,'/v1/chat/completions')
    $request.Headers.Accept.ParseAdd('text/event-stream')
    if ($E6) {
        $request.Content = [Net.Http.ByteArrayContent]::new([IO.File]::ReadAllBytes($referenceRequest))
        $request.Content.Headers.ContentType = [Net.Http.Headers.MediaTypeHeaderValue]::new('application/json')
    } else {
        $request.Content=[Net.Http.StringContent]::new(($body|ConvertTo-Json -Depth 8 -Compress),[Text.Encoding]::UTF8,'application/json')
    }
    $response=$null; $reader=$null; $writer=$null
    $script:phase='prefill'; Sample-Now -Force|Out-Null
    $start=$script:clock.Elapsed.TotalSeconds
    $row.firstTextSeconds=$null
    $answer=''; $finish=$null; $timing=$null
    try{
        $writer=[IO.StreamWriter]::new((Join-Path $runRoot 'response.sse'),$false,[Text.UTF8Encoding]::new($false))
        $writer.AutoFlush=$true
        $response=Wait-Observed ($client.SendAsync($request,[Net.Http.HttpCompletionOption]::ResponseHeadersRead)) 900
        $response.EnsureSuccessStatusCode() | Out-Null
        $reader=[IO.StreamReader]::new($response.Content.ReadAsStream())
        while($true){
            $left=900-($script:clock.Elapsed.TotalSeconds-$start)
            if($left -le 0){throw 'deadline:long_chat'}
            $line=Wait-Observed ($reader.ReadLineAsync()) $left
            if($null -eq $line){throw 'Stream ended before DONE'}
            $writer.WriteLine($line)
            if(-not $line.StartsWith('data:')){continue}
            $data=$line.Substring(5).Trim()
            if($data -eq '[DONE]'){break}
            $event=ConvertFrom-Json $data -AsHashtable
            if($event.ContainsKey('error')){throw 'Engine stream error'}
            if($event.ContainsKey('timings')){$timing=$event.timings}
            if(!$event.choices.Count){continue}
            $choice=$event.choices[0]
            $part=[string]$choice.delta['content']
            if($part.Length -and $null -eq $row.firstTextSeconds){
                $row.firstTextSeconds=$script:clock.Elapsed.TotalSeconds-$start
                $script:phase='decode'; Sample-Now -Force|Out-Null
            }
            $answer+=$part
            if($choice['finish_reason']){$finish=$choice.finish_reason}
        }
    }finally{
        if($writer){$writer.Dispose()}
        if($reader){$reader.Dispose()}
        if($response){$response.Dispose()}
        $request.Dispose()
    }
    $row.requestWallSeconds=$script:clock.Elapsed.TotalSeconds-$start
    $script:phase='after_long'; $afterLong=Sample-Now -Force
    $row.afterLongWorkingSetBytes=$afterLong.workingSetBytes
    $row.afterLongPrivateBytes=$afterLong.privateBytes
    $row.responseNonempty=-not [string]::IsNullOrWhiteSpace($answer)
    $row.finish=$finish; $row.timings=$timing
    if(!$timing -or $timing.prompt_n -ne $bestCount -or $timing.cache_n -ne 0 -or
       $timing.prompt_ms -le 0 -or $timing.predicted_ms -le 0){throw 'Check prompt coverage and timings'}
    $row.predictedTokens=$timing.predicted_n
    $minimumTokens=if($E6){1}elseif($DecodeBlock){256}else{32}
    if ($E6 -and $timing.predicted_n -gt 128) { throw 'E6 answer limit exceeded.' }
    if($DecodeBlock -and $timing.predicted_n -gt 384){throw 'Answer limit exceeded'}
    $row.outcome=if($row.responseNonempty -and $finish -in @('stop','length') -and $timing.predicted_n -ge $minimumTokens){'completed'}else{'completed-decode-coverage-insufficient'}
}catch{$row.reason=$_.Exception.Message;$row.outcome=if($row.reason -match 'memory_floor'){'stopped-low-memory'}elseif($row.reason -match 'deadline|cancelled|canceled'){'stopped-deadline'}else{'failed'}}finally{
    $cleanup=Close-SmallModelResources @{server=$script:server;samples=$script:samples;client=$client;guard=$guard}
    $script:server=$null;$power.released=$cleanup.powerGuardReleased;$row.cleanupFailures=$cleanup.failures
    if($cleanup.failures.Count){$row.outcome='cleanup-failed-needs-review'}
    if(Test-Path -LiteralPath $sessionRoot){
        $row.minimumSampledAvailableBytes=if([double]::IsPositiveInfinity($script:minimumAvailable)){$null}else{$script:minimumAvailable}
        $lines=@(foreach($name in @('stdout.log','stderr.log')){if(Test-Path (Join-Path $runRoot $name)){Get-Content (Join-Path $runRoot $name)}})
        $row.threadSettingsVerified=Test-ThreadLog $lines $manifest
        if($row.outcome -eq "completed" -and !$row.threadSettingsVerified){$row.outcome="completed-thread-settings-needs-review"}
        $row.allocations=Read-NativeAllocations $lines
        if($row.outcome -eq 'completed' -and $row.allocations.allocationCaptureStatus -ne 'reported-components-extracted'){$row.outcome='completed-allocation-incomplete-needs-review'}
        $row.predictionMatches=@{kv=($null -ne $row.allocations.values.kvMiB -and [math]::Abs($row.allocations.values.kvMiB-$prediction.kv_mib) -le 0.0051);
            baseRecurrent=($null -ne $row.allocations.values.recurrentMiB -and [math]::Abs($row.allocations.values.recurrentMiB-$prediction.base_recurrent_mib) -le 0.0051)}
        if ($E6) {
            $actual = $row.allocations.values.repackMiB
            $expected = $prediction.repack_mib
            $row.repackCheck = if ($expected -eq 0) {
                Get-RepackReportStatus 'off' $actual
            } elseif ($null -ne $actual -and [math]::Abs($actual-$expected) -le 0.01) {
                'expected-buffer-reported'
            } else { 'unexpected-repack-report' }
        } else {
            $row.repackCheck=Get-RepackReportStatus $RepackMode $row.allocations.values.repackMiB
        }
        if($row.outcome -ceq 'completed' -and ($row.repackCheck -ceq 'unexpected-repack-report' -or -not $row.predictionMatches.kv -or -not $row.predictionMatches.baseRecurrent)){$row.outcome='completed-allocation-mismatch-needs-review'}
        $endRecord = @{sessionId=$SessionId;endedUtc=[DateTimeOffset]::UtcNow.ToString('o');outcome=$row.outcome;powerGuardReleased=$power.released;scope=$(if($E6){'E6 native memory forecast'}elseif($SettingsBlock){'E4 and E10 native settings study'}else{'E10 native chat thread study'})}
        if ($E6) {
            $row.e6Result = Get-E6Result $row.outcome $e6Attempt
            $endRecord.e6Result = $row.e6Result
            $endRecord.reason = $row.reason
            $endRecord.e6Attempt = $e6Attempt
        }
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        Write-NewJson $endRecord (Join-Path $sessionRoot 'session-end.json')
        $power.endedUtc=[DateTimeOffset]::UtcNow.ToString('o');[IO.File]::WriteAllText($guardPath,($power|ConvertTo-Json -Depth 8)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    }

}
Write-Output "Finished $(if($E6){'E6'}else{'E10'}) ${SessionId}: $($row.outcome). Reason: $($row.reason). Review $sessionRoot before another run."
if ($E6) { Write-Host "E6 result: $($row.e6Result)" }
if($row.outcome -ne 'completed'){throw 'Study needs review; do not retry the same ID.'}

}
if(!$RequireFreshRestart){throw 'Specify -RequireFreshRestart'}
if ($E6 -and (Get-PSDrive C).Free -lt 4GB) { throw 'C: has less than 4 GiB free.' }
if($SettingsBlock -and $DecodeBlock){throw 'Choose one block type'}
$blockName=if($SettingsBlock){$SettingsBlock}else{$DecodeBlock}
if($blockName){
    if($SessionId -or $RunManifestPath){throw 'Block determines run IDs'}
    if($SettingsBlock){
        $ids=@(Get-SettingsPlan $SettingsBlock)
        $referenceRequest=Join-Path $repository 'experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/Q3-4096/request.json'
    }else{$ids=@(Get-DecodePlan $DecodeBlock)}
    $paths=@(foreach($id in $ids){Join-Path $repository "experiments/manifests/8gb-windows-laptop/runs/$id.run-manifest.json"})
}else{
    $ids=@($SessionId);$paths=@($RunManifestPath)
}
$prepared=Get-Content -LiteralPath $preparedPath -Raw | ConvertFrom-Json -AsHashtable
$lock=[IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
if ($E6) {
    $e6Attempt = Get-E6Attempt $plan $WorkRoot -Repeat:$Repeat -ContinueAfterReview:$ContinueAfterReview
    $ids = @($e6Attempt.sessionId)
}
$records=@()
for($i=0;$i -lt $ids.Count;$i++){
    $id=$ids[$i]
    $plan=Get-Content -LiteralPath $paths[$i] -Raw | ConvertFrom-Json -AsHashtable
    Assert-ThreadManifest $plan $id $sourceHash
    if ($SettingsBlock -clike 'ConfirmR*' -and $plan.settings_block -cne $SettingsBlock) {
        throw 'Unexpected confirmation block.'
    }
    if($SettingsBlock -and ($plan.settings_block -cne $SettingsBlock -or $plan.position -ne ($i+1) -or
        $plan.source_request_sha256 -cne (Get-FileHash $referenceRequest).Hash)){throw 'Settings plan or reference request changed'}
    if($DecodeBlock -and ($plan.decode_block -cne $DecodeBlock -or $plan.position -ne ($i+1))){throw 'Unexpected block order'}
    if((Test-Path "$WorkRoot/results/$id") -or (Test-Path "$WorkRoot/power-guards/$id.json")){throw 'Existing run in block'}
}
$os=Get-CimInstance Win32_OperatingSystem;$boot=([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime()
$latest=[DateTimeOffset]$prepared.preparedUtc
foreach($path in @($PSCommandPath,$capturePath,$preparedPath)){$modified=[DateTimeOffset](Get-Item $path).LastWriteTimeUtc;if($modified -gt $latest){$latest=$modified}}
if($boot -le $latest){throw 'Restart after final preparation.'}
foreach($path in $paths){
    if(([DateTimeOffset](Get-Item $path).LastWriteTimeUtc) -ge $boot){throw 'Restart after planning.'}
}
Write-Host 'Checking boot age. Waiting for 180 seconds of uptime if needed.'
while(([DateTimeOffset]::UtcNow-$boot).TotalSeconds -lt 180){
    Assert-DecodeReady
    Start-Sleep -Seconds 1
}
if(@([Diagnostics.Process]::GetProcessesByName('llama-server')).Count -or @([Diagnostics.Process]::GetProcessesByName('IBM Granite with TurboQuant (Intel)')).Count){throw 'Close Granite and existing model servers first.'}
foreach($record in Get-ChildItem (Join-Path $WorkRoot 'results') -Filter environment.json -Recurse -File){$old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable;if(([DateTimeOffset]$old.os.LastBootUpTime).UtcTicks -eq $boot.UtcTicks){throw 'This boot already has a native attempt; Restart for a separate thread check.'}}
if(Test-Path (Join-Path $WorkRoot 'power-guards')){
    foreach($record in Get-ChildItem (Join-Path $WorkRoot 'power-guards') -Filter '*.json' -File){
        $old=Get-Content $record.FullName -Raw|ConvertFrom-Json -AsHashtable
        if($old.ContainsKey('lastBootUtc') -and ([DateTimeOffset]$old.lastBootUtc).UtcTicks -eq $boot.UtcTicks){throw 'This boot already has a study attempt; Restart before another condition.'}
    }
}

if($blockName){
    $summaryPath=Join-Path $WorkRoot "e10-threads/$($ids[0]).block.json"
    if(Test-Path $summaryPath){throw 'Block summary already exists'}
}
for($i=0;$i -lt $ids.Count;$i++){
    if($i -gt 0){
        Write-Host 'Waiting 60 seconds between servers.'
        for($second=0;$second -lt 60;$second++){Assert-DecodeReady;Start-Sleep -Seconds 1}
    }
    Assert-DecodeReady
    $id=$ids[$i]
    Write-Host "Starting $id"
    Invoke-ThreadSession $id $paths[$i] ($i+1)
    Assert-DecodeReady
    if($blockName){
        $result=Get-Content "$WorkRoot/results/$id/Q3-4096/summary.json" -Raw | ConvertFrom-Json
        if($i -and $result.inputTokens -ne $records[0].inputTokens){throw 'Prompt count changed'}
        $records+=[ordered]@{id=$id;position=$i+1;inputTokens=$result.inputTokens;tokens=$result.predictedTokens;finish=$result.finish;tokensPerSecond=$result.timings.predicted_per_second;minimumAvailableBytes=$result.minimumSampledAvailableBytes}
    }
}
if($blockName){Write-NewJson @{block=$blockName;bootUtc=$boot.ToString('o');runs=$records} $summaryPath;Write-Host "Block complete. Review $summaryPath"}
}finally{$lock.Dispose()}
