#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$tool=Join-Path $root 'experiments/scripts/8gb-windows-laptop/Invoke-NativeRepackComparison.ps1'
$tokens=$null;$errors=$null;$tree=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
foreach($name in @('Get-RepackArguments','Assert-RepackManifest','Get-RepackReportStatus')){
    $helper=@($tree.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw 'Missing tested helper.'};Invoke-Expression $helper[0].Extent.Text
}
function Get-ContractHash($Manifest) {
    if ($Manifest.status -ceq 'completed') {
        return (Get-FileHash (Join-Path $root "$($Manifest.evidence.raw_path)/provenance/runner.ps1")).Hash
    }
    return (Get-FileHash $tool).Hash
}
function Reject([scriptblock]$Action){try{& $Action|Out-Null}catch{return};throw 'Expected rejection.'}
$capture=@('--host','127.0.0.1','--port','1234','--model','old.gguf','--ctx-size','4096','--threads','8','--batch-size','128','--cache-type-k','f16','--cache-type-v','f16','--fit','off')
$before=$capture -join '|'
$on=Get-RepackArguments $capture on 'C:\Models with spaces\Q3.gguf' 4321
$off=Get-RepackArguments $capture off 'C:\Models with spaces\Q3.gguf' 4321
if(($on[0..($on.Count-2)] -join '|') -cne ($off[0..($off.Count-2)] -join '|') -or $on[-1] -cne '--repack' -or $off[-1] -cne '--no-repack'){throw 'On/off commands differ beyond the REPACK flag.'}
if(($capture -join '|') -cne $before -or $on[5] -cne 'C:\Models with spaces\Q3.gguf' -or $on[3] -cne '4321'){throw 'Input mutated or argument boundaries lost.'}
Reject {Get-RepackArguments ($capture+@('--no-repack')) on 'a.gguf' 1234}
Reject {Get-RepackArguments @('--model') off 'a.gguf' 1234}
Reject {Get-RepackArguments $capture invalid 'a.gguf' 1234}
if((Get-RepackReportStatus on 352.12) -cne 'expected-buffer-reported' -or
   (Get-RepackReportStatus on $null) -cne 'unexpected-repack-report' -or
   (Get-RepackReportStatus off $null) -cne 'no-buffer-reported' -or
   (Get-RepackReportStatus off 0) -cne 'zero-buffer-reported' -or
   (Get-RepackReportStatus off 352.12) -cne 'unexpected-repack-report'){throw 'Missing and measured-zero REPACK evidence confused.'}
foreach($id in @('NATIVE-8GB-Q3-4K-REPACK-ON-020','NATIVE-8GB-Q3-4K-REPACK-OFF-021')){
    $m=Get-Content (Join-Path $root "experiments/manifests/8gb-windows-laptop/runs/$id.run-manifest.json") -Raw|ConvertFrom-Json -AsHashtable
    if($m.status -cnotin @('planned-not-run','completed')){throw 'Unexpected record status.'}
    # Completed evidence retains its pre-run input contract. Check that contract
    # without requiring the published record to pretend execution is pending.
    $hash=Get-ContractHash $m
    $m=$m.Clone();$m.status='planned-not-run'
    $mode=$m.repack_mode
    Assert-RepackManifest $m $id $mode $hash
    $copy=$m.Clone();$copy.repack_mode=if($mode -ceq 'on'){'off'}else{'on'}
    Reject {Assert-RepackManifest $copy $id $mode $hash}
    $copy=$m.Clone();$copy.long_deadline_seconds=360
    Reject {Assert-RepackManifest $copy $id $mode $hash}
    Reject {Assert-RepackManifest $m $id $mode ('0'*64)}
}
'PASS: syntax, one-flag-only comparison, quoted paths, no baseline mutation, malformed/duplicate overrides, source/mode/deadline manifests and null-versus-zero reporting. No inference.'
$schedule=Get-Content (Join-Path $root 'experiments/protocols/8gb-windows-laptop/native-repack-repetition-schedule.json') -Raw|ConvertFrom-Json -AsHashtable
if($schedule.pilot_pooled -ne $false -or $schedule.sessions.Count -ne 6 -or @($schedule.sessions.run_id|Select-Object -Unique).Count -ne 6){throw 'Pilot exclusion or six distinct repetition definitions missing.'}
if(($schedule.sessions.mode -join ',') -cne 'off,on,on,off,off,on'){throw 'Predefined pair ordering changed.'}
foreach($pair in 1..3){
    $members=@($schedule.sessions|Where-Object pair_index -eq $pair)
    if($members.Count -ne 2 -or @($members.mode|Select-Object -Unique).Count -ne 2 -or ($members.position_in_pair -join ',') -cne '1,2'){throw 'Pair must contain one on and one off definition.'}
    foreach($entry in $members){
        $m=Get-Content (Join-Path $root $entry.manifest_path) -Raw|ConvertFrom-Json -AsHashtable
        if($m.status -cnotin @('planned-not-run','completed') -or $m.analysis_group -cne 'three-fresh-pairs' -or $m.pair_index -ne $pair){throw 'Repetition status or analysis group differs.'}
        if($m.status -ceq 'planned-not-run' -and $m.ContainsKey('observations')){throw 'A prospective repetition contains observations.'}
        if($m.status -ceq 'completed' -and (-not $m.ContainsKey('observations') -or -not $m.ContainsKey('evidence'))){throw 'Completed repetition lacks observed evidence.'}
        $hash=Get-ContractHash $m
        $m=$m.Clone();$m.status='planned-not-run'
        Assert-RepackManifest $m $entry.run_id $entry.mode $hash
    }
}
'PASS: six repetition contracts, three on/off pairs, fixed ordering and pilot exclusion. No inference.'
