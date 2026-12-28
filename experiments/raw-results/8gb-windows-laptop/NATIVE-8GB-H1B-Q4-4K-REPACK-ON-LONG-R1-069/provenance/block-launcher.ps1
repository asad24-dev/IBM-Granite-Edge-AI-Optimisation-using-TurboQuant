#requires -Version 7
param([switch]$ValidateOnly)
$ErrorActionPreference='Stop'
$repo=Join-Path $PSScriptRoot '../granite-repack-comparison'
$tool="$repo/experiments/scripts/8gb-windows-laptop/Invoke-H1BRepackLong.ps1"
$ids=@('NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R1-068','NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R1-069')
$folder="$repo/experiments/manifests/8gb-windows-laptop/runs"
foreach($id in $ids){
    $plan=Get-Content "$folder/$id.run-manifest.json" -Raw | ConvertFrom-Json
    if($plan.tool_sha256 -cne (Get-FileHash $tool).Hash -or $plan.run_id -cne $id -or $plan.status -ne 'planned-not-run' -or (Test-Path "$PSScriptRoot/results/$id")){throw "Review $id before continuing."}
}
if($ValidateOnly){
    & $tool -Action Validate -WorkRoot $PSScriptRoot
    return
}
$boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime
if($boot -le (Get-Item $PSCommandPath).LastWriteTime){throw 'Restart Windows first.'}
$wait=182-((Get-Date)-$boot).TotalSeconds
if($wait -gt 0){Write-Host 'Waiting for boot settling period';Start-Sleep -Seconds $wait}
foreach($id in $ids){
    $mode=if($id -eq $ids[0]){'off'}else{'on'}
    pwsh -NoProfile -ExecutionPolicy RemoteSigned -File $tool -Action Run -WorkRoot $PSScriptRoot -SessionId $id -RunManifestPath "$folder/$id.run-manifest.json" -RepackMode $mode -RequireFreshRestart
    if($LASTEXITCODE -ne 0){throw "Stop and review $id."}
    $end=Get-Content "$PSScriptRoot/results/$id/session-end.json" -Raw|ConvertFrom-Json
    if(!$end.powerGuardReleased -or $end.outcome -ne 'completed'){throw "Review cleanup for $id."}
    if($id -eq $ids[0]){Write-Host 'Waiting 60 seconds before the second server.';Start-Sleep -Seconds 60}
}
Write-Host 'E9 R1 pair completed.'
