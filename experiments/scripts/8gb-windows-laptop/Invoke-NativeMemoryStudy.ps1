#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Prepare','Capture','Validate','Run')][string]$Action,
    [string]$SessionId,
    [ValidateSet('Q2-2048','Q2-4096','Q3-2048','Q3-4096','Q2-8192','Q3-8192')]
    [string[]]$Profiles = @('Q2-2048','Q2-4096','Q3-2048','Q3-4096','Q2-8192','Q3-8192'),
    [ValidateRange(10,1800)][int]$CaptureSeconds = 600,
    [switch]$RequireFreshRestart,
    [switch]$StartupOnly,
    [ValidateRange(10,1800)][int]$LongPromptDeadlineSeconds = 180,
    [ValidateSet('notes-summary','notes-explanation')][string]$LongPromptWorkload = 'notes-summary',
    [Parameter(Mandatory)][string]$WorkRoot,
    [string]$ResultsRoot,
    [string]$PackageRoot,
    [string]$Q2Path,
    [string]$Q3Path
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (-not $IsWindows -or -not [Environment]::Is64BitProcess) { throw 'Use 64-bit PowerShell 7 on Windows.' }
$WorkRoot=[IO.Path]::GetFullPath($WorkRoot)
if([string]::IsNullOrWhiteSpace($ResultsRoot)){$ResultsRoot=Join-Path $WorkRoot 'results'}
$ResultsRoot=[IO.Path]::GetFullPath($ResultsRoot)
$repositoryRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$configFile = Join-Path $WorkRoot 'prepared.json'
$captureRoot = Join-Path $WorkRoot 'captured-settings'
$runtimeRoot = Join-Path $WorkRoot 'runtime-cpu'
$expectedHashes = @{
    Q2 = 'E60B313FC0CE2A0A2C3903F4399AC61FE1048C38F219BCBD9F7A708E168B8EAD'
    Q3 = 'BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29'
}
function Write-NewJson($Value, [string]$Path) {
    $json = ConvertTo-Json -InputObject $Value -Depth 15
    $stream = [IO.File]::Open($Path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    $writer = [IO.StreamWriter]::new($stream, [Text.UTF8Encoding]::new($false))
    try { $writer.WriteLine($json) } finally { $writer.Dispose() }
}
function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Get-ModelMetadata([string]$Path) {
    $file = Get-Item -LiteralPath $Path
    @{ path=$file.FullName; bytes=$file.Length; lastWriteUtc=$file.LastWriteTimeUtc.ToString('o') }
}
if ($Action -eq 'Prepare') {
    foreach($inputPath in @($PackageRoot,$Q2Path,$Q3Path)){if([string]::IsNullOrWhiteSpace($inputPath)){throw 'Prepare requires PackageRoot, Q2Path and Q3Path.'}}
    [IO.Directory]::CreateDirectory($WorkRoot) | Out-Null
    if (Test-Path -LiteralPath $configFile) { throw 'Preparation already exists; use Validate. Nothing overwritten.' }
    [xml]$manifest = Get-Content -LiteralPath (Join-Path $PackageRoot 'AppxManifest.xml') -Raw
    if ($manifest.Package.Identity.Name -cne 'GraniteEdgeAI.Asad.Context2048Experiment' -or
        $manifest.Package.Identity.Version -cne '1.0.5.2') { throw 'Expected experimental package 1.0.5.2.' }
    $sourceRuntime = Join-Path $PackageRoot 'GgufRuntime\Native\Cpu'
    foreach ($required in @('llama-server.exe','llama-server-impl.dll','llama.dll','ggml.dll','ggml-base.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $sourceRuntime $required) -PathType Leaf)) { throw "Missing runtime file: $required" }
    }
    [IO.Directory]::CreateDirectory($runtimeRoot) | Out-Null
    [IO.Directory]::CreateDirectory($captureRoot) | Out-Null
    $runtimeFiles = @(foreach ($file in Get-ChildItem -LiteralPath $sourceRuntime -File) {
        $hash = Get-Hash $file.FullName
        $copy = Join-Path $runtimeRoot $file.Name
        if (-not (Test-Path -LiteralPath $copy)) { Copy-Item -LiteralPath $file.FullName -Destination $copy }
        if ((Get-Hash $copy) -ne $hash) { throw "Runtime copy mismatch: $($file.Name)" }
        @{ name=$file.Name; bytes=$file.Length; sha256=$hash; source=$file.FullName; staged=$copy }
    })
    $models = @{}
    foreach ($pair in @(@{name='Q2';path=$Q2Path},@{name='Q3';path=$Q3Path})) {
        Write-Host "Verifying $($pair.name) model (before the restart, outside measurement)."
        $meta = Get-ModelMetadata $pair.path
        $meta.sha256 = Get-Hash $pair.path
        if ($meta.sha256 -ne $expectedHashes[$pair.name]) { throw "Model hash mismatch: $($pair.name)" }
        $models[$pair.name] = $meta
    }
    Write-NewJson @{schema=1;preparedUtc=[DateTimeOffset]::UtcNow.ToString('o');packageRoot=$PackageRoot;
        packageVersion='1.0.5.2';sourceCommit='519f0c594a8e31467d2e2f2cf17054c9e7e11536';
        runtimeFiles=$runtimeFiles;models=$models;scriptSha256=(Get-Hash $PSCommandPath)} $configFile
    Write-Host 'Prepared: model hashes matched and every CPU runtime file matched its staged copy.'
    return
}
if (-not (Test-Path -LiteralPath $configFile)) { throw 'Run -Action Prepare first.' }
$config = Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json -AsHashtable

# Small Win32 helpers: no app modification and no dependency on app telemetry.
if (-not ('NativeStudy' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class NativeStudy {
    [StructLayout(LayoutKind.Sequential)] public struct Perf {
        public uint cb; public UIntPtr CommitTotal,CommitLimit,CommitPeak,PhysicalTotal,PhysicalAvailable,SystemCache,
            KernelTotal,KernelPaged,KernelNonpaged,PageSize;
        public uint HandleCount,ProcessCount,ThreadCount;
    }
    [DllImport("psapi.dll",SetLastError=true)] static extern bool GetPerformanceInfo(ref Perf p,uint cb);
    [DllImport("shell32.dll",SetLastError=true,CharSet=CharSet.Unicode)] static extern IntPtr CommandLineToArgvW(string s,out int count);
    [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr p);
    public static Perf ReadMemory() {
        Perf p=new Perf(); p.cb=(uint)Marshal.SizeOf<Perf>();
        if(!GetPerformanceInfo(ref p,p.cb)) throw new System.ComponentModel.Win32Exception();
        return p;
    }
    public static string[] SplitCommand(string s) {
        int n; IntPtr p=CommandLineToArgvW(s,out n);
        if(p==IntPtr.Zero) throw new System.ComponentModel.Win32Exception();
        try {string[] a=new string[n]; for(int i=0;i<n;i++) a[i]=Marshal.PtrToStringUni(Marshal.ReadIntPtr(p,i*IntPtr.Size)); return a;}
        finally {LocalFree(p);}
    }
}
public sealed class NativeStudyServer : IDisposable {
    public Process Process {get;private set;}
    readonly StreamWriter output,error;
    public NativeStudyServer(string exe,string[] args,string folder) {
        output=new StreamWriter(new FileStream(Path.Combine(folder,"stdout.log"),FileMode.CreateNew,FileAccess.Write,FileShare.ReadWrite));
        error=new StreamWriter(new FileStream(Path.Combine(folder,"stderr.log"),FileMode.CreateNew,FileAccess.Write,FileShare.ReadWrite));
        output.AutoFlush=true; error.AutoFlush=true;
        Process=new Process(); var si=Process.StartInfo;
        si.FileName=exe; si.WorkingDirectory=Path.GetDirectoryName(exe); si.UseShellExecute=false; si.CreateNoWindow=true;
        si.RedirectStandardOutput=true; si.RedirectStandardError=true;
        foreach(var a in args) si.ArgumentList.Add(a);
        Process.OutputDataReceived+=(s,e)=>{if(e.Data!=null)lock(output)output.WriteLine(e.Data);};
        Process.ErrorDataReceived+=(s,e)=>{if(e.Data!=null)lock(error)error.WriteLine(e.Data);};
        try {if(!Process.Start())throw new IOException("Native server did not start."); Process.BeginOutputReadLine();Process.BeginErrorReadLine();}
        catch {Process.Dispose();output.Dispose();error.Dispose();throw;}
    }
    public void Dispose() {
        try {if(!Process.HasExited)Process.Kill(true);Process.WaitForExit();}
        finally {Process.Dispose();output.Dispose();error.Dispose();}
    }
}
'@
}
function Read-Memory {
    $m = [NativeStudy]::ReadMemory(); $page = $m.PageSize.ToUInt64()
    @{ availableBytes=$m.PhysicalAvailable.ToUInt64()*$page; physicalTotalBytes=$m.PhysicalTotal.ToUInt64()*$page;
       committedBytes=$m.CommitTotal.ToUInt64()*$page; commitLimitBytes=$m.CommitLimit.ToUInt64()*$page;
       systemCacheBytes=$m.SystemCache.ToUInt64()*$page }
}
function Read-Options([string[]]$Arguments) {
    $map=@{}; $flags=@('--no-ui','--no-context-shift','--offline')
    for($i=0;$i -lt $Arguments.Count;$i++) {
        $key=$Arguments[$i]
        if(-not $key.StartsWith('--') -or $map.ContainsKey($key)){throw 'Unexpected or duplicate native argument.'}
        if($key -in $flags){$map[$key]=$true} else {
            if(++$i -ge $Arguments.Count){throw "Missing argument value: $key"}
            $map[$key]=$Arguments[$i]
        }
    }
    return $map
}
function Assert-CpuOptions($Options) {
    foreach($pair in @(@('--host','127.0.0.1'),@('--n-gpu-layers','0'),@('--cache-type-k','f16'),
        @('--cache-type-v','f16'),@('--parallel','1'),@('--cache-ram','0'),@('--fit','off'))) {
        if($Options[$pair[0]] -cne $pair[1]){throw "Expected baseline value for $($pair[0])."}
    }
    foreach($flag in @('--no-ui','--no-context-shift','--offline')){if($Options[$flag] -ne $true){throw "Missing $flag"}}
    foreach($key in @('--threads','--batch-size')){if([int]$Options[$key] -lt 1){throw "Invalid $key"}}
    if($Options['--flash-attn'] -notin @('on','off')){throw 'Flash-attention setting missing.'}
}
function Read-NativeAllocations([string[]]$Lines) {
    # These are named allocations reported by the pinned CPU backend, not
    # a complete account of physical RAM. Keep absent REPACK distinct from zero.
    $patterns=[ordered]@{
        weightsMiB='(?:CPU_Mapped|CPU)\s+model buffer size'
        kvMiB='CPU\s+KV buffer size'
        recurrentMiB='CPU\s+RS buffer size'
        computeMiB='CPU\s+compute buffer size'
        outputMiB='CPU\s+output buffer size'
        repackMiB='CPU_REPACK\s+model buffer size'
    }
    $values=[ordered]@{};$statuses=[ordered]@{}
    $issues=[Collections.Generic.List[string]]::new()
    foreach($field in $patterns.Keys){
        $pattern='\b'+$patterns[$field]+'\s*=\s*([0-9.]+)\s*MiB\b'
        $matchesFound=@(foreach($line in $Lines){
            if($line -match $pattern){[double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)}
        })
        $values[$field]=$null
        if($matchesFound.Count -eq 1){
            $values[$field]=$matchesFound[0];$statuses[$field]='reported'
        }elseif($matchesFound.Count -gt 1){
            $statuses[$field]='ambiguous';$issues.Add($field+': multiple allocation lines')
        }elseif($field -eq 'repackMiB'){
            $statuses[$field]='not-reported'
        }else{
            $statuses[$field]='missing';$issues.Add($field+': allocation line missing')
        }
    }
    foreach($line in $Lines){
        if($line -notmatch 'buffer size\s*='){continue}
        $known=$false
        foreach($pattern in $patterns.Values){
            if($line -match ('\b'+$pattern+'\s*=\s*[0-9.]+\s*MiB\b')){$known=$true;break}
        }
        if(-not $known){$issues.Add('Unrecognised buffer allocation: '+$line.Trim())}
    }
    return @{values=$values;componentStatus=$statuses;issues=$issues.ToArray();
        allocationCaptureStatus=$(if($issues.Count -eq 0){'reported-components-extracted'}else{'incomplete-needs-review'})}
}
function Get-LongPromptSpec([string]$Workload) {
    $spec=@{prefix='Read the following practice notes, then write one short summary sentence. ';
        repeatedUnit='A computer network connects devices so they can exchange information. ';
        suffix='';outputTokenLimit=32;minimumDecodeTokens=0}
    switch($Workload){
        'notes-summary' { }
        'notes-explanation' {
            $spec.prefix="Reference notes:`n"
            $spec.suffix="`n`nUsing the notes above, explain how two students can share a file over a computer network. Describe the sender, receiver and connection in at least four sentences.`n`nExplanation: A computer network"
            $spec.outputTokenLimit=128;$spec.minimumDecodeTokens=32
        }
        default { throw 'Unsupported long-prompt workload.' }
    }
    return $spec
}
if($Action -eq 'Capture') {
    $deadline=[DateTimeOffset]::UtcNow.AddSeconds($CaptureSeconds)
    $seen=[Collections.Generic.HashSet[string]]::new()
    Write-Host 'Waiting for live Q2/Q3 CPU chats at 2048 and 4096. No diagnostic inference is started by Capture.'
    do {
        foreach($native in @(Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'")) {
            if(-not [string]::Equals([string]$native.ExecutablePath,(Join-Path $config.packageRoot 'GgufRuntime\Native\Cpu\llama-server.exe'),[StringComparison]::OrdinalIgnoreCase)){continue}
            if(-not $seen.Add([string]$native.CommandLine)){continue}
            $argsLive=[NativeStudy]::SplitCommand([string]$native.CommandLine)
            $options=Read-Options @($argsLive | Select-Object -Skip 1)
            Assert-CpuOptions $options
            $ctx=[int]$options['--ctx-size']; if($ctx -notin @(2048,4096)){continue}
            $modelHash=Get-Hash $options['--model']
            $model=if($modelHash -eq $expectedHashes.Q2){'Q2'}elseif($modelHash -eq $expectedHashes.Q3){'Q3'}else{throw 'Unrecognised live model hash.'}
            $path=Join-Path $captureRoot "$model-$ctx.json"
            if(Test-Path -LiteralPath $path){continue}
            $binaryHash=Get-Hash $native.ExecutablePath
            if($binaryHash -ne (@($config.runtimeFiles | Where-Object name -eq 'llama-server.exe')[0].sha256)){throw 'Live server hash differs from prepared runtime.'}
            Write-NewJson @{capturedUtc=[DateTimeOffset]::UtcNow.ToString('o');model=$model;modelSha256=$modelHash;
                context=$ctx;processId=[int]$native.ProcessId;executable=$native.ExecutablePath;serverSha256=$binaryHash;
                commandLine=$native.CommandLine;arguments=@($argsLive | Select-Object -Skip 1);options=$options} $path
            Write-Host "Captured $model / ${ctx}: threads=$($options['--threads']), batch=$($options['--batch-size']), flash-attn=$($options['--flash-attn'])."
        }
        $count=@(Get-ChildItem -LiteralPath $captureRoot -Filter '*.json' -File).Count
        if($count -eq 4){Write-Host 'All four live profiles captured. Close Granite before running diagnostics.';return}
        Start-Sleep -Seconds 2
    } while([DateTimeOffset]::UtcNow -lt $deadline)
    Write-Host "Capture stopped at its deadline. $count of four profiles saved; rerun Capture to continue."
    return
}
foreach($file in $config.runtimeFiles){if((Get-Hash $file.staged) -ne $file.sha256){throw "Staged runtime changed: $($file.name)"}}
foreach($name in @('Q2','Q3')){
    $now=Get-ModelMetadata $config.models[$name].path; $old=$config.models[$name]
    if($now.bytes -ne $old.bytes -or ([DateTimeOffset]$now.lastWriteUtc).UtcTicks -ne ([DateTimeOffset]$old.lastWriteUtc).UtcTicks){throw "$name changed since preparation; reverify its hash before measuring."}
}
if($Action -eq 'Validate') {
    $memory=Read-Memory
    if($memory.availableBytes -le 0 -or $memory.commitLimitBytes -le 0){throw 'Windows memory API returned invalid values.'}
    $example=@('--host','127.0.0.1','--model','C:\path with spaces\model.gguf','--offline')
    $parsed=[NativeStudy]::SplitCommand('"C:\path with spaces\llama-server.exe" --host 127.0.0.1 --model "C:\path with spaces\model.gguf" --offline')
    if(($parsed[1..($parsed.Length-1)] -join '|') -cne ($example -join '|')){throw 'Windows command-line parser validation failed.'}
    $testOptions=Read-Options @('--host','127.0.0.1','--n-gpu-layers','0','--cache-type-k','f16','--cache-type-v','f16',
        '--parallel','1','--cache-ram','0','--fit','off','--threads','8','--batch-size','128','--flash-attn','off','--no-ui','--no-context-shift','--offline')
    Assert-CpuOptions $testOptions
    $validationRoot=Join-Path $WorkRoot ('validation-'+[DateTimeOffset]::UtcNow.ToString('yyyyMMddTHHmmssfffZ'))
    [IO.Directory]::CreateDirectory($validationRoot) | Out-Null
    $probe=$null
    try {
        $probe=[NativeStudyServer]::new((Join-Path $runtimeRoot 'llama-server.exe'),[string[]]@('--version'),$validationRoot)
        if(-not $probe.Process.WaitForExit(10000)){throw 'Runtime --version deadline; no model was requested.'}
        if($probe.Process.ExitCode -ne 0){throw 'Runtime --version failed; review validation logs.'}
    } finally {if($probe){$probe.Dispose()}}
    [pscustomobject]@{status='validated-without-inference';availableMiB=[math]::Round($memory.availableBytes/1MB,1);
        capturedProfiles=@(Get-ChildItem -LiteralPath $captureRoot -Filter '*.json' -File).Count;
        modelVerification='SHA-256 checked in Prepare; size and modification time unchanged; no full model read here'}
    return
}

if([string]::IsNullOrWhiteSpace($SessionId) -or $SessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$'){throw 'Run needs a new SessionId containing letters, numbers, hyphens or underscores.'}
if(@(Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'").Count -ne 0){throw 'Close existing model servers first. No unrelated process will be stopped.'}
if(@(Get-Process -Name 'IBM Granite with TurboQuant (Intel)' -ErrorAction SilentlyContinue).Count -ne 0){throw 'Close Granite before standalone diagnostics.'}
$os=Get-CimInstance Win32_OperatingSystem
$latestSetupUtc=[DateTimeOffset]$config.preparedUtc
if(([DateTimeOffset](Get-Item -LiteralPath $PSCommandPath).LastWriteTimeUtc) -gt $latestSetupUtc){$latestSetupUtc=[DateTimeOffset](Get-Item -LiteralPath $PSCommandPath).LastWriteTimeUtc}
foreach($captureFile in Get-ChildItem -LiteralPath $captureRoot -Filter '*.json' -File){
    $captureTime=[DateTimeOffset]((Get-Content -LiteralPath $captureFile.FullName -Raw | ConvertFrom-Json -AsHashtable).capturedUtc)
    if($captureTime -gt $latestSetupUtc){$latestSetupUtc=$captureTime}
}
if($RequireFreshRestart -and ([DateTimeOffset]$os.LastBootUpTime).ToUniversalTime() -le $latestSetupUtc){throw 'Use Windows Restart after preparation and settings capture before this session.'}
# Retire only a startup marker created by this local settings-capture setup.
# The app is closed, and its event files and all capture records are retained.
$setupSessionDir=Join-Path $env:LOCALAPPDATA 'Packages\GraniteEdgeAI.Asad.Context2048Experiment_mzyd3a5swg3k4\LocalState\Granite8gbMeasurement'
$setupMarker=Join-Path $setupSessionDir 'active-session.json'
if(Test-Path -LiteralPath $setupMarker){
    $marker=Get-Content -LiteralPath $setupMarker -Raw | ConvertFrom-Json -AsHashtable
    $matchingRecords=@(Get-ChildItem -LiteralPath $WorkRoot -Filter 'settings-profile-session-*.json' -File |
        Where-Object Name -match '^settings-profile-session-[0-9]+\.json$' | ForEach-Object {
            $record=Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json -AsHashtable
            if($record.ownerId -eq $marker.ownerId -and $record.runId -ceq $marker.runId){$record}
        })
    if($matchingRecords.Count -ne 1){throw 'An unrelated or interrupted app session is active. Nothing was removed.'}
    $ownershipModule=Join-Path $repositoryRoot 'scripts/testing/8gb/SessionOwnership.psm1'
    Import-Module $ownershipModule -Force
    $retired=Stop-GraniteSessionOwnership -SessionDirectory $setupSessionDir -RunId $marker.runId -OwnerId ([guid]$marker.ownerId)
    Write-NewJson @{endedUtc=[DateTimeOffset]::UtcNow.ToString('o');session=$retired;reason='Settings capture completed; standalone native diagnostics starting.'} `
        (Join-Path $WorkRoot ('setup-retired-'+[guid]::NewGuid().ToString('N')+'.json'))
}
$selected=@(foreach($profile in $Profiles){
    $parts=$profile.Split('-');$model=$parts[0];$ctx=[int]$parts[1]
    $capturePath=Join-Path $captureRoot "$model-$(if($ctx -eq 8192){4096}else{$ctx}).json"
    if(-not(Test-Path -LiteralPath $capturePath)){throw "Missing live settings capture: $capturePath"}
    $capture=Get-Content -LiteralPath $capturePath -Raw | ConvertFrom-Json -AsHashtable
    Assert-CpuOptions $capture.options
    if($capture.modelSha256 -ne $expectedHashes[$model]){throw 'Captured model hash mismatch.'}
    @{id=$profile;model=$model;context=$ctx;capture=$capture;captureFile=$capturePath}
})
# For a given model the context comparison must keep all other engine settings fixed.
foreach($model in @('Q2','Q3')){
    $signatures=@($selected | Where-Object model -eq $model | ForEach-Object {
        $o=$_.capture.options
        ($o.Keys | Where-Object {$_ -notin @('--ctx-size','--port','--model')} | Sort-Object | ForEach-Object {"$_=$($o[$_])"}) -join '|'
    } | Select-Object -Unique)
    if($signatures.Count -gt 1){throw "Live $model profiles differ in more than context; review captures before measuring."}
}
$sessionRoot=Join-Path $ResultsRoot $SessionId
if(Test-Path -LiteralPath $sessionRoot){throw 'Session already exists; nothing overwritten.'}
[IO.Directory]::CreateDirectory($sessionRoot) | Out-Null
$self=[Diagnostics.Process]::GetCurrentProcess()
$longPromptSpec=Get-LongPromptSpec $LongPromptWorkload
Write-NewJson @{sessionId=$SessionId;startedUtc=[DateTimeOffset]::UtcNow.ToString('o');scriptSha256=(Get-Hash $PSCommandPath);
    preparation=$config;profiles=$selected;os=($os | Select-Object Caption,Version,BuildNumber,LastBootUpTime);
    cpu=@(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors);
    disk=(Get-PSDrive C | Select-Object Used,Free);processes=@(Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 ProcessName,Id,WorkingSet64);
    safetyFloorMiB=512;startupDeadlineSeconds=30;shortPromptDeadlineSeconds=120;longPromptDeadlineSeconds=$LongPromptDeadlineSeconds;tokenizerDeadlineSeconds=30;requestedSampleSeconds=1;
    mode=$(if($StartupOnly){'startup-only'}else{'short-and-long-prompts'});diagnosticLogVerbosity=4;
    cacheCondition='Not verified cold. Hashes checked during preparation; model metadata only checked at run start. Order and prior accesses recorded.';
    shortPrompt='Explain what a computer network is in three sentences.';shortOutputTokenLimit=128;longOutputTokenLimit=$longPromptSpec.outputTokenLimit;longPromptWorkload=$LongPromptWorkload;longMinimumDecodeTokens=$longPromptSpec.minimumDecodeTokens;temperature=0;seed=42;
    endpoint='/completion';longPromptTarget='80% of context, counted by /tokenize including special tokens; independent request';
    scope='Native engine diagnostic. No app telemetry, app overhead or admission-check validation.'} (Join-Path $sessionRoot 'environment.json')
$results=[Collections.Generic.List[object]]::new()
$script:server=$null;$script:samples=$null;$script:clock=$null;$script:nextSample=0.0;$script:phase='before_start';$script:minimumAvailable=[double]::PositiveInfinity
function Sample-Now([switch]$Force){
    if(-not $Force -and $script:clock.Elapsed.TotalSeconds -lt $script:nextSample){return}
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
    $script:samples.WriteLine(($sample | ConvertTo-Json -Compress))
    $script:minimumAvailable=[math]::Min($script:minimumAvailable,[double]$m.availableBytes)
    $script:nextSample=$script:clock.Elapsed.TotalSeconds+1
    if($m.availableBytes -lt 512MB){throw 'memory_floor_below_512_MiB'}
    return [pscustomobject]$sample
}
function Wait-Observed($Task,[double]$Seconds){
    $end=$script:clock.Elapsed.TotalSeconds+$Seconds
    while(-not $Task.IsCompleted){
        Sample-Now | Out-Null
        if($script:clock.Elapsed.TotalSeconds -ge $end){throw "deadline:$($script:phase)"}
        [Threading.Thread]::Sleep(50)
    }
    Sample-Now | Out-Null
    return $Task.GetAwaiter().GetResult()
}
function Request-Json([string]$Path,$Body,[double]$Seconds=120){
    $cancel=[Threading.CancellationTokenSource]::new();$content=$null;$response=$null
    try{
        $cancel.CancelAfter([TimeSpan]::FromSeconds($Seconds))
        if($null -eq $Body){$task=$client.GetAsync($Path,$cancel.Token)}else{
            $content=[Net.Http.StringContent]::new(($Body | ConvertTo-Json -Depth 8 -Compress),[Text.Encoding]::UTF8,'application/json')
            $task=$client.PostAsync($Path,$content,$cancel.Token)
        }
        $response=Wait-Observed $task $Seconds
        $response.EnsureSuccessStatusCode() | Out-Null
        $raw=Wait-Observed ($response.Content.ReadAsStringAsync($cancel.Token)) $Seconds
        return ConvertFrom-Json -InputObject $raw -AsHashtable
    }finally{$cancel.Cancel();$cancel.Dispose();if($content){$content.Dispose()};if($response){$response.Dispose()}}
}
function Token-Count([string]$Text){
    $tokenized=Request-Json '/tokenize' @{content=$Text;add_special=$true} 30
    if(-not $tokenized.ContainsKey('tokens') -or $tokenized.tokens -isnot [array]){throw 'token_count_unavailable'}
    return $tokenized.tokens.Count
}
try{
foreach($profile in $selected){
    $runRoot=Join-Path $sessionRoot $profile.id;[IO.Directory]::CreateDirectory($runRoot) | Out-Null
    $script:clock=[Diagnostics.Stopwatch]::StartNew();$script:nextSample=0;$script:minimumAvailable=[double]::PositiveInfinity;$script:phase='before_start'
    $script:samples=[IO.StreamWriter]::new([IO.File]::Open((Join-Path $runRoot 'samples.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read),[Text.UTF8Encoding]::new($false));$script:samples.AutoFlush=$true
    $row=[ordered]@{profile=$profile.id;model=$profile.model;context=$profile.context;outcome='incomplete';reason=$null;loadReadySeconds=$null;
        availableBeforeBytes=$null;availableAfterBytes=$null;afterLoadWorkingSetBytes=$null;afterLoadPrivateBytes=$null;
        afterShortWorkingSetBytes=$null;afterShortPrivateBytes=$null;afterLongWorkingSetBytes=$null;afterLongPrivateBytes=$null;minimumSampledAvailableBytes=$null;weightsMiB=$null;kvMiB=$null;recurrentMiB=$null;computeMiB=$null;outputMiB=$null;repackMiB=$null;
        shortRequestWallSeconds=$null;longRequestWallSeconds=$null;
        longPromptWorkload=$LongPromptWorkload;longOutputTokenLimit=$longPromptSpec.outputTokenLimit;longDecodeCoverageStatus='not-assessed';
        shortPromptTokens=$null;shortGeneratedTokens=$null;shortPromptTokensPerSecond=$null;shortGenerationTokensPerSecond=$null;
        longPromptTokens=$null;longGeneratedTokens=$null;longPromptTokensPerSecond=$null;longGenerationTokensPerSecond=$null;
        allocationCaptureStatus='pending';allocationCaptureIssues=$null;repackCaptureStatus='pending';shortGenerationRateStatus='pending';longGenerationRateStatus='pending'}
    $handler=[Net.Http.SocketsHttpHandler]::new();$handler.UseProxy=$false;$handler.AllowAutoRedirect=$false
    $client=[Net.Http.HttpClient]::new($handler);$client.Timeout=[Threading.Timeout]::InfiniteTimeSpan
    try{
        Write-Host "Starting $($profile.id). Results: $runRoot"
        $baseline=Sample-Now -Force;$row.availableBeforeBytes=$baseline.availableBytes
        $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();$port=$listener.LocalEndpoint.Port;$listener.Stop()
        $nativeArguments=[Collections.Generic.List[string]]::new()
        $capturedArgs=$profile.capture.arguments
        for($i=0;$i -lt $capturedArgs.Count;$i++){
            $arg=[string]$capturedArgs[$i];$nativeArguments.Add($arg)
            if($arg -in @('--port','--model','--ctx-size')){
                $i++;$replacement=switch($arg){'--port'{[string]$port};'--model'{$config.models[$profile.model].path};'--ctx-size'{[string]$profile.context}}
                $nativeArguments.Add($replacement)
            }
        }
        # This pinned fork maps library INFO messages to TRACE (4). The app's
        # default level 3 hid the allocation lines in pilot 001. Logging is the
        # sole added native option; all model and execution settings are retained.
        $nativeArguments.Add('--log-verbosity');$nativeArguments.Add('4')
        $executable=Join-Path $runtimeRoot 'llama-server.exe'
        Write-NewJson @{executable=$executable;arguments=$nativeArguments.ToArray();captureFile=$profile.captureFile;
            derived8K=($profile.context -eq 8192);startedUtc=[DateTimeOffset]::UtcNow.ToString('o')} (Join-Path $runRoot 'command.json')
        $client.BaseAddress=[Uri]"http://127.0.0.1:$port/"
        $script:phase='load';$loadStart=$script:clock.Elapsed.TotalSeconds
        $script:server=[NativeStudyServer]::new($executable,$nativeArguments.ToArray(),$runRoot)
        $healthy=$false
        while($script:clock.Elapsed.TotalSeconds-$loadStart -lt 30){
            try{$health=Request-Json '/health' $null 1;if($health.status -eq 'ok'){$healthy=$true;break}}
            catch{if($_.Exception.Message -match 'memory_floor|server_exited'){throw}}
            Sample-Now | Out-Null;[Threading.Thread]::Sleep(100)
        }
        if(-not $healthy){throw 'deadline:startup_30_seconds'}
        $row.loadReadySeconds=$script:clock.Elapsed.TotalSeconds-$loadStart
        $afterLoad=Sample-Now -Force;$row.afterLoadWorkingSetBytes=$afterLoad.workingSetBytes;$row.afterLoadPrivateBytes=$afterLoad.privateBytes
        if(-not $StartupOnly){
        $shortText='Explain what a computer network is in three sentences.'
        $script:phase='count_short_prompt';$shortCount=Token-Count $shortText
        if($shortCount -le 0 -or $shortCount+128 -ge $profile.context){throw 'short_prompt_token_budget_invalid'}
        Write-NewJson @{prompt=$shortText;countedTokens=$shortCount;tokenizerEndpoint='/tokenize';addSpecial=$true;nPredict=128;deadlineSeconds=120} (Join-Path $runRoot 'short-prompt-definition.json')
        $script:phase='short_prompt'
        Sample-Now -Force | Out-Null;$shortStart=$script:clock.Elapsed.TotalSeconds
        $short=Request-Json '/completion' @{prompt=$shortText;n_predict=128;temperature=0;seed=42;stream=$false;cache_prompt=$false} 120
        $row.shortRequestWallSeconds=$script:clock.Elapsed.TotalSeconds-$shortStart
        if(-not $short.ContainsKey('timings')){throw 'short_timings_unavailable'}
        $shortRecord=@{timings=$short.timings;tokensEvaluated=$short.tokens_evaluated;tokensPredicted=$short.tokens_predicted;countedInputTokens=$shortCount;requestWallSeconds=$row.shortRequestWallSeconds}
        foreach($key in @('stop_type','stopped_eos','stopped_word','stopped_limit','truncated')){if($short.ContainsKey($key)){$shortRecord[$key]=$short[$key]}}
        Write-NewJson $shortRecord (Join-Path $runRoot 'short-timings.json')
        if([int]$short.tokens_evaluated -ne $shortCount){throw 'Short prompt server token count differs from the tokenizer count; review before comparing.'}
        $row.shortPromptTokens=$short.timings.prompt_n;$row.shortGeneratedTokens=$short.timings.predicted_n
        $row.shortPromptTokensPerSecond=$short.timings.prompt_per_second;$row.shortGenerationTokensPerSecond=$short.timings.predicted_per_second
        $row.shortGenerationRateStatus='multi-token-measurement'
        if([int]$short.timings.predicted_n -le 1 -or [double]$short.timings.predicted_ms -le 0.1){
            $row.shortGenerationTokensPerSecond=$null;$row.shortGenerationRateStatus='insufficient-tokens-or-timing-resolution'
        }
        $script:phase='after_short';$afterShort=Sample-Now -Force
        $row.afterShortWorkingSetBytes=$afterShort.workingSetBytes;$row.afterShortPrivateBytes=$afterShort.privateBytes
        $script:phase='count_long_prompt';$target=[int][math]::Floor($profile.context*0.8)
        $unit=$longPromptSpec.repeatedUnit;$prefix=$longPromptSpec.prefix;$suffix=$longPromptSpec.suffix
        $low=0;$high=$target;$bestText=$prefix+$suffix;$bestCount=Token-Count $bestText
        while($low -le $high){
            $middle=[int][math]::Floor(($low+$high)/2);$text=$prefix+($unit*$middle)+$suffix;$count=Token-Count $text
            if($count -le $target){$bestText=$text;$bestCount=$count;$low=$middle+1}else{$high=$middle-1}
        }
        if($bestCount -lt [math]::Floor($profile.context*0.75) -or $bestCount+$longPromptSpec.outputTokenLimit -ge $profile.context){throw 'long_prompt_token_budget_invalid'}
        Write-NewJson @{targetTokens=$target;countedTokens=$bestCount;tokenizerEndpoint='/tokenize';addSpecial=$true;
            prefix=$prefix;repeatedUnit=$unit;suffix=$suffix;repetitions=($high);nPredict=$longPromptSpec.outputTokenLimit;workload=$LongPromptWorkload;minimumDecodeTokens=$longPromptSpec.minimumDecodeTokens;deadlineSeconds=$LongPromptDeadlineSeconds} (Join-Path $runRoot 'long-prompt-definition.json')
        $script:phase='long_prompt'
        Sample-Now -Force | Out-Null;$longStart=$script:clock.Elapsed.TotalSeconds
        $long=Request-Json '/completion' @{prompt=$bestText;n_predict=$longPromptSpec.outputTokenLimit;temperature=0;seed=42;stream=$false;cache_prompt=$false} $LongPromptDeadlineSeconds
        $row.longRequestWallSeconds=$script:clock.Elapsed.TotalSeconds-$longStart
        if(-not $long.ContainsKey('timings')){throw 'long_timings_unavailable'}
        $longRecord=@{timings=$long.timings;tokensEvaluated=$long.tokens_evaluated;tokensPredicted=$long.tokens_predicted;countedInputTokens=$bestCount;requestWallSeconds=$row.longRequestWallSeconds}
        foreach($key in @('stop_type','stopped_eos','stopped_word','stopped_limit','truncated')){if($long.ContainsKey($key)){$longRecord[$key]=$long[$key]}}
        Write-NewJson $longRecord (Join-Path $runRoot 'long-timings.json')
        if([int]$long.tokens_evaluated -ne $bestCount){throw 'Long prompt server token count differs from the tokenizer count; review before comparing.'}
        $row.longPromptTokens=$long.timings.prompt_n;$row.longGeneratedTokens=$long.timings.predicted_n
        $row.longPromptTokensPerSecond=$long.timings.prompt_per_second;$row.longGenerationTokensPerSecond=$long.timings.predicted_per_second
        $row.longGenerationRateStatus='multi-token-measurement'
        if([int]$long.timings.predicted_n -le 1 -or [double]$long.timings.predicted_ms -le 0.1){
            $row.longGenerationTokensPerSecond=$null;$row.longGenerationRateStatus='insufficient-tokens-or-timing-resolution'
        }
        if($longPromptSpec.minimumDecodeTokens -gt 0){
            $row.longDecodeCoverageStatus=if([int]$long.timings.predicted_n -ge $longPromptSpec.minimumDecodeTokens -and [double]$long.timings.predicted_ms -gt 0.1){'met'}else{'insufficient-output-or-timing-resolution'}
        }
        $script:phase='after_long';$afterLong=Sample-Now -Force
        $row.afterLongWorkingSetBytes=$afterLong.workingSetBytes;$row.afterLongPrivateBytes=$afterLong.privateBytes
        }
        $row.outcome='completed'
        if($row.longDecodeCoverageStatus -eq 'insufficient-output-or-timing-resolution'){
            $row.outcome='completed-decode-coverage-insufficient'
            $row.reason='Requests completed, but long-input decode coverage did not reach the planned minimum tokens and timing resolution.'
        }
    }catch{
        $row.reason=$_.Exception.Message
        $row.outcome=if($row.reason -match 'memory_floor'){'stopped-low-memory'}elseif($row.reason -match 'deadline|canceled|cancelled'){'stopped-deadline'}else{'failed'}
        Write-Warning "$($profile.id): $($row.outcome): $($row.reason)"
    }finally{
        if($script:server){$script:server.Dispose();$script:server=$null}
        $client.Dispose();$script:samples.Dispose();$script:samples=$null
        $row.availableAfterBytes=(Read-Memory).availableBytes
        if(-not [double]::IsPositiveInfinity($script:minimumAvailable)){$row.minimumSampledAvailableBytes=$script:minimumAvailable}
        $lines=@(foreach($log in @('stdout.log','stderr.log')){if(Test-Path -LiteralPath (Join-Path $runRoot $log)){Get-Content -LiteralPath (Join-Path $runRoot $log)}})
        $evidence=@($lines | Where-Object {$_ -match 'buffer size|\bKV\b|\bRS\b|compute|mmap|n_ctx|n_batch|n_ubatch|flash_attn|warning|error|checkpoint|padding'})
        $evidence | Set-Content -LiteralPath (Join-Path $runRoot 'allocation-lines.txt') -Encoding utf8
        $allocations=Read-NativeAllocations $lines
        foreach($field in $allocations.values.Keys){$row[$field]=$allocations.values[$field]}
        $row.allocationCaptureStatus=$allocations.allocationCaptureStatus
        $row.allocationCaptureIssues=if($allocations.issues.Count){$allocations.issues -join '; '}else{$null}
        $row.repackCaptureStatus=$allocations.componentStatus.repackMiB
        if($row.outcome -eq 'completed' -and $allocations.issues.Count -gt 0){
            $row.outcome='completed-inference-allocation-incomplete';$row.reason=$row.allocationCaptureIssues
        }
        Write-NewJson $row (Join-Path $runRoot 'summary.json')
        $results.Add([pscustomobject]$row)
        $results | Export-Csv -LiteralPath (Join-Path $sessionRoot 'results.csv') -NoTypeInformation -Encoding utf8
    }
    if($row.outcome -ne 'completed'){Write-Warning 'Sequence stopped. Review this result before any further run; nothing is retried.';break}
    # Let the owned server exit before the next profile. No other application is closed.
    Start-Sleep -Seconds 3
}
}finally{
    if($script:server){$script:server.Dispose()}
    if($script:samples){$script:samples.Dispose()}
    Write-NewJson @{sessionId=$SessionId;endedUtc=[DateTimeOffset]::UtcNow.ToString('o');completedProfiles=$results.Count;
        requestedProfiles=$Profiles;note='Raw allocation sizes are not resident memory. One run per profile; no stability or minimum-RAM claim.'} (Join-Path $sessionRoot 'session-end.json')
}
Write-Host "Finished. Review $sessionRoot before changing any settings or starting another session."
