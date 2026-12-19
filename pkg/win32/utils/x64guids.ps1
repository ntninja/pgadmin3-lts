# Prepare the WiX sources for the 64-bit installer.
#
# The 32-bit and 64-bit packages must not share a ProductCode, UpgradeCode or
# component GUIDs, otherwise Windows Installer treats them as the same product
# and they cannot be installed side by side. Rather than maintain a second copy
# of the sources, every GUID is replaced by a stable, name-based one derived
# from the original (an MD5 based, RFC 4122 version 3 style UUID), so repeated
# builds produce identical GUIDs and upgrades keep working.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File utils\x64guids.ps1 <output dir>

param([Parameter(Mandatory = $true)][string]$OutDir)

$ErrorActionPreference = 'Stop'
$md5 = [System.Security.Cryptography.MD5]::Create()
$pattern = '\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}'

$evaluator = {
    param($match)
    $bytes = $md5.ComputeHash([Text.Encoding]::ASCII.GetBytes('pgadmin3-x64:' + $match.Value.ToUpperInvariant()))
    $hex = -join ($bytes | ForEach-Object { $_.ToString('X2') })
    # Version 3 (name based, MD5) and RFC 4122 variant
    $variant = '89AB'[[Convert]::ToInt32($hex.Substring(16, 1), 16) -band 3]
    '{{{0}-{1}-3{2}-{3}{4}-{5}}}' -f $hex.Substring(0, 8), $hex.Substring(8, 4), $hex.Substring(13, 3),
        $variant, $hex.Substring(17, 3), $hex.Substring(20, 12)
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

foreach ($file in 'pgadmin3.wxs', 'i18ndata.wxs', 'i18nrefs.wxs') {
    $text = [IO.File]::ReadAllText((Join-Path 'src' $file))
    $text = [regex]::Replace($text, $pattern, [Text.RegularExpressions.MatchEvaluator]$evaluator)
    [IO.File]::WriteAllText((Join-Path $OutDir $file), $text)
}
