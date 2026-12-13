#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $IsWindows){throw 'These launcher checks require Windows.'}
$repository=Join-Path $PSScriptRoot '../../..'
$launcher=Join-Path $repository 'experiments/scripts/8gb-windows-laptop/Invoke-AwakeNativeMemoryStudy.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($launcher,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
foreach($name in @('Get-AwakeStudySettings','Assert-RepetitionManifest','Assert-RepetitionInputs','Assert-RepetitionBoot')){
    $function=@($ast.FindAll({param($node)$node -is [Management.Automation.Language.FunctionDefinitionAst]},$true) | Where-Object Name -eq $name)
    if($function.Count -ne 1){throw "Missing launcher helper: $name"}
    Invoke-Expression $function[0].Extent.Text
}
function Assert-Rejected([scriptblock]$Action,[string]$Pattern){
    try{& $Action | Out-Null}catch{if($_.Exception.Message -notmatch $Pattern){throw};return}
    throw "Expected rejection matching $Pattern"
}
if((Get-AwakeStudySettings @('Q2-4096','Q3-4096') 0).deadline -ne 360){throw '4K must use its established 360-second bound.'}
if((Get-AwakeStudySettings @('Q2-8192','Q3-8192') 0).deadline -ne 900){throw 'Historical 8K default changed.'}
if((Get-AwakeStudySettings @('Q3-4096') 400).deadline -ne 400){throw 'Explicit exploratory deadline was lost.'}
Assert-Rejected {Get-AwakeStudySettings @('Q3-4096','Q3-4096') 0} 'duplicates'
Assert-Rejected {Get-AwakeStudySettings @('Q3-4096','Q2-8192') 0} 'one context'
Assert-Rejected {Get-AwakeStudySettings @('Q2-2048') 0} 'Unsupported'
$boot=[DateTimeOffset]'2026-12-13T12:00:00Z'
Assert-RepetitionBoot $boot ($boot.AddMinutes(-1)) ($boot.AddSeconds(180)) @()
Assert-Rejected {Assert-RepetitionBoot $boot $boot ($boot.AddMinutes(4)) @()} 'Restart after'
Assert-Rejected {Assert-RepetitionBoot $boot ($boot.AddMinutes(-1)) ($boot.AddSeconds(179)) @()} 'three minutes'
Assert-Rejected {Assert-RepetitionBoot $boot ($boot.AddMinutes(-1)) ($boot.AddMinutes(4)) @('2026-12-13T13:00:00+01:00')} 'already has'

# Check the actual planned cohort, not fabricated model outcomes.
$planPath=Join-Path $repository 'experiments/protocols/8gb-windows-laptop/native-4k-repetition-schedule.json'
$plan=Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json -AsHashtable
if($plan.sessions.Count -ne 7 -or @($plan.sessions.run_id | Select-Object -Unique).Count -ne 7){throw 'Expected seven distinct planned sessions.'}
$pooled=@($plan.sessions | Where-Object {$_['analysis_group'] -eq 'three-run-repeatability'})
foreach($profile in @('Q2-4096','Q3-4096')){
    $cell=@($pooled | Where-Object {$_['profile'] -eq $profile})
    if($cell.Count -ne 3 -or (@($cell.repeat_index | Sort-Object) -join ',') -cne '1,2,3'){throw 'Each model must have three numbered repetitions.'}
}
$runnerHash=(Get-FileHash -LiteralPath (Join-Path $repository 'experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1')).Hash
$launcherHash=(Get-FileHash -LiteralPath $launcher).Hash
if($runnerHash -cne 'E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE'){throw 'The executed native diagnostic changed.'}
foreach($session in $plan.sessions){
    $manifest=Get-Content -LiteralPath (Join-Path $repository $session.manifest_path) -Raw | ConvertFrom-Json -AsHashtable
    # Completed records will retain their prospective contract. Do not require
    # later evidence commits to pretend that an executed session is still planned.
    $contract=$manifest.Clone();$contract.status='planned-not-run'
    Assert-RepetitionManifest $contract $session.run_id @($session.profile) 360 $runnerHash $launcherHash
    if($manifest.analysis_group -cne $session.analysis_group -or $manifest.repeat_index -ne $session.repeat_index){throw 'Schedule and manifest differ.'}
    if($manifest.status -ceq 'planned-not-run' -and ($manifest.ContainsKey('outcome') -or $manifest.ContainsKey('observed_profiles'))){throw 'A planned run contains observations.'}
}
$manifest=Get-Content -LiteralPath (Join-Path $repository $plan.sessions[0].manifest_path) -Raw | ConvertFrom-Json -AsHashtable
$manifest.status='planned-not-run'
Assert-Rejected {Assert-RepetitionManifest $manifest 'WRONG-ID' @('Q3-4096') 360 $runnerHash $launcherHash} 'Run ID'
Assert-Rejected {Assert-RepetitionManifest $manifest $manifest.run_id @('Q2-4096') 360 $runnerHash $launcherHash} 'profile'
Assert-Rejected {Assert-RepetitionManifest $manifest $manifest.run_id @('Q3-4096') 900 $runnerHash $launcherHash} 'deadline'
Assert-Rejected {Assert-RepetitionManifest $manifest $manifest.run_id @('Q3-4096') 360 $runnerHash ('0'*64)} 'hash'

$temporary=Join-Path ([IO.Path]::GetTempPath()) ('native-repetition-test-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($temporary) | Out-Null
try{
    # A fake preparation tests rejection only; it cannot start an inference run.
    $captureRoot=Join-Path $temporary 'captured-settings'
    [IO.Directory]::CreateDirectory($captureRoot) | Out-Null
    $capturePath=Join-Path $captureRoot 'Q3-4096.json'
    [IO.File]::WriteAllText($capturePath,'{"test":"capture"}')
    $manifest.settings_capture.sha256=(Get-FileHash -LiteralPath $capturePath).Hash
    $prepared=@{sourceCommit=$manifest.runtime.source_commit;runtimeFiles=@(@{name='llama-server.exe';sha256=$manifest.runtime.server_sha256});
        models=@{Q3=@{sha256=$manifest.model.sha256;bytes=$manifest.model.bytes}}}
    $prepared | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $temporary 'prepared.json')
    Assert-RepetitionInputs $manifest $temporary
    [IO.File]::AppendAllText($capturePath,' ')
    Assert-Rejected {Assert-RepetitionInputs $manifest $temporary} 'settings changed'
    $prepared.sourceCommit='different'
    $prepared | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $temporary 'prepared.json')
    Assert-Rejected {Assert-RepetitionInputs $manifest $temporary} 'runtime differs'
    Remove-Item -LiteralPath (Join-Path $temporary 'prepared.json')

    $pwsh=(Get-Command pwsh.exe).Source
    & $pwsh -NoProfile -ExecutionPolicy RemoteSigned -File $launcher -WorkRoot $temporary -Profiles Q3-4096 -ValidateOnly
    if($LASTEXITCODE -ne 0){throw 'Real power-guard validation failed.'}
    if(Test-Path -LiteralPath (Join-Path $temporary 'power-guards')){throw 'Validation created a run record.'}

    # Invoke a real early failure: no prepared.json means the frozen runner must
    # stop before requesting a model. Check release, retained error and lock cleanup.
    & $pwsh -NoProfile -ExecutionPolicy RemoteSigned -File $launcher -WorkRoot $temporary -Profiles Q3-4096 -SessionId TEST-NO-PREPARATION *> (Join-Path $temporary 'failure.log')
    if($LASTEXITCODE -eq 0){throw 'Missing preparation was accepted.'}
    $recordPath=Join-Path $temporary 'power-guards/TEST-NO-PREPARATION.json'
    $record=Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json -AsHashtable
    if($record.released -ne $true -or $record.state -cne 'failed-review-required' -or $record.longPromptDeadlineSeconds -ne 360){throw 'Failure did not retain its error and release the power request.'}
    if(Test-Path -LiteralPath (Join-Path $temporary 'results')){throw 'Missing preparation started a study.'}
    $lock=[IO.File]::Open((Join-Path $temporary 'native-study.lock'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    $lock.Dispose()
    $before=(Get-FileHash -LiteralPath $recordPath).Hash
    & $pwsh -NoProfile -ExecutionPolicy RemoteSigned -File $launcher -WorkRoot $temporary -Profiles Q3-4096 -SessionId TEST-NO-PREPARATION *> (Join-Path $temporary 'duplicate.log')
    if($LASTEXITCODE -eq 0 -or (Get-FileHash -LiteralPath $recordPath).Hash -cne $before){throw 'An existing record was overwritten.'}
    $lock=[IO.File]::Open((Join-Path $temporary 'native-study.lock'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        & $pwsh -NoProfile -ExecutionPolicy RemoteSigned -File $launcher -WorkRoot $temporary -Profiles Q3-4096 -SessionId TEST-LOCKED *> (Join-Path $temporary 'locked.log')
        if($LASTEXITCODE -eq 0 -or (Test-Path -LiteralPath (Join-Path $temporary 'power-guards/TEST-LOCKED.json'))){throw 'An overlapping study was admitted.'}
    }finally{$lock.Dispose()}
}finally{
    $resolved=[IO.Path]::GetFullPath($temporary)
    if(-not $resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase) -or
       [IO.Path]::GetFileName($resolved) -notlike 'native-repetition-test-*'){throw 'Unsafe test cleanup path.'}
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
'PASS: 4K/8K defaults, invalid profiles, restart/settling/used-boot rejection, seven planned manifests, input identity, real power-guard release on failure, overlap rejection, lock cleanup and no-overwrite. No models loaded.'
