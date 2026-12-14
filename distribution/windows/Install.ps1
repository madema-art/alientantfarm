[CmdletBinding()]
param(
    [string]$Destination = 'D:\Alien Ant Farm',
    [switch]$NoDesktop
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Destination = [IO.Path]::GetFullPath($Destination)
if ($Destination.TrimEnd('\','/') -eq $PSScriptRoot) {
    throw "Run Install from the extracted ZIP. Use Update for an existing installation."
}
$gate = New-Object Threading.Mutex($false,'Global\AlienAntFarm.Install')
try {
try { $locked = $gate.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
if (!$locked) { throw 'Another installation is running.' }
if (Get-Process -Name AlienAntFarm -ErrorAction SilentlyContinue) {
    throw "Close Alien Ant Farm before installing an update."
}

# Validate every file before touching the installed game.
$files = @()
foreach ($line in Get-Content -LiteralPath (Join-Path $PSScriptRoot 'checksums.sha256')) {
    if ($line -notmatch '^([a-f0-9]{64})  ([a-zA-Z0-9_-]+\.[a-z0-9]+)$') {
        throw "Invalid checksum entry."
    }
    $expected, $file = $Matches[1], $Matches[2]
    if ((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $file) -Algorithm SHA256).Hash -ne $expected) {
        throw "Damaged package file $file. Download the ZIP again."
    }
    $files += $file
}
foreach ($file in 'AlienAntFarm.exe','AlienAntFarm.pck','AlienAntFarm.ico','Start-AlienAntFarm.bat','Update.ps1','Launch.ps1','Transfer.ps1','version.txt') {
    if ($file -notin $files) { throw "Missing package file $file." }
}
$files += 'checksums.sha256'
[void][IO.Directory]::CreateDirectory($Destination)
if ((Get-ChildItem -LiteralPath $Destination -Force) -and
    !((Test-Path -LiteralPath (Join-Path $Destination 'AlienAntFarm.exe')) -and
      (Test-Path -LiteralPath (Join-Path $Destination 'checksums.sha256')))) {
    throw "Choose an empty directory or an existing Alien Ant Farm installation."
}

# Keep other files in place and roll back changed files on a copy failure.
$backup = Join-Path $Destination ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory($backup)
$changed = @()
try {
    foreach ($file in $files) {
        $target = Join-Path $Destination $file
        if (Test-Path -LiteralPath $target) {
            Move-Item -LiteralPath $target -Destination $backup
        }
        $changed += $file
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $target
    }
} catch {
    foreach ($file in $changed) {
        $old = Join-Path $backup $file
        $target = Join-Path $Destination $file
        if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
        if (Test-Path -LiteralPath $old) { Move-Item -LiteralPath $old -Destination $target }
    }
    throw
}
Remove-Item -LiteralPath $backup -Recurse -Force
[IO.File]::Delete((Join-Path $Destination 'active.txt'))
if (!$NoDesktop) {
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut((Join-Path $desktop 'Alien Ant Farm.lnk'))
    $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $link.Arguments = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $Destination 'Launch.ps1') + '"'
    $link.WindowStyle = 7
    $link.WorkingDirectory = $Destination
    $link.IconLocation = (Join-Path $Destination 'AlienAntFarm.ico') + ',0'
    $link.Save()
    $bat = Join-Path $desktop 'Start-AlienAntFarm.bat'
    $cmd = '@call "' + (Join-Path $Destination 'Start-AlienAntFarm.bat').Replace('%','%%') + '"'
    Set-Content -LiteralPath $bat -Value $cmd -Encoding Default
}
Write-Host "Installed Alien Ant Farm in $Destination"
 } finally {
    if ($locked) { $gate.ReleaseMutex() }
    $gate.Dispose()
}
