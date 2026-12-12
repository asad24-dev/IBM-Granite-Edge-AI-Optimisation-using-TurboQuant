#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$WorkRoot,
    [string]$SessionId,
    [ValidateSet('Q2-8192','Q3-8192')][string[]]$Profiles=@('Q2-8192','Q3-8192'),
    [switch]$RequireFreshRestart,
    [switch]$ValidateOnly
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $IsWindows){throw 'This power guard requires Windows.'}
$runner=Join-Path $PSScriptRoot 'Invoke-NativeMemoryStudy.ps1'
$runnerHash=(Get-FileHash -LiteralPath $runner -Algorithm SHA256).Hash
if($runnerHash -ne 'E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE'){
    throw 'The frozen diagnostic revision differs; review this wrapper before running.'
}
$WorkRoot=[IO.Path]::GetFullPath($WorkRoot)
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
$guard=$null
$record=[ordered]@{
    sessionId=$SessionId;wrapperSha256=(Get-FileHash -LiteralPath $PSCommandPath).Hash
    runnerSha256=$runnerHash;startedUtc=[DateTimeOffset]::UtcNow.ToString('o')
    request='ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED on a dedicated thread'
    scope='Prevents automatic idle sleep/display-off while held; does not override lid closure, explicit sleep, critical battery or system policy.'
    released=$false
}
try{
    $guard=[GraniteNativeStudy.IdleSleepGuard]::new()
    if($ValidateOnly){Write-Output 'Power guard acquired; validation starts no models and writes no run record.'}
    else{
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($recordPath))|Out-Null
        [IO.File]::WriteAllText($recordPath,($record|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
        Write-Host 'Idle sleep/display request active. Keep the lid open and the charger connected.'
        & $runner -Action Run -WorkRoot $WorkRoot -SessionId $SessionId -Profiles $Profiles `
            -LongPromptWorkload notes-explanation -LongPromptDeadlineSeconds 900 -RequireFreshRestart:$RequireFreshRestart
    }
}finally{
    try{
        if($guard){$guard.Dispose();$record.released=$true;Write-Host 'Power guard released.'}
    }finally{
        if($recordPath -and (Test-Path -LiteralPath $recordPath)){
            $record.endedUtc=[DateTimeOffset]::UtcNow.ToString('o')
            [IO.File]::WriteAllText($recordPath,($record|ConvertTo-Json -Depth 5)+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
        }
    }
}
