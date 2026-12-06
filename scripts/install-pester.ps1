<#
.SYNOPSIS
    Puts a pinned Pester into a writable cache and prints the path of its manifest.
.DESCRIPTION
    CI runs on self-hosted Windows runners whose service accounts have no NuGet
    provider and no interactive host. There, Install-Module (PowerShellGet 1.0.0.1)
    tries to bootstrap NuGet with a ShouldContinue prompt and fails with a
    NullReferenceException. This script skips PowerShellGet: it downloads the
    package from the PowerShell Gallery (the same source Install-Module uses),
    unpacks it under the runner tool cache (or %LOCALAPPDATA% outside CI) and
    reuses it on later runs. No admin rights are needed.

    Use:  Import-Module (& .\scripts\install-pester.ps1 -Version 5.6.1) -Force
#>
param([string]$Version = '5.6.1')

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$root = $env:RUNNER_TOOL_CACHE
if (-not $root) { $root = Join-Path $env:LOCALAPPDATA 'SmtpMigrationUtility\ci-tools' }
$dir = Join-Path $root "Pester\$Version"
$manifest = Join-Path $dir 'Pester.psd1'

if (-not (Test-Path -LiteralPath $manifest)) {
    $work = Join-Path ([IO.Path]::GetTempPath()) ("pester-$Version-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    try {
        $zip = Join-Path $work 'pester.zip'
        $url = "https://www.powershellgallery.com/api/v2/package/Pester/$Version"
        for ($try = 1; ; $try++) {
            try { Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip; break }
            catch { if ($try -ge 4) { throw }; Write-Host "Download failed ($($_.Exception.Message)); retrying"; Start-Sleep -Seconds (5 * $try) }
        }
        $unpacked = Join-Path $work 'Pester'
        Expand-Archive -LiteralPath $zip -DestinationPath $unpacked -Force
        $data = Import-PowerShellDataFile -LiteralPath (Join-Path $unpacked 'Pester.psd1')
        if ([string]$data.ModuleVersion -ne $Version) { throw "Downloaded Pester reports version $($data.ModuleVersion), expected $Version" }
        New-Item -ItemType Directory -Path (Split-Path $dir) -Force | Out-Null
        # Another job on the same machine may have finished first; keep whichever copy landed.
        try { Move-Item -LiteralPath $unpacked -Destination $dir } catch { if (-not (Test-Path -LiteralPath $manifest)) { throw } }
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Output $manifest
