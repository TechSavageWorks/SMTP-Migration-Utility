<#
.SYNOPSIS
    Proves on the published release, without the signing service, that a signed
    build reuses its signed scripts: unchanged scripts need no signature, a
    changed one needs exactly one, and a program without usable copies stops the
    build instead of signing everything again. No file is left changed.
#>
param(
    [Parameter(Mandatory = $true)][string[]]$Files,
    [Parameter(Mandatory = $true)][string]$Repository,
    [Parameter(Mandatory = $true)][string]$Asset
)
$ErrorActionPreference = 'Stop'
$restore = Join-Path $PSScriptRoot 'Restore-SignedScripts.ps1'
$Files = @($Files | ForEach-Object { (Resolve-Path -LiteralPath $_).ProviderPath })
$common = @{ Files = $Files; Repository = $Repository; Asset = $Asset; CheckOnly = $true }

$before = @(& $restore @common)
Write-Host "PASS  $($Files.Count - $before.Count) of $($Files.Count) scripts are reused; the others changed since the release."

$file = @($Files | Where-Object { $before -notcontains $_ })[0]
if (-not $file) { throw 'Not one script can be reused.' }
$bytes = [IO.File]::ReadAllBytes($file)
try {
    [IO.File]::WriteAllBytes($file, [byte[]]($bytes + [Text.Encoding]::ASCII.GetBytes("# changed`r`n")))
    $after = @(& $restore @common)
}
finally { [IO.File]::WriteAllBytes($file, $bytes) }
if ($after.Count -ne $before.Count + 1 -or $after -notcontains $file) { throw "A changed script was not singled out: $($after -join ', ')" }
Write-Host "PASS  a change to $(Split-Path -Leaf $file) needs one signature more."

$tag = & gh api "repos/$Repository/releases/latest" --jq .tag_name
if ($LASTEXITCODE -ne 0) { throw 'The latest release could not be read' }
$stopped = $null
try { $null = & $restore @common -Program (Join-Path $PSHOME 'powershell.exe') -Tag $tag } catch { $stopped = "$_" }
if ($stopped -notlike 'Nothing was signed.*') { throw "A program without signed copies did not stop the build: $stopped" }
Write-Host 'PASS  without usable copies the build stops before it signs.'
$global:LASTEXITCODE = 0
