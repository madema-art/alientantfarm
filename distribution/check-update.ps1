param([string]$Package,[string]$Destination)
$ErrorActionPreference = 'Stop'
$launch = Join-Path $Destination 'Launch.ps1'
$pointer = Join-Path $Destination 'active.txt'
$fixture = Join-Path $env:RUNNER_TEMP 'candidate'
Expand-Archive -LiteralPath $Package -DestinationPath $fixture
$payload = "$fixture.zip"
$sha = 'a' * 40
$script:mode = 'offline'
$script:tag = 'v4.0.0'
$save = Join-Path $env:APPDATA 'Godot\app_userdata\Alien Ant Farm'
[void][IO.Directory]::CreateDirectory($save)
foreach ($file in 'habitat-4.aaf','habitat-4.aaf.bak','habitat-4.aaf.v1','preferences.cfg') {
    if (Test-Path "$save\$file") { throw 'Require disposable runner profile' }
    [IO.File]::WriteAllText("$save\$file","preserve-$file")
}

# Replace only the network transport in this disposable installation.
@'
function Receive-Package($id,$path) {
    $record.downloads++
    if ($mode -eq 'development') { Copy-Item $Package $path; return }
    if ($mode -eq 'failure') { throw 'Disconnected' }
    Copy-Item $payload $path
}
'@ | Set-Content "$Destination\Transfer.ps1"
Copy-Item "$Destination\Transfer.ps1" "$fixture\Transfer.ps1" -Force
$record = @{downloads=0; checks=0; started=''}
function Prepare-Payload {
    [IO.File]::WriteAllText("$fixture\version.txt",$tag.Substring(1))
    [IO.File]::WriteAllText("$fixture\stable.txt",$sha)
    $lines = foreach ($file in Get-ChildItem $fixture -File) {
        if ($file.Name -ne 'checksums.sha256') {
            (Get-FileHash $file.FullName).Hash + '  ' + $file.Name
        }
    }
    $lines | Set-Content "$fixture\checksums.sha256" -Encoding Ascii
    Compress-Archive "$fixture\*" $payload -Force
}
function Invoke-RestMethod($Uri,$Headers,$TimeoutSec,$MaximumRedirection) {
    if ($Uri -like '*/compare/*') {
        return @{status=$(if ($mode -eq 'unmerged') {'diverged'} else {'ahead'}); base_commit=@{sha=$sha}}
    }
    $record.checks++
    if ($mode -eq 'offline') { throw 'Offline' }
    $digest = (Get-FileHash $payload).Hash
    if ($mode -eq 'development') { $digest = (Get-FileHash $Package).Hash }
    if ($mode -eq 'bad') { $digest = '0'*64 }
    return @{draft=($mode -eq 'draft'); prerelease=($mode -eq 'preview'); published_at='today'
        tag_name=$tag; assets=@(@{id=1;name='AlienAntFarm-Windows-x64.zip';state='uploaded';digest="sha256:$digest"})}
}
function Get-Process($Name,$ErrorAction) {
    if ($mode -eq 'busy') { return 1 }
}
function Start-Process($FilePath,$WorkingDirectory,$ArgumentList,[switch]$PassThru) {
    if ($PassThru) {
        if ($mode -eq 'broken') { throw 'Failed preflight' }
        return Microsoft.PowerShell.Management\Start-Process -FilePath $FilePath -WorkingDirectory $WorkingDirectory -ArgumentList $ArgumentList -PassThru
    }
    if ($mode -eq 'rollback' -and $WorkingDirectory -ne $Destination) { throw 'Cannot start' }
    $record.started = $WorkingDirectory
}
function Run-Case($scenario,$expected) {
    $mode = $scenario
    $record.started = ''
    & $launch
    if ($record.started -ne $expected) { throw "Wrong launch in $scenario - $($record.started)" }
    Write-Host "Passed $scenario"
}
Prepare-Payload
Run-Case busy ''
if ($record.checks) { throw 'Checked while playing' }
foreach ($scenario in 'offline','draft','preview','unmerged') { Run-Case $scenario $Destination }
$tag='v0.0.1'
Run-Case older $Destination
if ($record.downloads) { throw 'Unexpected download' }
$tag='v4.0.0'
foreach ($scenario in 'development','failure','bad','broken','rollback') {
    $before = $record.downloads
    Run-Case $scenario $Destination
    if ($record.downloads -ne $before+1) { throw "Did not exercise $scenario" }
    if (Test-Path $pointer) { throw 'Replaced valid version' }
}
# Interrupted extraction and pointer write must be invisible to startup.
$orphan = Join-Path $Destination ('build-' + ('1'*32))
[void][IO.Directory]::CreateDirectory($orphan)
Set-Content "$orphan.tmp" 'partial'
Run-Case offline $Destination
$mode='success'
& $launch
$first = Join-Path $Destination ([IO.File]::ReadAllText($pointer))
if ($record.started -ne $first) { throw 'Did not switch versions' }
$before = $record.downloads
Run-Case current $first
if ($before -ne $record.downloads) { throw 'Redownloaded current' }
$tag='v4.0.1'
Prepare-Payload
& $launch
$second = Join-Path $Destination ([IO.File]::ReadAllText($pointer))
if ($first -eq $second -or $record.started -ne $second) { throw 'Second update failed' }
Run-Case offline $second
# An interrupted later install must retain the last successful update, not revert to the bootstrap.
Set-Content "$orphan.tmp" $orphan
Copy-Item "$first\AlienAntFarm.pck" $orphan
Run-Case offline $second
if ([IO.File]::ReadAllText("$Destination\previous.txt") -ne (Split-Path $first -Leaf)) {
    throw 'Lost previous build pointer'
}
foreach ($file in 'habitat-4.aaf','habitat-4.aaf.bak','habitat-4.aaf.v1','preferences.cfg') {
    if ([IO.File]::ReadAllText("$save\$file") -ne "preserve-$file") { throw 'Changed player data' }
}
