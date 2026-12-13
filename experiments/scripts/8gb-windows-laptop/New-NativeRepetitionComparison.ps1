#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$RepositoryRoot=([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))),
    [string]$OutputDirectory,
    [switch]$ReplaceDerived
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
function Get-RepetitionStatistics([object[]]$Values) {
    $numbers=@(foreach($value in $Values){
        if($null -eq $value){continue}
        if($value -isnot [ValueType] -or -not [double]::IsFinite([double]$value)){throw 'Expected finite numeric observations or null.'}
        [double]$value
    })
    if($numbers.Count -eq 0){return @{n=0;mean=$null;minimum=$null;maximum=$null}}
    $stats=$numbers|Measure-Object -Average -Minimum -Maximum
    return @{n=$numbers.Count;mean=$stats.Average;minimum=$stats.Minimum;maximum=$stats.Maximum}
}
function Get-RepetitionInputFingerprint([byte[]]$Bytes,[bool]$Raw) {
    $observed=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes))
    if($Raw){return @{sha256=$observed;sha256_basis='original-bytes'}}
    $text=[Text.Encoding]::UTF8.GetString($Bytes).TrimStart([char]0xFEFF).Replace("`r`n","`n").Replace("`r","`n")
    $canonical=[Text.UTF8Encoding]::new($false).GetBytes($text)
    return @{sha256=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($canonical));
        observed_file_sha256=$observed;sha256_basis='utf8-lf-without-bom'}
}
function Select-RepetitionSessions($Schedule) {
    $sessions=@($Schedule.sessions|Where-Object {$_['analysis_group'] -ceq 'three-run-repeatability'})
    if($sessions.Count -ne 6 -or @($sessions.run_id|Select-Object -Unique).Count -ne 6){throw 'Expected six distinct numbered attempts.'}
    foreach($profile in @('Q2-4096','Q3-4096')){
        $cell=@($sessions|Where-Object {$_['profile'] -ceq $profile})
        if($cell.Count -ne 3 -or (@($cell.repeat_index|Sort-Object)-join ',') -cne '1,2,3'){throw 'Each profile must have repetitions 1, 2 and 3.'}
    }
    return $sessions
}
function Number-OrNull($Object,[string]$Key,[double]$Divisor=1) {
    if(-not $Object.Contains($Key) -or $null -eq $Object[$Key]){return $null}
    return [double]$Object[$Key]/$Divisor
}
$RepositoryRoot=[IO.Path]::GetFullPath($RepositoryRoot)
if(-not $OutputDirectory){$OutputDirectory=Join-Path $RepositoryRoot 'experiments/processed-results/8gb-windows-laptop/native-4k-repetition-comparison'}
$OutputDirectory=[IO.Path]::GetFullPath($OutputDirectory)
$rawRoot=[IO.Path]::GetFullPath((Join-Path $RepositoryRoot 'experiments/raw-results'))
if($OutputDirectory -ieq $rawRoot -or $OutputDirectory.StartsWith($rawRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){
    throw 'Derived output must not be written inside raw results.'
}
if((Test-Path -LiteralPath $OutputDirectory) -and -not $ReplaceDerived){throw 'Derived destination exists; use a new destination or -ReplaceDerived.'}
$sources=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
function Register-Input([string]$Relative) {
    $path=Join-Path $RepositoryRoot $Relative
    $fingerprint=Get-RepetitionInputFingerprint ([IO.File]::ReadAllBytes($path)) ($Relative.StartsWith('experiments/raw-results/',[StringComparison]::Ordinal))
    $fingerprint.path=$Relative;$sources[$Relative]=$fingerprint
}
function Read-Input([string]$Relative) {
    $path=Join-Path $RepositoryRoot $Relative
    Register-Input $Relative
    return Get-Content -LiteralPath $path -Raw|ConvertFrom-Json -AsHashtable
}
$verified=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
function Assert-OriginalChecksums([string]$RelativeRoot) {
    if(-not $verified.Add($RelativeRoot)){return}
    $root=[IO.Path]::GetFullPath((Join-Path $RepositoryRoot $RelativeRoot))
    $list=Join-Path $root 'SHA256SUMS.txt'
    Register-Input "$RelativeRoot/SHA256SUMS.txt"
    foreach($line in Get-Content -LiteralPath $list){
        if($line -notmatch '^([a-fA-F0-9]{64})  (.+)$'){throw 'Malformed raw checksum list.'}
        $expected=$Matches[1];$relative=$Matches[2]
        $path=[IO.Path]::GetFullPath((Join-Path $root $relative))
        if(-not $path.StartsWith($root+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Raw checksum path escapes its run.'}
        $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        if($hash -ine $expected){throw "Original checksum mismatch: $relative"}
        $sources["$RelativeRoot/$relative"]=@{path="$RelativeRoot/$relative";sha256=$hash;sha256_basis='original-bytes'}
    }
}
$diagnostic='experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1'
if((Get-FileHash (Join-Path $RepositoryRoot $diagnostic)).Hash -cne 'E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE'){throw 'Frozen allocation parser source changed.'}
Register-Input $diagnostic
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $RepositoryRoot $diagnostic),[ref]$tokens,[ref]$errors)
$parser=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq 'Read-NativeAllocations')
if($errors.Count -or $parser.Count -ne 1){throw 'Could not load the frozen allocation parser without executing the diagnostic.'}
Invoke-Expression $parser[0].Extent.Text
$schedule=Read-Input 'experiments/protocols/8gb-windows-laptop/native-4k-repetition-schedule.json'
$protocol='experiments/protocols/8gb-windows-laptop/native-4k-repetitions.md'
Register-Input $protocol
$selected=@(Select-RepetitionSessions $schedule)
function Read-Run([string]$RunId,[string]$Profile,[string]$Group) {
    $relative="experiments/raw-results/8gb-windows-laptop/$RunId"
    Assert-OriginalChecksums $relative
    $summary=Read-Input "$relative/$Profile/summary.json"
    $envRecord=Read-Input "$relative/environment.json"
    $short=@{};$long=@{}
    foreach($kind in @('short','long')){
        if(Test-Path -LiteralPath (Join-Path $RepositoryRoot "$relative/$Profile/$kind-timings.json")){
            $value=Read-Input "$relative/$Profile/$kind-timings.json"
            if($kind -eq 'short'){$short=$value}else{$long=$value}
        }
    }
    $samplePath=Join-Path $RepositoryRoot "$relative/$Profile/samples.jsonl"
    $samples=@(Get-Content -LiteralPath $samplePath|ForEach-Object {ConvertFrom-Json -InputObject $_ -AsHashtable})
    $gaps=@(for($i=1;$i -lt $samples.Count;$i++){[double]$samples[$i].elapsedSeconds-[double]$samples[$i-1].elapsedSeconds})
    if(@($gaps|Where-Object {$_ -lt 0}).Count){throw 'Monotonic sample clock moved backwards.'}
    $lines=@(foreach($name in @('stdout.log','stderr.log')){Get-Content -LiteralPath (Join-Path $RepositoryRoot "$relative/$Profile/$name")})
    $buffers=Read-NativeAllocations $lines
    if($buffers.allocationCaptureStatus -cne 'reported-components-extracted'){throw "Incomplete named allocations: $RunId / $Profile"}
    $metrics=[ordered]@{}
    foreach($key in $buffers.values.Keys){$metrics[$key]=$buffers.values[$key]}
    $metrics.healthReadySeconds=$summary.loadReadySeconds
    foreach($kind in @('short','long')){
        $request=if($kind -eq 'short'){$short}else{$long}
        $timings=if($request.ContainsKey('timings')){$request.timings}else{@{}}
        $metrics["${kind}WallSeconds"]=Number-OrNull $request 'requestWallSeconds'
        $metrics["${kind}PrefillSeconds"]=Number-OrNull $timings 'prompt_ms' 1000
        $metrics["${kind}GenerationSeconds"]=Number-OrNull $timings 'predicted_ms' 1000
        $metrics["${kind}PrefillTokensPerSecond"]=Number-OrNull $timings 'prompt_per_second'
        $metrics["${kind}GenerationTokensPerSecond"]=Number-OrNull $timings 'predicted_per_second'
    }
    foreach($phase in @('Load','Short','Long')){
        $metrics["after${phase}WorkingSetMiB"]=Number-OrNull $summary "after${phase}WorkingSetBytes" 1MB
        $metrics["after${phase}PrivateMiB"]=Number-OrNull $summary "after${phase}PrivateBytes" 1MB
    }
    $metrics.peakWorkingSetMiB=(@($samples|ForEach-Object {if($_.ContainsKey('workingSetBytes')){$_.workingSetBytes}})|Measure-Object -Maximum).Maximum/1MB
    $metrics.peakPrivateMiB=(@($samples|ForEach-Object {if($_.ContainsKey('privateBytes')){$_.privateBytes}})|Measure-Object -Maximum).Maximum/1MB
    $metrics.minimumAvailableGiB=($samples.availableBytes|Measure-Object -Minimum).Minimum/1GB
    $metrics.availableBeforeGiB=Number-OrNull $summary 'availableBeforeBytes' 1GB
    $metrics.samplerPeakWorkingSetMiB=($samples.observerWorkingSetBytes|Measure-Object -Maximum).Maximum/1MB
    $metrics.samplerPeakPrivateMiB=($samples.observerPrivateBytes|Measure-Object -Maximum).Maximum/1MB
    $metrics.samplerCpuWindowSeconds=[double]$samples[-1].observerCpuSeconds-[double]$samples[0].observerCpuSeconds
    $metrics.sampleCount=$samples.Count
    $metrics.maximumSamplingGapSeconds=($gaps|Measure-Object -Maximum).Maximum
    $metrics.meanSamplingGapSeconds=($gaps|Measure-Object -Average).Average
    $metrics.freeStorageGiB=Number-OrNull $envRecord.disk 'Free' 1GB
    $metrics.bootToNativeSeconds=([DateTimeOffset]$envRecord.startedUtc-[DateTimeOffset]$envRecord.os.LastBootUpTime).TotalSeconds
    foreach($phase in @('load','short_prompt','long_prompt')){
        $items=@($samples|Where-Object {$_['phase'] -ceq $phase})
        if(-not $items.Count){$metrics["${phase}PeakWorkingSetMiB"]=$null;$metrics["${phase}PeakPrivateMiB"]=$null;$metrics["${phase}MinimumAvailableGiB"]=$null;continue}
        $metrics["${phase}PeakWorkingSetMiB"]=($items.workingSetBytes|Measure-Object -Maximum).Maximum/1MB
        $metrics["${phase}PeakPrivateMiB"]=($items.privateBytes|Measure-Object -Maximum).Maximum/1MB
        $metrics["${phase}MinimumAvailableGiB"]=($items.availableBytes|Measure-Object -Minimum).Minimum/1GB
    }
    $conditions=@{source_environment="$relative/environment.json";started_utc=$envRecord.startedUtc;
        last_boot_utc=$envRecord.os.LastBootUpTime;windows_build=$envRecord.os.BuildNumber;
        available_before_bytes=$summary.availableBeforeBytes;free_storage_bytes=$envRecord.disk.Free;
        cache_condition='Not verified cold; normal engine warmup enabled'}
    return @{run_id=$RunId;profile=$Profile;group=$Group;metrics=$metrics;summary=$summary;short=$short;long=$long;environment=$conditions;repack_status=$buffers.componentStatus.repackMiB}
}
$runs=@(foreach($session in $selected){
    $manifest=Read-Input $session.manifest_path
    if($manifest.status -cne 'completed-repeatability-session' -or $manifest.run_id -cne $session.run_id -or $manifest.repeat_index -ne $session.repeat_index){throw 'A numbered attempt is not completed or differs from the schedule; report it before pooling.'}
    $run=Read-Run $session.run_id $session.profile 'numbered-repetition'
    if($run.summary.outcome -cne 'completed' -or $run.summary.longDecodeCoverageStatus -cne 'met' -or $run.short.tokensEvaluated -ne 11 -or $run.long.tokensEvaluated -ne 3274){throw 'A numbered attempt does not meet the comparison gates.'}
    $run.repeat_index=$session.repeat_index
    $guard=Read-Input "experiments/raw-results/8gb-windows-laptop/$($session.run_id)/power-guard.json"
    if(-not $guard.released -or $guard.acLineStatus -ne 1 -or $guard.bootToStartSeconds -lt 180){throw 'Power/restart conditions need review.'}
    if($guard.runnerSha256 -cne $manifest.tool.sha256 -or $guard.wrapperSha256 -cne $manifest.tool.launcher.sha256){throw 'Recorded tool identity differs from the manifest.'}
    $planned="experiments/raw-results/8gb-windows-laptop/$($session.run_id)/provenance/planned-run-manifest.json"
    if((Get-FileHash (Join-Path $RepositoryRoot $planned)).Hash -cne $guard.manifestSha256){throw 'Executed planned-manifest identity differs from the guard record.'}
    $run.boot_utc=([DateTimeOffset]$guard.lastBootUtc).ToString('o')
    $run
})
if(@($runs.boot_utc|Select-Object -Unique).Count -ne 6){throw 'Numbered repetitions must use six distinct boots.'}
$references=@(
    (Read-Run 'NATIVE-8GB-ALLOC-STARTUP-003' 'Q2-4096' 'startup-003'),
    (Read-Run 'NATIVE-8GB-ALLOC-STARTUP-003' 'Q3-4096' 'startup-003'),
    (Read-Run 'NATIVE-8GB-REQUEST-Q2-4K-006' 'Q2-4096' 'request-006'),
    (Read-Run 'NATIVE-8GB-REQUEST-Q3-4K-008' 'Q3-4096' 'request-008'),
    (Read-Run 'NATIVE-8GB-REQUEST-Q3-4K-FIRST-011' 'Q3-4096' 'first-use-011')
)
$rows=@(foreach($profile in @('Q2-4096','Q3-4096')){
    $cell=@($runs|Where-Object {$_['profile'] -ceq $profile})
    foreach($key in $cell[0].metrics.Keys){
        $stats=Get-RepetitionStatistics @($cell|ForEach-Object {$_['metrics'][$key]})
        $row=[ordered]@{profile=$profile;metric=$key;attempts=3;n=$stats.n;mean=$stats.mean;minimum=$stats.minimum;maximum=$stats.maximum}
        foreach($group in @('startup-003','request-006','request-008','first-use-011')){
            $ref=@($references|Where-Object {$_['profile'] -ceq $profile -and $_['group'] -ceq $group})
            $row[$group]=if($ref.Count){$ref[0].metrics[$key]}else{$null}
        }
        [pscustomobject]$row
    }
})
function Format-Value($Value) {if($null -eq $Value){return 'not reported'};return ([double]$Value).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
function Format-Cell($Row) {if($Row.n -eq 0){return 'not reported (n=0)'};return "$(Format-Value $Row.mean) [$(Format-Value $Row.minimum)–$(Format-Value $Row.maximum)]"}
$md=[Collections.Generic.List[string]]::new()
$md.Add('# Native 4K repetition comparison')
$md.Add('')
$md.Add('On 13 December 2026, all six numbered attempts completed: Q2 sessions 012/014/016 and Q3 sessions 013/015/017. Each used a distinct Windows Restart, AC power, the same pinned CPU engine/settings and fixed workload. Three attempts per model met the comparison gates; none was excluded. Session 011 and historical observations are separate reference columns, never pooled.')
$md.Add('')
$md.Add('Cells show mean [minimum–maximum], n=3 unless stated. Each run has equal weight. Peaks are sampled peaks, and the RAM row aggregates each run''s minimum, not the whole-system RAM required by a model. All original checksum lists were verified before calculation.')
$md.Add('')
$md.Add('Provenance uses original-byte hashes for raw evidence. Source and manifest hashes use UTF-8 with LF line endings and no BOM, with the observed local file hash retained separately, so Git checkouts remain comparable.')
foreach($section in @(
    @{title='Named allocations (MiB)';keys=@('weightsMiB','repackMiB','kvMiB','recurrentMiB','computeMiB','outputMiB')},
    @{title='Readiness and request timing';keys=@('healthReadySeconds','shortWallSeconds','longWallSeconds','longPrefillSeconds','longGenerationSeconds','longPrefillTokensPerSecond','longGenerationTokensPerSecond')},
    @{title='Process memory and sampling';keys=@('afterLoadWorkingSetMiB','afterLoadPrivateMiB','afterLongWorkingSetMiB','afterLongPrivateMiB','peakWorkingSetMiB','peakPrivateMiB','minimumAvailableGiB','availableBeforeGiB','samplerPeakWorkingSetMiB','maximumSamplingGapSeconds')}
)){
    $md.Add('');$md.Add('## '+$section.title);$md.Add('')
    $md.Add('| Metric | Q2 repetitions | Q3 repetitions | Q2 / 006 | Q3 / 008 | Q3 / 011 |')
    $md.Add('| --- | ---: | ---: | ---: | ---: | ---: |')
    foreach($key in $section.keys){
        $q2=@($rows|Where-Object {$_.profile -ceq 'Q2-4096' -and $_.metric -ceq $key})[0]
        $q3=@($rows|Where-Object {$_.profile -ceq 'Q3-4096' -and $_.metric -ceq $key})[0]
        $md.Add("| $key | $(Format-Cell $q2) | $(Format-Cell $q3) | $(Format-Value $q2.'request-006') | $(Format-Value $q3.'request-008') | $(Format-Value $q3.'first-use-011') |")
    }
}
$md.Add('');$md.Add('## What these observations support');$md.Add('')
$md.Add('The named allocation sizes reproduced at log precision across all three repetitions for each model. Q2 did not report REPACK in any repetition; missing reports remain null, not measured zero. Request timings varied despite the fixed workload. Both models processed 3,274 long-input tokens in each run; Q2 generated 128 tokens to its cap, while Q3 ended at EOS after 122. Short outputs were 128 and 82 respectively. No response was flagged truncated.')
$md.Add('')
$md.Add('This is initial native-engine repeatability evidence on this device. It does not establish a minimum-RAM admission threshold, long-term reliability, output quality or browser usability. Startup and whole-request phase samples do not isolate prefill versus decode memory. Working set/private bytes overlap and must not be added. Normal engine warmup remained enabled; file cache was not verified cold. Boot-to-start times and starting RAM differ. Earlier observations did not use the revised awake wrapper, and session 003 was startup-only; their readiness and memory values have different conditions. Readiness means the health endpoint responded, not full physical model residency or time to first visible text.')
$md.Add('');$md.Add('## Reproduction and detailed data');$md.Add('')
$md.Add('Run `experiments/scripts/8gb-windows-laptop/New-NativeRepetitionComparison.ps1` from the repository. Existing derived outputs require `-ReplaceDerived`; raw files are only read. `metrics.csv` and `statistics.json` include all timing, allocation, phase-peak, sampling, CPU-footprint and condition metrics, including separate startup-003 values. `runs.json` retains per-run metrics, token counts, stop reasons and source identities. `provenance.json` identifies the raw/manifest inputs and generator hash. No inference is started.')
[IO.Directory]::CreateDirectory($OutputDirectory)|Out-Null
$rows|Export-Csv -LiteralPath (Join-Path $OutputDirectory 'metrics.csv') -NoTypeInformation -Encoding utf8
$jsonOptions=@{Depth=15}
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'statistics.json'),(@{attempts_per_profile=3;numeric_n_is_per_metric=$true;reference_runs_excluded=$true;statistics=$rows}|ConvertTo-Json @jsonOptions)+"`n",[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'runs.json'),(@{repetitions=$runs;references=$references}|ConvertTo-Json @jsonOptions)+"`n",[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'provenance.json'),(@{generator_path='experiments/scripts/8gb-windows-laptop/New-NativeRepetitionComparison.ps1';generator_sha256=(Get-FileHash $PSCommandPath).Hash;inputs=@($sources.Values|Sort-Object path)}|ConvertTo-Json @jsonOptions)+"`n",[Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllLines((Join-Path $OutputDirectory 'README.md'),$md,[Text.UTF8Encoding]::new($false))
"Wrote derived comparison for six numbered runs with five separate reference observations. Verified $($verified.Count) original run folders; no inference started."
