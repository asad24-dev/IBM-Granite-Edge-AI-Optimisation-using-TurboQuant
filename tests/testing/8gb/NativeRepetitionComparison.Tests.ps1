#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$tool=Join-Path $PSScriptRoot '../../../experiments/scripts/8gb-windows-laptop/New-NativeRepetitionComparison.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
foreach($name in @('Get-RepetitionStatistics','Get-RepetitionInputFingerprint','Select-RepetitionSessions')){
    $function=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($function.Count -ne 1){throw "Missing calculation helper: $name"}
    Invoke-Expression $function[0].Extent.Text
}
function Assert-Rejected([scriptblock]$Action,[string]$Pattern){
    try{& $Action|Out-Null}catch{if($_.Exception.Message -notmatch $Pattern){throw};return}
    throw "Expected rejection matching $Pattern"
}
$stats=Get-RepetitionStatistics @($null,0,2,4)
if($stats.n -ne 3 -or $stats.mean -ne 2 -or $stats.minimum -ne 0 -or $stats.maximum -ne 4){throw 'Nulls must be excluded while measured zero remains numeric.'}
$missing=Get-RepetitionStatistics @($null,$null,$null)
if($missing.n -ne 0 -or $null -ne $missing.mean -or $null -ne $missing.minimum -or $null -ne $missing.maximum){throw 'Unreported buffers were converted to zero.'}
$fixed=Get-RepetitionStatistics @(32,32,32)
if($fixed.n -ne 3 -or $fixed.mean -ne 32 -or $fixed.minimum -ne 32 -or $fixed.maximum -ne 32){throw 'Repeated allocations were not retained.'}
Assert-Rejected {Get-RepetitionStatistics @([double]::NaN)} 'finite'
Assert-Rejected {Get-RepetitionStatistics @([double]::PositiveInfinity)} 'finite'
Assert-Rejected {Get-RepetitionStatistics @('not a measurement')} 'numeric'
$crlf=[Text.Encoding]::UTF8.GetBytes("source`r`nnext`r`n")
$lf=[Text.Encoding]::UTF8.GetBytes("source`nnext`n")
$sourceCrlf=Get-RepetitionInputFingerprint $crlf $false
$sourceLf=Get-RepetitionInputFingerprint $lf $false
if($sourceCrlf.sha256 -cne $sourceLf.sha256 -or $sourceCrlf.observed_file_sha256 -ceq $sourceLf.observed_file_sha256){throw 'Source fingerprints do not distinguish canonical and observed bytes.'}
$rawCrlf=Get-RepetitionInputFingerprint $crlf $true
$rawLf=Get-RepetitionInputFingerprint $lf $true
if($rawCrlf.sha256 -ceq $rawLf.sha256 -or $rawCrlf.sha256_basis -cne 'original-bytes'){throw 'Raw evidence was normalized.'}
$schedule=@{sessions=@(@{run_id='FIRST';profile='Q3-4096';analysis_group='restart-first-use-reference';repeat_index=$null})}
foreach($profile in @('Q2-4096','Q3-4096')){
    foreach($index in 1..3){$schedule.sessions+=@{run_id="$profile-$index";profile=$profile;analysis_group='three-run-repeatability';repeat_index=$index}}
}
$selected=@(Select-RepetitionSessions $schedule)
if($selected.Count -ne 6 -or @($selected|Where-Object {$_['run_id'] -eq 'FIRST'}).Count){throw 'The first-use reference leaked into the numbered cohort.'}
$schedule.sessions[2].run_id=$schedule.sessions[1].run_id
Assert-Rejected {Select-RepetitionSessions $schedule} 'distinct'
$schedule.sessions[2].run_id='Q2-4096-2';$schedule.sessions[2].repeat_index=1
Assert-Rejected {Select-RepetitionSessions $schedule} '1, 2 and 3'
'PASS: means/ranges, null versus measured zero, missing-buffer denominators, fixed allocations, non-finite rejection, source/raw hash rules, first-use exclusion and cohort identity. No files written or inference started.'
