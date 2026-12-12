#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$tool=Join-Path $root 'experiments/scripts/8gb-windows-laptop/New-NativeEstimatorComparison.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
foreach($name in @('Read-One','Get-InputFingerprint','Read-Input','Get-SourcePolicy','Get-CurrentAppReconstruction','Get-HybridCalculation','Get-RecordedStructure')){
    $helper=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name)
    if($helper.Count -ne 1){throw "Missing audit helper: $name"}
    Invoke-Expression $helper[0].Extent.Text
}
$facts=@{layers=40;attentionLayers=4;recurrentLayers=36;kvHeads=8;headK=64;headV=64;conv=4;inner=4096;state=128;groups=1}
$policy=Get-SourcePolicy $root
# Independent regression from the earlier source audit and Q3/4K fit arithmetic.
$app=Get-CurrentAppReconstruction 1555472032 4096 $policy $facts
if($app.weights -ne 1602138112 -or $app.kv -ne 335544320 -or $app.compute -ne 134217728 -or
   $app.peak -ne 2675879936 -or $app.required -ne 3212750848 -or $app.floorCaseAvailableBoundary -ne 3749621760){throw 'Q3/4K source reconstruction differs from the recorded audit.'}
$tiny=Get-CurrentAppReconstruction 1 2048 $policy $facts
if($tiny.weights -ne 4096){throw 'Ceiling/alignment order changed for a small file length.'}
$hybrid=Get-HybridCalculation 8192 $facts
if($hybrid.kv -ne 67108864 -or $hybrid.recurrentR -ne 1880064 -or $hybrid.recurrentS -ne 75497472 -or $hybrid.recurrent -ne 77377536){throw 'Structural KV/recurrent calculation differs from the pinned layout.'}
$text=Get-Content (Join-Path $PSScriptRoot 'fixtures/native-allocations/granitehybrid-structure.txt') -Raw
$actual=Get-RecordedStructure $text
foreach($key in $facts.Keys){if($actual[$key] -ne $facts[$key]){throw "Recorded structure differs: $key"}}
$rejected=$false
try{$null=Get-RecordedStructure ($text.Replace('R (f32)','R (f16)'))}catch{$rejected=$true}
if(-not $rejected){throw 'Changed state precision was silently treated as F32.'}
$windows=[Text.Encoding]::UTF8.GetBytes("first`r`nsecond`r`n")
$unix=[Text.Encoding]::UTF8.GetBytes("first`nsecond`n")
$sourceWindows=Get-InputFingerprint $windows $false
$sourceUnix=Get-InputFingerprint $unix $false
$rawWindows=Get-InputFingerprint $windows $true
$rawUnix=Get-InputFingerprint $unix $true
if($sourceWindows.sha256 -ne $sourceUnix.sha256 -or $sourceWindows.observed_file_sha256 -eq $sourceUnix.observed_file_sha256){throw 'Source normalization did not distinguish canonical and observed hashes.'}
if($rawWindows.sha256 -eq $rawUnix.sha256 -or $rawWindows.sha256_basis -ne 'original-bytes'){throw 'Raw evidence was silently normalized.'}
$RepositoryRoot=$root
$inputs=[Collections.Generic.List[object]]::new()
$null=Read-Input 'experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1'
$null=Read-Input 'experiments/scripts/8gb-windows-laptop/New-NativeEstimatorComparison.ps1'
if(@($inputs|Sort-Object path -Unique).Count -ne 2){throw 'Distinct source paths collapsed in the provenance index.'}
'PASS: source policy, Q3/4K arithmetic, hybrid layout, source/raw fingerprints and distinct provenance entries. No model loaded.'
