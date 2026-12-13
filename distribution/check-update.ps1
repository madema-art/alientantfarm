# Run against a temporary installation on the CI runner. No real network calls.
param(
    [Parameter(Mandatory=$true)][string]$Package,
    [Parameter(Mandatory=$true)][string]$Destination
)
$ErrorActionPreference = 'Stop'
$zipFile = (Resolve-Path -LiteralPath $Package).Path
$updater = Join-Path $Destination 'Update.ps1'
$sidecar = Join-Path $Destination 'example-player-file.txt'
if (Test-Path -LiteralPath $sidecar) { throw 'Expected a clean test directory.' }
Set-Content -LiteralPath $sidecar -Value 'preserve me'

function Invoke-RestMethod {
    param($Uri, $Headers)
    return @{ assets = @(@{
        name = 'AlienAntFarm-Windows-x64.zip'
        id = 123
        digest = "sha256:$mockDigest"
    }) }
}

function Invoke-WebRequest {
    param([switch]$UseBasicParsing, $Uri, $Headers, $OutFile)
    if ($Uri -ne 'https://api.github.com/repos/madema-art/alientantfarm/releases/assets/123') {
        throw 'Wrong asset URL.'
    }
    Copy-Item -LiteralPath $zipFile -Destination $OutFile
}

$mockDigest = '0' * 64
try {
    & $updater -NoDesktop
    throw 'Accepted a bad checksum.'
} catch {
    if ($_.Exception.Message -notlike 'Download checksum mismatch*') { throw }
}
$mockDigest = (Get-FileHash -LiteralPath $zipFile).Hash
& $updater -NoDesktop
if ((Get-Content -LiteralPath $sidecar) -ne 'preserve me') { throw 'Lost player data.' }
