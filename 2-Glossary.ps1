#Requires -Version 5.1
<# Universal pronunciation pass. Pass any IP's glossary JSON via -GlossaryPath.
   .\2-Glossary.ps1 -InputPath clean.txt -OutputPath tts.txt -GlossaryPath .\glossaries\rezero.json #>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputPath,
    [Parameter(Mandatory)][string]$GlossaryPath
)
$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $GlossaryPath)) { throw "Glossary not found: $GlossaryPath" }
$g = Get-Content -Raw -LiteralPath $GlossaryPath -Encoding UTF8 | ConvertFrom-Json

$t = [System.IO.File]::ReadAllText($InputPath, [System.Text.Encoding]::UTF8)
$report = @()

# 1. Honorifics FIRST (detaches hyphens so "Subaru-kun" becomes "Subaru koon" before terms run)
if ($g.honorifics) {
    foreach ($h in $g.honorifics) {
        $suf = $h[0]; $snd = $h[1]
        $n1 = ([regex]::Matches($t, "(?<=\p{Lu}\p{L}*)\s*-(?i:$suf)\b")).Count
        $n2 = ([regex]::Matches($t, "(?<=\p{Lu}\p{L}*)\s+(?i:$suf)\b")).Count
        if ($n1 -gt 0) { $t = [regex]::Replace($t, "(?<=\p{Lu}\p{L}*)\s*-(?i:$suf)\b", " $snd") }
        if ($n2 -gt 0) { $t = [regex]::Replace($t, "(?<=\p{Lu}\p{L}*)\s+(?i:$suf)\b", " $snd") }
        $report += ('{0,-24} {1}' -f "-$suf", ($n1 + $n2))
    }
}

# 2. Terms SECOND, sorted longest-first so "Al Shamak" always beats "Al"
#    Lookaround allows possessives ("Subaru's" -> "Soo-bah-roo's")
if ($g.terms) {
    $sortedTerms = $g.terms.PSObject.Properties | Sort-Object { $_.Name.Length } -Descending
    foreach ($prop in $sortedTerms) {
        $key = $prop.Name; $rep = $prop.Value
        $pat = "(?<![\w-])" + [regex]::Escape($key) + "(?![\w-])"
        $n = ([regex]::Matches($t, $pat, 'IgnoreCase')).Count
        if ($n -gt 0) { $t = [regex]::Replace($t, $pat, $rep, 'IgnoreCase') }
        $report += ('{0,-24} {1}' -f $key, $n)
    }
}

[System.IO.File]::WriteAllText($OutputPath, $t, $utf8NoBom)
Write-Host ("Glossary ({0}) -> {1}" -f (Split-Path $GlossaryPath -Leaf), $OutputPath)
$report | ForEach-Object { Write-Host "  $_" }
