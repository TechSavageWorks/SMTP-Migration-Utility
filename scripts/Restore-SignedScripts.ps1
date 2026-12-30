<#
.SYNOPSIS
    Puts the signed copies from the latest release in place of the scripts that
    have not changed since, and returns the scripts that still need a signature.

    Every signature counts toward the account's monthly allowance, so a file that
    is already signed is never signed again. The program carries its signed scripts
    byte for byte, so the published program is where they are read from. A copy is
    used only when it is the exact script plus a signature that Windows calls
    Valid, with a timestamp, from the expected signer.

    It stops before anything is signed when a script that has not changed since
    that release has no usable copy in it: then this check is broken, and signing
    everything again would hide that. -SignAll signs all of them on purpose.
    -CheckOnly changes no file.
#>
param(
    [Parameter(Mandatory = $true)][string[]]$Files,
    [Parameter(Mandatory = $true)][string]$Repository,
    [Parameter(Mandatory = $true)][string]$Asset,
    [string]$Signer = 'CN=James Paull, O=James Paull, L=New Bedford, S=ma, C=US',
    [string]$Program,
    [string]$Tag,
    [switch]$SignAll,
    [switch]$CheckOnly
)
$ErrorActionPreference = 'Stop'

function Invoke-Native([string]$Exe, [string[]]$Arguments) {
    # Native tools write to stderr; only their exit code says whether they failed.
    $ErrorActionPreference = 'Continue'
    $text = & $Exe @Arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ Code = $LASTEXITCODE; Text = (@($text) -join "`n").Trim() }
}
function Invoke-Git([string]$Folder, [string[]]$Arguments) {
    $r = Invoke-Native 'git' (@('-C', $Folder) + $Arguments)
    if ($r.Code -ne 0) { throw "git $($Arguments -join ' ') failed: $($r.Text)" }
    $r.Text
}
function Test-ChangedSince([string]$File, [string]$Tag) {
    $folder = Split-Path -Parent $File
    $top = Invoke-Git $folder @('rev-parse', '--show-toplevel')
    $path = (Invoke-Git $folder @('rev-parse', '--show-prefix')) + (Split-Path -Leaf $File)
    $super = Invoke-Git $folder @('rev-parse', '--show-superproject-working-tree')
    $main = if ($super) { $super } else { $top }
    if ((Invoke-Native 'git' @('-C', $main, 'rev-parse', '--verify', '-q', "refs/tags/$Tag")).Code -ne 0) {
        $null = Invoke-Git $main @('fetch', '-q', '--depth=1', 'origin', "refs/tags/${Tag}:refs/tags/$Tag")
    }
    $base = "refs/tags/$Tag"
    if ($super) {
        # The script is in a submodule: compare with the commit the release used.
        $base = Invoke-Git $super @('rev-parse', "${base}:$($top.Substring($super.Length + 1))")
        if ((Invoke-Native 'git' @('-C', $top, 'cat-file', '-e', "$base^{commit}")).Code -ne 0) {
            $null = Invoke-Git $top @('fetch', '-q', '--depth=1', 'origin', $base)
        }
    }
    $r = Invoke-Native 'git' @('-C', $top, 'diff', '--quiet', '--ignore-cr-at-eol', $base, '--', $path)
    if ($r.Code -gt 1) { throw "git diff failed for ${path}: $($r.Text)" }
    $r.Code -eq 1
}

$Files = @($Files | ForEach-Object { (Resolve-Path -LiteralPath $_).ProviderPath })
if ($SignAll) { Write-Host "Signing all $($Files.Count) scripts again, as asked."; return $Files }

$work = Join-Path ([IO.Path]::GetTempPath()) ('signed-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $work
try {
    if (-not $Program) {
        $r = Invoke-Native 'gh' @('api', "repos/$Repository/releases/latest", '--jq', '.tag_name')
        if ($r.Code -ne 0) {
            if ($r.Text -notmatch 'HTTP 404') { throw "The latest release could not be read: $($r.Text)" }
            Write-Host 'Nothing is published yet, so there are no signed copies.'
            return $Files
        }
        $Tag = $r.Text
        $r = Invoke-Native 'gh' @('release', 'download', $Tag, '--repo', $Repository, '--pattern', $Asset, '--dir', $work)
        if ($r.Code -ne 0) { throw "$Asset of $Tag could not be downloaded: $($r.Text)" }
        $Program = Join-Path $work $Asset
    }
    # Latin-1 keeps every byte as one character, so text search finds exact bytes.
    $latin = [Text.Encoding]::GetEncoding(28591)
    $published = $latin.GetString([IO.File]::ReadAllBytes($Program))
    $block = New-Object Text.RegularExpressions.Regex '\G(\r\n)?# SIG # Begin signature block\r\n(?:# [A-Za-z0-9+/=]+\r\n)+# SIG # End signature block\r\n'
    $reused = @(); $missing = @(); $broken = @()
    foreach ($file in $Files) {
        $source = $latin.GetString([IO.File]::ReadAllBytes($file))
        $copy = $null; $why = "it is not in $Tag"
        if ($source.Length) {
            $at = $published.IndexOf($source, [StringComparison]::Ordinal)
            while ($at -ge 0 -and -not $copy) {
                $m = $block.Match($published, $at + $source.Length)
                if ($m.Success) {
                    $candidate = Join-Path $work ([guid]::NewGuid().ToString('N') + [IO.Path]::GetExtension($file))
                    [IO.File]::WriteAllBytes($candidate, $latin.GetBytes($source + $m.Value))
                    $s = Get-AuthenticodeSignature -FilePath $candidate
                    if ($s.Status -eq 'Valid' -and $s.TimeStamperCertificate -and $s.SignerCertificate.Subject -ceq $Signer) { $copy = $candidate }
                    else { $why = "its signature in $Tag is not usable: $($s.Status), $($s.SignerCertificate.Subject)" }
                }
                $at = $published.IndexOf($source, $at + 1, [StringComparison]::Ordinal)
            }
        }
        if ($copy) {
            if (-not $CheckOnly) { Copy-Item -LiteralPath $copy -Destination $file -Force }
            $reused += $file
        }
        elseif (Test-ChangedSince $file $Tag) { $missing += $file; Write-Host "Changed since ${Tag}: $(Split-Path -Leaf $file)" }
        else { $broken += "$(Split-Path -Leaf $file) ($why)" }
    }
    if ($broken) {
        throw "Nothing was signed. These scripts have not changed since $Tag, but no signed copy can be reused, so they would be signed again: $($broken -join '; '). Fix this check, or sign them all again on purpose (docs/CODE_SIGNING.md)."
    }
    Write-Host "Signed copies reused from ${Tag}: $($reused.Count). To sign now: $($missing.Count)."
    return $missing
}
finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
