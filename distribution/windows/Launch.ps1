# Stable entry point. Only active.txt changes when a candidate passes preflight.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$pointer = Join-Path $root 'active.txt'
$gate = New-Object Threading.Mutex($false,'Global\AlienAntFarm.Install')
try {
    try { $locked = $gate.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked -or (Get-Process AlienAntFarm -ErrorAction SilentlyContinue)) { return }
    $current = $root
    if (Test-Path -LiteralPath $pointer) {
        $key = [IO.File]::ReadAllText($pointer).Trim()
        if ($key -match '^build-[a-f0-9]{32}$') {
            $folder = Join-Path $root $key
            if (Test-Path -LiteralPath "$folder\AlienAntFarm.exe") { $current = $folder }
        }
    }
    $next = $current
    try {
        $candidate = & (Join-Path $current 'Update.ps1') -Root $root
        if ($candidate) { $next = $candidate }
    } catch { Write-Verbose 'Update unavailable' }
    if (Get-Process AlienAntFarm -ErrorAction SilentlyContinue) { return }
    try {
        Start-Process -FilePath "$next\AlienAntFarm.exe" -WorkingDirectory $next
    } catch {
        if ($next -eq $current) { throw }
        if ($current -eq $root) { [IO.File]::Delete($pointer) }
        else { [IO.File]::WriteAllText($pointer,(Split-Path $current -Leaf)) }
        Start-Process -FilePath "$current\AlienAntFarm.exe" -WorkingDirectory $current
    }
} finally {
    if ($locked) { $gate.ReleaseMutex() }
    $gate.Dispose()
}
