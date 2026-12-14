param([Parameter(Mandatory=$true)][string]$Root)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$api = 'https://api.github.com/repos/madema-art/alientantfarm'
$headers = @{Accept='application/vnd.github+json'}
$secret = Join-Path $env:LOCALAPPDATA 'AlienAntFarm\github.xml'
if ($env:GH_TOKEN) { $headers.Authorization = "Bearer $env:GH_TOKEN" }
elseif (Test-Path -LiteralPath $secret) {
    $credential = Import-Clixml -LiteralPath $secret
    $headers.Authorization = 'Bearer ' + $credential.GetNetworkCredential().Password
}
$name = 'AlienAntFarm-Windows-x64.zip'
$dialog = $null
$stage = $null
$committing = $false

function Show-Transfer {
    Add-Type -AssemblyName System.Windows.Forms
    $form = New-Object Windows.Forms.Form
    $form.Text = 'Alien Ant Farm'
    $form.Icon = New-Object Drawing.Icon("$Root\AlienAntFarm.ico")
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.ControlBox = $false
    $form.ClientSize = New-Object Drawing.Size(380,104)
    $form.BackColor = [Drawing.Color]::FromArgb(7,24,37)
    $form.ForeColor = [Drawing.Color]::FromArgb(135,239,217)
    $label = New-Object Windows.Forms.Label
    $label.Font = New-Object Drawing.Font('Segoe UI',12)
    $label.SetBounds(21,18,345,34)
    $label.Text = "Downloading Alien Ant Farm   $tag"
    $bar = New-Object Windows.Forms.ProgressBar
    $bar.SetBounds(24,63,332,10)
    $bar.Style = 'Marquee'
    $form.Controls.Add($label)
    $form.Controls.Add($bar)
    $form.Show()
    $form.Refresh()
    return $form
}

. "$PSScriptRoot\Transfer.ps1"

function Test-Candidate($folder) {
    $process = Start-Process "$folder\AlienAntFarm.exe" -WorkingDirectory $folder -ArgumentList '--headless','--','--smoke' -PassThru
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!$process.WaitForExit(50) -and $timer.ElapsedMilliseconds -lt 25000) {
        [Windows.Forms.Application]::DoEvents()
    }
    if (!$process.HasExited) {
        $process.Kill()
        $process.WaitForExit()
        throw 'Preflight timeout'
    }
    if ($process.ExitCode -ne 0) { throw 'Preflight failed' }
}

try {
    $release = Invoke-RestMethod "$api/releases/latest" -Headers $headers -TimeoutSec 3 -MaximumRedirection 0
    $tag = $release.tag_name
    if ($release.draft -or $release.prerelease -or !$release.published_at -or
        $tag -cnotmatch '^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$') { return }
    $version = $tag.Substring(1)
    if ([version]$version -le [version]([IO.File]::ReadAllText("$PSScriptRoot\version.txt").Trim())) { return }
    $assets = @($release.assets | Where-Object { $_.name -ceq $name -and $_.state -eq 'uploaded' })
    if ($assets.Count -ne 1 -or $assets[0].digest -notmatch '^sha256:([a-f0-9]{64})$') { return }
    $expected = $Matches[1]
    $comparison = Invoke-RestMethod "$api/compare/$tag...main" -Headers $headers -TimeoutSec 5 -MaximumRedirection 0
    if ($comparison.status -notin 'ahead','identical' -or $comparison.base_commit.sha -notmatch '^[a-f0-9]{40}$') { return }
    if (Get-Process AlienAntFarm -ErrorAction SilentlyContinue) { return }
    $key = 'build-' + [guid]::NewGuid().ToString('N')
    $stage = Join-Path $Root $key
    $zip = "$stage.zip"
    $dialog = Show-Transfer
    Receive-Package ([long]$assets[0].id) $zip
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $expected) { throw 'Corrupt archive' }
    $dialog.Controls[0].Text = "Installing Alien Ant Farm   $tag"
    $dialog.Refresh()
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$stage)
    if ([IO.File]::ReadAllText("$stage\stable.txt").Trim() -ne $comparison.base_commit.sha -or
        [IO.File]::ReadAllText("$stage\version.txt").Trim() -cne $version) { throw 'Wrong release' }
    $seen = @{}
    foreach ($line in Get-Content -LiteralPath "$stage\checksums.sha256") {
        if ($line -notmatch '^([a-f0-9]{64})  ([a-zA-Z0-9_-]+\.[a-z0-9]+)$') { throw 'Invalid manifest' }
        $file = $Matches[2]
        if ((Get-FileHash -LiteralPath "$stage\$file").Hash -ne $Matches[1]) { throw 'Damaged payload' }
        $seen[$file] = $true
    }
    foreach ($file in 'AlienAntFarm.exe','AlienAntFarm.pck','Update.ps1','Transfer.ps1','version.txt','stable.txt') {
        if (!$seen.ContainsKey($file)) { throw 'Incomplete package' }
    }
    if (Get-Process AlienAntFarm -ErrorAction SilentlyContinue) { return }
    Test-Candidate $stage
    if (Get-Process AlienAntFarm -ErrorAction SilentlyContinue) { return }
    $pointer = Join-Path $Root 'active.txt'
    $temp = "$stage.tmp"
    [IO.File]::WriteAllText($temp,$key)
    $committing = $true
    if ([IO.File]::Exists($pointer)) { [IO.File]::Replace($temp,$pointer,"$Root\previous.txt") }
    else { [IO.File]::Move($temp,$pointer) }
    return $stage
} finally {
    if ($dialog) { $dialog.Dispose() }
    if ($stage) {
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
        if (!$committing) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
