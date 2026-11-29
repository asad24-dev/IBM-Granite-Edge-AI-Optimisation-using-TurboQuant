Set-StrictMode -Version Latest

# The lock file is deliberately retained: removing it would allow a second
# process to create a different lock while another process holds the old one.
function Invoke-WithSessionLock {
    param([Parameter(Mandatory)][string] $SessionDirectory,
          [Parameter(Mandatory)][scriptblock] $Action)
    if (-not (Test-Path -LiteralPath $SessionDirectory -PathType Container)) {
        throw 'The session directory must already exist.'
    }
    $lockPath = Join-Path $SessionDirectory '.session.lock'
    $lock = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::OpenOrCreate,
        [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    try { & $Action } finally { $lock.Dispose() }
}

function Start-GraniteSessionOwnership {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string] $SessionDirectory,
          [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$')][string] $RunId,
          [Parameter(Mandatory)][ValidateSet(2048, 4096)][int] $ContextTokens)
    Invoke-WithSessionLock $SessionDirectory {
        $marker = Join-Path $SessionDirectory 'active-session.json'
        if (Test-Path -LiteralPath $marker) {
            throw 'An active or interrupted session already exists. Verify its owner before recovery.'
        }
        $session = [ordered]@{
            schemaVersion = 1
            runId = $RunId
            ownerId = [guid]::NewGuid().ToString('D')
            contextTokens = $ContextTokens
            createdUtc = [DateTimeOffset]::UtcNow.ToString('o')
        }
        $json = $session | ConvertTo-Json -Compress
        $stream = [System.IO.File]::Open($marker, [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
        try {
            $writer = [System.IO.StreamWriter]::new($stream, [System.Text.UTF8Encoding]::new($false))
            try { $writer.Write($json); $writer.Flush() } finally { $writer.Dispose() }
        } finally { $stream.Dispose() }
        [pscustomobject]$session
    }
}

function Stop-GraniteSessionOwnership {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string] $SessionDirectory,
          [Parameter(Mandatory)][string] $RunId,
          [Parameter(Mandatory)][guid] $OwnerId)
    Invoke-WithSessionLock $SessionDirectory {
        $marker = Join-Path $SessionDirectory 'active-session.json'
        if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) { throw 'No active session was found.' }
        $session = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
        $parsedOwner = [guid]::Empty
        if ($session.schemaVersion -ne 1 -or $session.runId -cne $RunId -or
            -not [guid]::TryParse([string]$session.ownerId, [ref]$parsedOwner) -or $parsedOwner -ne $OwnerId) {
            throw 'Session identity does not match. The active session was left unchanged.'
        }
        [System.IO.File]::Delete($marker)
        $session
    }
}

Export-ModuleMember -Function Start-GraniteSessionOwnership, Stop-GraniteSessionOwnership
