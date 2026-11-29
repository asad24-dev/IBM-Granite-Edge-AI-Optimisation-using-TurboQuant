$ErrorActionPreference = 'Stop'
$module = Join-Path $PSScriptRoot '../../../scripts/testing/8gb/SessionOwnership.psm1'
Import-Module $module -Force
$testDirectory = Join-Path ([System.IO.Path]::GetTempPath()) ('granite-session-test-' + [guid]::NewGuid().ToString('N'))
[void][System.IO.Directory]::CreateDirectory($testDirectory)
function Assert-Throws([scriptblock] $Action) {
    try { & $Action } catch { return }
    throw 'Expected an exception.'
}
try {
    $session = Start-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-001' -ContextTokens 2048
    Assert-Throws { Start-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-002' -ContextTokens 4096 }
    Assert-Throws { Stop-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-001' -OwnerId ([guid]::NewGuid()) }
    Assert-Throws { Stop-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-002' -OwnerId $session.ownerId }
    if (-not (Test-Path -LiteralPath (Join-Path $testDirectory 'active-session.json'))) { throw 'Mismatched owner removed the marker.' }
    $null = Stop-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-001' -OwnerId $session.ownerId
    Assert-Throws { Stop-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-001' -OwnerId $session.ownerId }
    Assert-Throws { Start-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId '../bad' -ContextTokens 2048 }
    Assert-Throws { Start-GraniteSessionOwnership -SessionDirectory $testDirectory -RunId 'TEST-003' -ContextTokens 1024 }
    Write-Output 'Session ownership checks passed.'
} finally {
    # The exact target was created above under the system temporary directory.
    Remove-Item -LiteralPath $testDirectory -Recurse -Force
}
