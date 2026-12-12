#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$RepositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..')),
    [string]$OutputDirectory,
    [switch]$ReplaceDerived
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
function Read-One([string]$Text,[string]$Pattern) {
    $found=[regex]::Matches($Text,$Pattern,[Text.RegularExpressions.RegexOptions]::Singleline)
    if($found.Count -ne 1){throw "Missing or ambiguous source contract: $Pattern"}
    return $found[0].Groups[1].Value
}
function Get-InputFingerprint([byte[]]$Bytes,[bool]$PreserveBytes) {
    $algorithm=[Security.Cryptography.SHA256]::Create()
    try{
        $observed=[BitConverter]::ToString($algorithm.ComputeHash($Bytes)).Replace('-','')
        if($PreserveBytes){$canonical=$observed}
        else{
            $text=[Text.Encoding]::UTF8.GetString($Bytes).Replace("`r`n","`n").Replace("`r","`n")
            $canonical=[BitConverter]::ToString($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))).Replace('-','')
        }
        return [ordered]@{
            sha256=$canonical
            sha256_basis=$(if($PreserveBytes){'original-bytes'}else{'utf8-lf-normalized'})
            observed_file_sha256=$observed
        }
    }finally{$algorithm.Dispose()}
}
function Get-SourcePolicy([string]$Root) {
    $core=Join-Path $Root 'shared/GraniteEdgeAI.ModelHardwareCompatibility.Core'
    $text=Get-Content (Join-Path $core 'Application/Estimation/EstimatorPolicy.cs') -Raw
    $safety=Get-Content (Join-Path $core 'Application/FitAssessment/SafetyPolicy.cs') -Raw
    $v2=Read-One $safety 'internal static SafetyPolicy ProportionalV2\(\)\s*=>\s*new\((.*?)\);'
    $engine=Get-Content (Join-Path $core 'Application/Presentation/CompatibilityEngine.cs') -Raw
    if(-not $engine.Contains('EstimatorPolicy.ProvisionalV1()') -or -not $engine.Contains('SafetyPolicy.ProportionalV2()')){throw 'Active policy selection needs review.'}
    return @{
        alignment=[long](Read-One $text 'AllocationAlignment:\s*(\d+)')
        weightFraction=[decimal]::Parse((Read-One $text 'WeightOverheadFraction:\s*([0-9.]+)m'),[Globalization.CultureInfo]::InvariantCulture)
        computeFloor=[long](Read-One $text 'ComputeBufferFloor:\s*ByteCount.FromBytes\((\d+) \* Mebibyte\)')*1MB
        computePerToken=[long](Read-One $text 'ComputeBufferBytesPerContextToken:\s*(\d+) \* 1024')*1024
        backend=[long](Read-One $text 'CpuBackendAllocation:\s*ByteCount.FromBytes\((\d+) \* Mebibyte\)')*1MB
        application=[long](Read-One $text 'ApplicationOverhead:\s*ByteCount.FromBytes\((\d+) \* Mebibyte\)')*1MB
        marginFloor=[long](1GB/[long](Read-One $v2 'CalibrationMarginFloor:\s*ByteCount.FromBytes\(Gibibyte / (\d+)\)'))
        marginFraction=[decimal]::Parse((Read-One $v2 'CalibrationMarginFraction:\s*([0-9.]+)m'),[Globalization.CultureInfo]::InvariantCulture)
        reserveFloor=[long](1GB/[long](Read-One $v2 'AvailableMemoryReserveFloor:\s*ByteCount.FromBytes\(Gibibyte / (\d+)\)'))
        reserveNumerator=[long](Read-One $v2 'AvailableMemoryReserveNumerator:\s*(\d+)')
        reserveDenominator=[long](Read-One $v2 'AvailableMemoryReserveDenominator:\s*(\d+)')
    }
}
function Get-CurrentAppReconstruction([long]$FileBytes,[int]$Context,$Policy,$Facts) {
    $payload=$FileBytes+[long][math]::Ceiling([decimal]$FileBytes*$Policy.weightFraction)
    $weights=[long]([math]::Ceiling([decimal]$payload/$Policy.alignment)*$Policy.alignment)
    $kv=[long]$Facts.layers*$Context*$Facts.kvHeads*($Facts.headK+$Facts.headV)*2
    $compute=[long][math]::Max($Policy.computeFloor,[long]$Context*$Policy.computePerToken)
    $peak=$weights+$kv+$compute+$Policy.backend+$Policy.application
    $margin=[long][math]::Max($Policy.marginFloor,[long][math]::Ceiling([decimal]$peak*$Policy.marginFraction))
    $required=$peak+$margin
    $boundary=$required+$Policy.reserveFloor
    if($Policy.reserveNumerator -gt 0 -and [decimal]$boundary*$Policy.reserveNumerator/$Policy.reserveDenominator -gt $Policy.reserveFloor){$boundary=$null}
    return @{weights=$weights;kv=$kv;compute=$compute;backend=$Policy.backend;application=$Policy.application;peak=$peak;margin=$margin;required=$required;floorCaseAvailableBoundary=$boundary}
}
function Get-HybridCalculation([int]$Context,$Facts) {
    $kv=[long]$Facts.attentionLayers*$Context*$Facts.kvHeads*($Facts.headK+$Facts.headV)*2
    $r=[long]$Facts.recurrentLayers*($Facts.conv-1)*($Facts.inner+2*$Facts.groups*$Facts.state)*4
    $s=[long]$Facts.recurrentLayers*$Facts.state*$Facts.inner*4
    return @{kv=$kv;recurrentR=$r;recurrentS=$s;recurrent=$r+$s}
}
function Get-RecordedStructure([string]$Text) {
    $heads=@((Read-One $Text 'print_info:\s+n_head_kv\s*=\s*\[([^\]]+)\]') -split ','|ForEach-Object {[int]$_.Trim()})
    $nonzero=@($heads|Where-Object {$_ -gt 0}|Select-Object -Unique)
    if($nonzero.Count -ne 1){throw 'This comparison needs one common KV-head count across attention layers.'}
    $facts=@{
        layers=[int](Read-One $Text 'print_info:\s+n_layer\s*=\s*(\d+)')
        attentionLayers=@($heads|Where-Object {$_ -gt 0}).Count
        kvHeads=$nonzero[0]
        headK=[int](Read-One $Text 'print_info:\s+n_embd_head_k\s*=\s*(\d+)')
        headV=[int](Read-One $Text 'print_info:\s+n_embd_head_v\s*=\s*(\d+)')
        conv=[int](Read-One $Text 'print_info:\s+ssm_d_conv\s*=\s*(\d+)')
        inner=[int](Read-One $Text 'print_info:\s+ssm_d_inner\s*=\s*(\d+)')
        state=[int](Read-One $Text 'print_info:\s+ssm_d_state\s*=\s*(\d+)')
        groups=[int](Read-One $Text 'print_info:\s+ssm_n_group\s*=\s*(\d+)')
    }
    if($heads.Count -ne $facts.layers -or $Text -notmatch 'R \(f32\)' -or $Text -notmatch 'S \(f32\)' -or $Text -notmatch '1 cells,\s*40 layers,\s*1 seqs\s*0 rs_seq'){throw 'Recorded single-cell F32 recurrent layout needs review.'}
    $facts.recurrentLayers=$facts.layers-$facts.attentionLayers
    return $facts
}
$RepositoryRoot=[IO.Path]::GetFullPath($RepositoryRoot)
if(-not $OutputDirectory){$OutputDirectory=Join-Path $RepositoryRoot 'experiments/processed-results/8gb-windows-laptop/native-estimator-comparison'}
$OutputDirectory=[IO.Path]::GetFullPath($OutputDirectory)
$names=@('components.csv','profiles.json','provenance.json','README.md')
foreach($name in $names){if((Test-Path -LiteralPath (Join-Path $OutputDirectory $name)) -and -not $ReplaceDerived){throw 'Derived outputs exist; use ReplaceDerived after review or choose another output directory.'}}
$policy=Get-SourcePolicy $RepositoryRoot
$inputs=[Collections.Generic.List[object]]::new()
function Read-Input([string]$Relative) {
    $path=Join-Path $RepositoryRoot $Relative
    if(-not(Test-Path -LiteralPath $path)){throw "Missing comparison source: $Relative"}
    $fingerprint=Get-InputFingerprint ([IO.File]::ReadAllBytes($path)) ($Relative.StartsWith('experiments/raw-results/'))
    $fingerprint.path=$Relative
    $inputs.Add([pscustomobject]$fingerprint)
    return Get-Content -LiteralPath $path -Raw
}
$toolRelative='experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1'
$toolText=Read-Input $toolRelative
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($toolText,[ref]$tokens,[ref]$errors)
$helper=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq 'Read-NativeAllocations')
if($errors.Count -or $helper.Count -ne 1){throw 'Native parser helper not established.'}
Invoke-Expression $helper[0].Extent.Text
$components=[Collections.Generic.List[object]]::new();$profiles=[Collections.Generic.List[object]]::new()
foreach($model in @('Q2','Q3')) {
    $referenceId=if($model -eq 'Q2'){'NATIVE-8GB-REQUEST-PILOT-005'}else{'NATIVE-8GB-REQUEST-Q3-2K-007'}
    $manifest=Read-Input "experiments/manifests/8gb-windows-laptop/runs/$referenceId.run-manifest.json"|ConvertFrom-Json
    $referenceLog=Read-Input "experiments/raw-results/8gb-windows-laptop/$referenceId/$model-2048/stderr.log"
    $facts=Get-RecordedStructure $referenceLog
    foreach($ctx in @(2048,4096,8192)) {
        $profile="$model-$ctx";$summary=$null;$allocation=$null;$selected=$null;$measurementMode='not-run'
        $id=if($ctx -eq 2048){$referenceId}elseif($ctx -eq 4096){if($model -eq 'Q2'){'NATIVE-8GB-REQUEST-Q2-4K-006'}else{'NATIVE-8GB-REQUEST-Q3-4K-008'}}else{'NATIVE-8GB-REQUEST-8K-TREND-010'}
        $candidates=@("experiments/raw-results/8gb-windows-laptop/$id/$profile")
        if($ctx -eq 8192){$candidates+= "experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-8K-TREND-009/$profile"}
        foreach($candidate in $candidates){if(Test-Path -LiteralPath (Join-Path $RepositoryRoot ($candidate+'/summary.json'))){$selected=$candidate;break}}
        if($selected){
            $summary=Read-Input ($selected+'/summary.json')|ConvertFrom-Json
            $sessionPath=$selected.Substring(0,$selected.LastIndexOf('/'))
            $recordedEnvironment=Read-Input ($sessionPath+'/environment.json')|ConvertFrom-Json
            $measurementMode=$recordedEnvironment.mode
            $log=Read-Input ($selected+'/stderr.log')
            $allocation=Read-NativeAllocations @($log -split '\r?\n')
            if($summary.profile -ne $profile){throw 'Profile identity differs from evidence path.'}
        }
        $app=Get-CurrentAppReconstruction $manifest.model.bytes $ctx $policy $facts
        $hybrid=Get-HybridCalculation $ctx $facts
        $definitions=@(
            @('Imported weight allowance',$app.weights,$app.weights,'Unchanged file-length plus 3% aligned proxy; not a tensor-level prediction','weightsMiB'),
            @('Attention KV',$app.kv,$hybrid.kv,'Calculated from attention-layer structure and F16 K/V','kvMiB'),
            @('Base recurrent state',$null,$hybrid.recurrent,'Calculated F32 R/S tensors for 36 recurrent layers and one state cell','recurrentMiB'),
            @('Compute',$app.compute,[long]((4.5+33.0*$ctx/2048)*1MB),'Empirical 2K/4K fit; 8K extrapolation declared before startup session 009','computeMiB'),
            @('CPU_REPACK',$null,$null,'No independent predictor established; measure backend-specific repacking','repackMiB'),
            @('Output buffer',$null,$null,'No independent predictor established; retain measured buffer separately','outputMiB'),
            @('CPU backend allowance',$app.backend,$null,'Policy allowance; not a separately reported native buffer',$null),
            @('Application allowance',$app.application,$null,'App policy allowance; standalone engine run excludes UI/workers',$null),
            @('Prediction margin',$app.margin,$null,'Admission policy, not an allocated buffer',$null)
        )
        foreach($d in $definitions){
            $measured=$null;$status='outside-native-component-scope'
            if($d[4]){
                $status='not-run'
                if($allocation){$measured=$allocation.values[$d[4]];$status=$allocation.componentStatus[$d[4]]}
            }
            $components.Add([pscustomobject][ordered]@{profile=$profile;component=$d[0];app_estimate_bytes=$d[1];hybrid_prediction_bytes=$d[2];prediction_basis=$d[3];native_reported_mib=$measured;native_status=$status;evidence_directory=$selected})
        }
        $profiles.Add([ordered]@{
            profile=$profile;model_sha256=$manifest.model.sha256;file_bytes=$manifest.model.bytes
            recorded_structure=$facts;app_source_reconstruction=$app;hybrid_structural_calculation=$hybrid
            hybrid_total_status='Not established: backend-specific allocations and full-app scope require further modelling'
            native_outcome=$(if($summary){$summary.outcome}else{'not-run'})
            native_measurement_mode=$measurementMode;native_evidence_directory=$selected
            after_load_working_set_bytes=$(if($summary){$summary.afterLoadWorkingSetBytes}else{$null})
            after_load_private_bytes=$(if($summary){$summary.afterLoadPrivateBytes}else{$null})
            after_long_working_set_bytes=$(if($summary){$summary.afterLongWorkingSetBytes}else{$null})
            after_long_private_bytes=$(if($summary){$summary.afterLongPrivateBytes}else{$null})
        })
    }
}
$sourcePaths=@('Application/Estimation/EstimatorPolicy.cs','Application/FitAssessment/SafetyPolicy.cs','Application/Presentation/CompatibilityEngine.cs','Application/FitAssessment/FitPolicy.cs','Routes/Gguf/GgufWeightEstimator.cs','Routes/Gguf/GgufKvCacheEstimator.cs','Routes/Gguf/GgufKvCacheBlockSpec.cs','Routes/Gguf/GgufResourceEstimator.cs','Application/Estimation/ResourcePhaseComposer.cs','Domain/ByteCount.cs')
foreach($sourcePath in $sourcePaths){$null=Read-Input ('shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/'+$sourcePath)}
[IO.Directory]::CreateDirectory($OutputDirectory)|Out-Null
$components|Export-Csv -LiteralPath (Join-Path $OutputDirectory 'components.csv') -NoTypeInformation -Encoding utf8
foreach($pair in @(@('profiles.json',$profiles.ToArray()),@('provenance.json',@{generated_utc=[DateTimeOffset]::UtcNow.ToString('o');script_sha256=(Get-FileHash -LiteralPath $PSCommandPath).Hash;policy=$policy;inputs=@($inputs|Sort-Object path -Unique);native_source_commit='519f0c594a8e31467d2e2f2cf17054c9e7e11536';interpretation='Offline source-derived reconstruction, not an execution of the app estimator or a validated admission replacement'}))){
    [IO.File]::WriteAllText((Join-Path $OutputDirectory $pair[0]),(ConvertTo-Json -InputObject $pair[1] -Depth 14)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
}
$lines=[Collections.Generic.List[string]]::new()
$lines.Add('# App estimate, hybrid calculation and native allocation')
$lines.Add('')
$lines.Add('Generated offline from the C# policy constants, recorded model structure and preserved native logs. This is a component audit, not a replacement admission policy. App source paths and all input hashes are in provenance.json.')
$lines.Add('')
$lines.Add('Provenance hashes preserve original bytes for raw evidence. Source/manifest hashes normalize UTF-8 line endings to LF so Windows and Git checkouts agree; observed_file_sha256 also retains the local file hash. The sha256_basis field makes that distinction explicit.')
$lines.Add('')
$lines.Add('The 8K rows reconstruct a hypothetical use of the same policy at 8,192 tokens. They do not mean the app exposes or has validated that profile. Missing measurements remain not-run until reviewed raw results are exported.')
$lines.Add('')
$lines.Add('| Profile | Component | App estimate, MiB | Hybrid calculation, MiB | Native log, MiB | Status |')
$lines.Add('| --- | --- | ---: | ---: | ---: | --- |')
foreach($row in $components){
    $a=if($null -eq $row.app_estimate_bytes){'not modelled separately'}else{([double]$row.app_estimate_bytes/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
    $h=if($null -eq $row.hybrid_prediction_bytes){'not established'}else{([double]$row.hybrid_prediction_bytes/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
    $n=if($null -eq $row.native_reported_mib){'—'}else{([double]$row.native_reported_mib).ToString('F2',[Globalization.CultureInfo]::InvariantCulture)}
    $lines.Add("| $($row.profile) | $($row.component) | $a | $h | $n | $($row.native_status) |")
}
$lines.Add('')
$lines.Add('| Profile | App requirement including margin, MiB | Floor-case free-RAM boundary, MiB | Native after-load working set, MiB | Native after-load private bytes, MiB | Native outcome | Measurement mode |')
$lines.Add('| --- | ---: | ---: | ---: | ---: | --- | --- |')
foreach($p in $profiles){
    $required=([double]$p.app_source_reconstruction.required/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)
    $boundary=if($null -eq $p.app_source_reconstruction.floorCaseAvailableBoundary){'outside floor case'}else{([double]$p.app_source_reconstruction.floorCaseAvailableBoundary/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
    $ws=if($null -eq $p.after_load_working_set_bytes){'—'}else{([double]$p.after_load_working_set_bytes/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
    $private=if($null -eq $p.after_load_private_bytes){'—'}else{([double]$p.after_load_private_bytes/1MB).ToString('F3',[Globalization.CultureInfo]::InvariantCulture)}
    $lines.Add("| $($p.profile) | $required | $boundary | $ws | $private | $($p.native_outcome) | $($p.native_measurement_mode) |")
}
$lines.Add('')
$lines.Add('The compute column uses a fit to the existing 2K/4K measurements (4.5 + 33 × context/2048 MiB). It is not an independent prediction at those points. The 8K extrapolation was declared before startup session 009; available 8K logs test that prediction. Check measurement mode: startup completion does not establish request completion. REPACK and output are not silently assigned zero. The unchanged file-length weight proxy is provisional.')
$lines.Add('')
$lines.Add('Base recurrent calculation: 36 × (4−1) × (4096 + 2×1×128) × 4 bytes for R, plus 36×128×4096×4 bytes for S = 73.79296875 MiB. The pinned runtime allocates these separately from attention KV; extra request checkpoints are outside this base-state calculation.')
$lines.Add('')
$lines.Add('App totals in profiles.json reconstruct the imported CPU generation phase plus its policy margin. The floor-case available-memory boundary is mathematical, not measured minimum RAM. The separate available-memory reserve remains policy, not a native allocation. App allowances and native working/private bytes have different scopes and are not added together.')
$lines.Add('')
$lines.Add('Native implementation references: [hybrid filters](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-memory-hybrid.cpp), [state dimensions](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-hparams.cpp), [recurrent tensors](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-memory-recurrent.cpp).')
[IO.File]::WriteAllLines((Join-Path $OutputDirectory 'README.md'),$lines,[Text.UTF8Encoding]::new($false))
Write-Output "Comparison written to $OutputDirectory. No native process or model was started."
