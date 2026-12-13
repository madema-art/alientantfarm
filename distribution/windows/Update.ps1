[CmdletBinding()]
param([switch]$NoDesktop)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$headers = @{ Accept = 'application/vnd.github+json' }
if ($env:GH_TOKEN) { $headers.Authorization = "Bearer $env:GH_TOKEN" }
$api = 'https://api.github.com/repos/madema-art/alientantfarm/releases'
$release = Invoke-RestMethod -Uri "$api/latest" -Headers $headers
$name = 'AlienAntFarm-Windows-x64.zip'
$assets = @($release.assets | Where-Object { $_.name -eq $name })
if ($assets.Count -ne 1 -or $assets[0].digest -notmatch '^sha256:([0-9a-f]{64})$') {
    throw "Latest release is missing a verified Windows package."
}
$expected = $Matches[1]
$id = [long]$assets[0].id
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory($work)
try {
    $zip = Join-Path $work $name
    $headers.Accept = 'application/octet-stream'
    Invoke-WebRequest -UseBasicParsing -Uri "$api/assets/$id" -Headers $headers -OutFile $zip
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $expected) {
        throw "Download checksum mismatch. Installation unchanged."
    }
    $source = Join-Path $work 'game'
    Expand-Archive -LiteralPath $zip -DestinationPath $source
    & (Join-Path $source 'Install.ps1') -Destination $PSScriptRoot -NoDesktop:$NoDesktop
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force
}
