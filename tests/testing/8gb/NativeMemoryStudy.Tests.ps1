#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $IsWindows){throw 'These native diagnostic tests require Windows.'}
$tool=Join-Path $PSScriptRoot '../../../experiments/scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1'
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($tool,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors.Message -join '; ')}
# Load only the helpers under test; never invoke the experiment entry point.
foreach($name in @('Read-Options','Assert-CpuOptions','Sample-Now','Wait-Observed')){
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
'PASS: syntax, quoted paths, configuration rejection, memory floor, deadlines and owned-process cleanup. No models loaded.'
