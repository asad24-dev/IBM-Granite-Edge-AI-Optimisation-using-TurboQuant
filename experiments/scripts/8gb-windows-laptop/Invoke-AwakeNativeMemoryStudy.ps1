#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$WorkRoot,
    [string]$SessionId,
    [ValidateSet('Q2-4096','Q3-4096','Q2-8192','Q3-8192')][string[]]$Profiles=@('Q2-8192','Q3-8192'),
    [ValidateRange(10,1800)][int]$LongPromptDeadlineSeconds,
    [string]$RunManifestPath,
    [switch]$RequireFreshRestart,
    [switch]$ValidateOnly
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $IsWindows){throw 'This power guard requires Windows.'}
function Get-AwakeStudySettings([string[]]$SelectedProfiles,[int]$Deadline) {
    if($SelectedProfiles.Count -eq 0 -or @($SelectedProfiles | Select-Object -Unique).Count -ne $SelectedProfiles.Count){
        throw 'Supply at least one profile, without duplicates.'
    }
    $contexts=@($SelectedProfiles | ForEach-Object {
        if($_ -notmatch '^Q[23]-(4096|8192)$'){throw 'Unsupported awake-study profile.'}
        [int]$Matches[1]
    } | Select-Object -Unique)
    if($contexts.Count -ne 1){throw 'Use one context size per awake-study session.'}
    if($Deadline -eq 0){$Deadline=if($contexts[0] -eq 4096){360}else{900}}
    return @{context=$contexts[0];deadline=$Deadline}
}
function Assert-RepetitionManifest($Manifest,[string]$RunId,[string[]]$SelectedProfiles,[int]$Deadline,[string]$RunnerHash,[string]$LauncherHash) {
    if($Manifest.status -cne 'planned-not-run' -or $Manifest.classification -cne 'native-4k-repetition' -or
       $Manifest.run_id -cne $RunId -or $SelectedProfiles.Count -ne 1 -or
       $Manifest.runtime.profile -cne $SelectedProfiles[0] -or $Manifest.runtime.context_tokens -ne 4096){
        throw 'Run ID, profile or status differs from the planned 4K repetition.'
    }
    if($Manifest.tool.sha256 -cne $RunnerHash -or $Manifest.tool.launcher.sha256 -cne $LauncherHash){
        throw 'Repetition tool hash differs from the planned revision.'
    }
    if($Manifest.requests.long.deadline_seconds -ne $Deadline -or $Deadline -ne 360 -or
       $Manifest.requests.long.workload -cne 'notes-explanation' -or
       $Manifest.procedure.restart_before_each_session -ne $true -or $Manifest.procedure.settling_seconds -ne 180){
        throw 'Repetition deadline, workload or restart procedure differs from the protocol.'
    }
}
function Assert-RepetitionInputs($Manifest,[string]$Root) {
    $prepared=Get-Content -LiteralPath (Join-Path $Root 'prepared.json') -Raw | ConvertFrom-Json -AsHashtable
    $server=@($prepared.runtimeFiles | Where-Object name -ceq 'llama-server.exe')
    if($server.Count -ne 1 -or $server[0].sha256 -cne $Manifest.runtime.server_sha256 -or
       $prepared.sourceCommit -cne $Manifest.runtime.source_commit){throw 'Prepared runtime differs from the repetition manifest.'}
    $model=$Manifest.runtime.profile.Split('-')[0]
    if($prepared.models[$model].sha256 -cne $Manifest.model.sha256 -or $prepared.models[$model].bytes -ne $Manifest.model.bytes){
        throw 'Prepared model differs from the repetition manifest.'
    }
    $capturePath=Join-Path $Root ('captured-settings/'+$Manifest.runtime.profile+'.json')
    if((Get-FileHash -LiteralPath $capturePath -Algorithm SHA256).Hash -cne $Manifest.settings_capture.sha256){
        throw 'Captured runtime settings changed since repetition preparation.'
    }
    # The frozen runner checks all staged runtime hashes and model metadata again.
    # Do not read full model files here: that would affect the first-use condition.
}
function Assert-RepetitionBoot([DateTimeOffset]$BootUtc,[DateTimeOffset]$PreparedUtc,[DateTimeOffset]$NowUtc,$PriorBoots) {
    if($BootUtc -le $PreparedUtc){throw 'Use Windows Restart after the final repetition preparation.'}
    if(($NowUtc-$BootUtc).TotalSeconds -lt 180){throw 'Wait until at least three minutes after Windows boot before starting.'}
    foreach($priorBoot in $PriorBoots){
        if(([DateTimeOffset]$priorBoot).UtcTicks -eq $BootUtc.UtcTicks){throw 'This Windows boot already has a native-study attempt. Restart before another repetition.'}
    }
}
$settings=Get-AwakeStudySettings $Profiles $LongPromptDeadlineSeconds
$LongPromptDeadlineSeconds=$settings.deadline
$runner=Join-Path $PSScriptRoot 'Invoke-NativeMemoryStudy.ps1'
$runnerHash=(Get-FileHash -LiteralPath $runner -Algorithm SHA256).Hash
if($runnerHash -ne 'E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE'){
    throw 'The frozen diagnostic revision differs; review this wrapper before running.'
}
$WorkRoot=[IO.Path]::GetFullPath($WorkRoot)
$launcherHash=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
$manifest=$null;$manifestHash=$null
if($RunManifestPath){
    $manifest=Get-Content -LiteralPath $RunManifestPath -Raw | ConvertFrom-Json -AsHashtable
    Assert-RepetitionManifest $manifest $SessionId $Profiles $LongPromptDeadlineSeconds $runnerHash $launcherHash
    Assert-RepetitionInputs $manifest $WorkRoot
    if(-not $RequireFreshRestart){throw 'Planned repetitions require -RequireFreshRestart.'}
    $manifestHash=(Get-FileHash -LiteralPath $RunManifestPath -Algorithm SHA256).Hash
}
$recordPath=$null
if(-not $ValidateOnly){
    if($SessionId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,99}$'){throw 'Supply a simple, new session ID.'}
    if(Test-Path -LiteralPath (Join-Path $WorkRoot "results/$SessionId")){throw 'Run ID already exists.'}
    $recordPath=Join-Path $WorkRoot "power-guards/$SessionId.json"
    if(Test-Path -LiteralPath $recordPath){throw 'Power-guard record already exists; use a new session ID.'}
}
if(-not ('GraniteNativeStudy.IdleSleepGuard' -as [type])){
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
namespace GraniteNativeStudy {
    public static class PowerStatus {
        [StructLayout(LayoutKind.Sequential)] private struct Status {
            public byte ACLineStatus, BatteryFlag, BatteryLifePercent, SystemStatusFlag;
            public uint BatteryLifeTime, BatteryFullLifeTime;
        }
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetSystemPowerStatus(out Status status);
        public static byte ReadACLineStatus() {
            Status status;
            if (!GetSystemPowerStatus(out status)) throw new System.ComponentModel.Win32Exception();
            return status.ACLineStatus;
        }
    }
    public sealed class IdleSleepGuard : IDisposable {
        [DllImport("kernel32.dll")]
        private static extern uint SetThreadExecutionState(uint flags);
        private readonly ManualResetEvent ready = new ManualResetEvent(false);
        private readonly ManualResetEvent release = new ManualResetEvent(false);
        private readonly Thread thread;
        private Exception failure;
        private bool disposed;
        public IdleSleepGuard() {
            thread = new Thread(Hold) { IsBackground = true, Name = "NativeStudyIdleSleepGuard" };
            thread.Start();
            ready.WaitOne();
            if (failure != null) { Dispose(); throw new InvalidOperationException("Windows rejected the idle-sleep request.", failure); }
        }
        private void Hold() {
            uint previous = SetThreadExecutionState(0x80000003u); // CONTINUOUS | SYSTEM | DISPLAY
            if (previous == 0) { failure = new InvalidOperationException("SetThreadExecutionState returned zero."); ready.Set(); return; }
            ready.Set();
            try { release.WaitOne(); }
            finally {
                if (SetThreadExecutionState(previous | 0x80000000u) == 0)
                    failure = new InvalidOperationException("Could not restore the guard thread's execution state.");
            }
        }
        public void Dispose() {
            if (disposed) return;
            disposed = true;
            release.Set(); thread.Join();
            ready.Dispose(); release.Dispose();
            if (failure != null) throw new InvalidOperationException("Power-guard operation failed.", failure);
        }
    }
}
'@
}
$guard=$null;$sessionLock=$null;$recordOwned=$false
$record=[ordered]@{
    sessionId=$SessionId;wrapperSha256=$launcherHash
    runnerSha256=$runnerHash;startedUtc=[DateTimeOffset]::UtcNow.ToString('o')
    profiles=$Profiles;longPromptWorkload='notes-explanation';longPromptDeadlineSeconds=$LongPromptDeadlineSeconds
    manifestSha256=$manifestHash;state='starting'
    request='ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED on a dedicated thread'
    scope='Prevents automatic idle sleep/display-off while held; does not override lid closure, explicit sleep, critical battery or system policy.'
    released=$false
}
try{
    if(-not $ValidateOnly){
        # Hold an exclusive local lock through cleanup; never stop another study.
        $sessionLock=[IO.File]::Open((Join-Path $WorkRoot 'native-study.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        if($manifest){
            $boot=([DateTimeOffset](Get-CimInstance Win32_OperatingSystem).LastBootUpTime).ToUniversalTime()
            $priorBoots=@(
                foreach($file in Get-ChildItem -LiteralPath (Join-Path $WorkRoot 'results') -Filter environment.json -Recurse -File){
                    $prior=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -AsHashtable
                    $prior.os.LastBootUpTime
                }
                if(Test-Path -LiteralPath (Join-Path $WorkRoot 'power-guards')){
                    foreach($file in Get-ChildItem -LiteralPath (Join-Path $WorkRoot 'power-guards') -Filter '*.json' -File){
                        $prior=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -AsHashtable
                        if($prior.ContainsKey('lastBootUtc')){$prior.lastBootUtc}
                    }
                }
            )
            $preparedUtc=[DateTimeOffset]$manifest.prepared_utc
            foreach($inputFile in @($PSCommandPath,$RunManifestPath)){
                $modified=[DateTimeOffset](Get-Item -LiteralPath $inputFile).LastWriteTimeUtc
                if($modified -gt $preparedUtc){$preparedUtc=$modified}
            }
            Assert-RepetitionBoot $boot $preparedUtc ([DateTimeOffset]::UtcNow) $priorBoots
            $ac=[GraniteNativeStudy.PowerStatus]::ReadACLineStatus()
            if($ac -ne 1){throw 'Repetitions require confirmed AC power. Connect the charger before starting.'}
            $record.lastBootUtc=$boot.ToString('o');$record.bootToStartSeconds=([DateTimeOffset]::UtcNow-$boot).TotalSeconds
            $record.acLineStatus=$ac
            $record.activePowerScheme=(@(& powercfg.exe /GETACTIVESCHEME) -join ' ').Trim()
            if($LASTEXITCODE -ne 0){throw 'Could not record the active Windows power scheme.'}
        }
    }
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    if($ValidateOnly){Write-Output 'Power guard acquired; validation starts no models and writes no run record. Restart, boot-age and AC checks run only during execution.'}
    else{
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($recordPath))|Out-Null
        $recordStream=[IO.File]::Open($recordPath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
        $recordOwned=$true
        $recordWriter=[IO.StreamWriter]::new($recordStream,[Text.UTF8Encoding]::new($false))
        try{$recordWriter.WriteLine(($record|ConvertTo-Json -Depth 5))}finally{$recordWriter.Dispose()}
        Write-Host 'Idle sleep/display request active. Keep the lid open and the charger connected.'
        & $runner -Action Run -WorkRoot $WorkRoot -SessionId $SessionId -Profiles $Profiles `
            -LongPromptWorkload notes-explanation -LongPromptDeadlineSeconds $LongPromptDeadlineSeconds -RequireFreshRestart:$RequireFreshRestart
        $record.state='finished-review-required'
        if($manifest){
            $result=Get-Content -LiteralPath (Join-Path $WorkRoot "results/$SessionId/$($Profiles[0])/summary.json") -Raw | ConvertFrom-Json -AsHashtable
            if($result.outcome -cne 'completed' -or $result.longDecodeCoverageStatus -cne 'met'){
                throw 'Repetition did not complete with allocation and decode coverage. Retain the result and review before any further run.'
            }
        }
    }
}catch{
    $record.state='failed-review-required';$record.error=$_.Exception.Message
    throw
}finally{
    try{
        if($guard){$guard.Dispose();$record.released=$true;Write-Host 'Power guard released.'}
    }finally{
        try{
            if($recordOwned){
                $record.endedUtc=[DateTimeOffset]::UtcNow.ToString('o')
                [IO.File]::WriteAllText($recordPath,($record|ConvertTo-Json -Depth 5)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
            }
        }finally{if($sessionLock){$sessionLock.Dispose()}}
    }
}
