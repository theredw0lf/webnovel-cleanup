#Requires -Version 5.1
<# Universal web-novel TTS cleanup: punctuation, markdown, notes, Japanese leftovers,
   caps, stutters, numbers. Run FIRST.
   .\1-Clean.ps1 -InputPath master.txt -OutputPath clean.txt #>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputPath,
    [string]$HeadingRegex = '^(Prologue|Epilogue|Chapter|Episode|Intermission)\s+[0-9]+\s*[:.\-]?\s*.*$'
)
$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$ones = '','one','two','three','four','five','six','seven','eight','nine','ten',
        'eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'
$tens = '','','twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety'

function Convert-NumberToWords([long]$n) {
    if ($n -eq 0) { return 'zero' }
    $out = @()
    foreach ($p in @(@(1000000000,'billion'),@(1000000,'million'),@(1000,'thousand'))) {
        $q = [Math]::Floor($n / $p[0])
        if ($q -gt 0) { $out += ((Convert-NumberToWords $q) + ' ' + $p[1]); $n = $n % $p[0] }
    }
    if ($n -ge 100) { $out += ((Convert-NumberToWords ([Math]::Floor($n/100))) + ' hundred'); $n = $n % 100 }
    if ($n -ge 20) {
        $w = $tens[[Math]::Floor($n/10)]
        if ($n % 10) { $w += '-' + $ones[$n % 10] }
        $out += $w
    } elseif ($n -ge 1) { $out += $ones[$n] }
    return ($out -join ' ')
}

function Convert-Ordinal([long]$n) {
    $words = Convert-NumberToWords $n
    $irregular = @{
        'one'    = 'first'
        'two'    = 'second'
        'three'  = 'third'
        'five'   = 'fifth'
        'eight'  = 'eighth'
        'nine'   = 'ninth'
        'twelve' = 'twelfth'
    }
    return [regex]::Replace($words, '([a-z]+)$', {
        param($m)
        $last = $m.Value
        if ($irregular.ContainsKey($last)) { return $irregular[$last] }
        if ($last.EndsWith('y')) { return $last.Substring(0, $last.Length - 1) + 'ieth' }
        return $last + 'th'
    })
}

$CapsExceptions = @('OK','TV','HP','MP','XP','ID','AI','GPS','AM','PM','PC','DVD')
$StutterMap = @{ s='Suh'; w='Wha'; n='Nuh'; k='Kuh'; t='Tuh'; m='Muh'; d='Duh'
                 p='Puh'; b='Buh'; g='Guh'; f='Fuh'; l='Luh'; h='Huh'; r='Ruh'
                 j='Juh'; v='Vuh'; z='Zuh'; y='Yuh'; c='Kuh'; x='Eks' }

$t = [System.IO.File]::ReadAllText($InputPath, [System.Text.Encoding]::UTF8)
$origChars = $t.Length

# Normalize Windows/Mac line endings to LF so (?m)^...$ works reliably
$t = $t -replace "\r\n?", "`n"

# 1. Unicode normalization
$t = $t -replace '[「『]', '"' -replace '[」』]', '"'
$t = $t -replace '[‘’]', "'" -replace '[“”]', '"'
$t = $t -replace '［', '[' -replace '］', ']' -replace '（', '(' -replace '）', ')'
$t = $t -replace '\u2026\u2026+', '...' -replace '\.{3,}', '...'
$t = $t -replace '\u2014{2,}', ', ' -replace '\u2013', ', ' -replace '\u2010|\u2011', '-'
$t = $t -replace '\u00A0|[\u2000-\u200B]', ' '

# 2. Ruby, watermarks, URLs, handles, emoji
$t = [regex]::Replace($t, '\{[^{}]*\}', '')
$t = [regex]::Replace($t, '\([^)]*[\u3040-\u30FF\u4E00-\u9FFF][^)]*\)', '')
$t = [regex]::Replace($t, '(?im)^.*\b(syosetu|shousetsuka|ncode|novelupdates)\b.*$', '')
$t = [regex]::Replace($t, '\bhttps?://\S+', '')
$t = [regex]::Replace($t, '(?<!\w)@\w{2,}', '')
$t = [regex]::Replace($t, '[\uD800-\uDBFF][\uDC00-\uDFFF]|\uFE0F', '')

# 3. Notes, footnotes, dividers
$t = [regex]::Replace($t, '(?im)^\s*[\*\(\[]?\s*(tl note|translator.?s note|author.?s note|note|注)\s*[:.]?\s*.*$', '')
$t = [regex]::Replace($t, '(?im)^\s*(next\s+)?(episode\s+)?preview\s*[:.]?\s*.*$', '')
$t = [regex]::Replace($t, '(?m)^\s*[*=\-※◇◆〜]{3,}\s*$', '')
$t = [regex]::Replace($t, '\[[^\]]{0,120}\]', '')

# 4. Markdown emphasis and stray heading markers
$t = [regex]::Replace($t, '\*\*\*(.+?)\*\*\*', '$1')
$t = [regex]::Replace($t, '\*\*(.+?)\*\*', '$1')
$t = [regex]::Replace($t, '(?<!\w)\*((?!\s)[^*]+?)\*(?!\w)', '$1')
$t = $t -replace '~~(.+?)~~', '$1'
$t = [regex]::Replace($t, '(?m)^#{1,6}\s+', '')

# 5. Remaining Japanese characters
$t = [regex]::Replace($t, '[\u3040-\u30FF\u3400-\u9FFF\uFF66-\uFF9F\u3005\u303B]', '')

# 6. Whitespace and lone page-number lines
$t = [regex]::Replace($t, '(?m)^\s*[-=~*]*\s*\d{1,4}\s*[-=~*]*\s*$', '')
$t = $t -replace '[ \t]+$', '' -replace '\n{3,}', "`n`n"

# 7. Mark chapter headings for pandoc chapter splitting
$headings = 0
if ($HeadingRegex) {
    $t = [regex]::Replace($t, '(?m)^(' + $HeadingRegex + ')$', '# $1')
    $headings = ([regex]::Matches($t, '(?m)^# ')).Count
}

# 8. Per-line passes: stutters, caps, numbers (headings skipped)
$lines = $t -split "`n"
for ($i = 0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i]
    if ($line -notmatch '^#') {
        # Stutters (matches S-Subaru, w-what, n-no without hitting x-ray or T-shirt)
        $line = [regex]::Replace($line, '(?i)\b([a-z])-(?=\1[a-z])', {
            param($cm)
            $k = $cm.Groups[1].Value.ToLower()
            if ($StutterMap.ContainsKey($k)) { $StutterMap[$k] + ', ' } else { '' }
        })
        # Stretched vowels/letters (NOOO -> NO)
        $line = [regex]::Replace($line, '([A-Za-z])\1{2,}', '$1')

        # ALL-CAPS (including contractions like DON'T) -> normal capitalization
        $line = [regex]::Replace($line, "\b[A-Z]{2,}(?:'[A-Z]+)?\b", {
            param($cm)
            $w = $cm.Value
            if ($CapsExceptions -contains $w) { return $w }
            $low = $w.ToLowerInvariant()
            $pre = $line.Substring(0, $cm.Index)
            if ($pre.Trim() -eq '' -or $pre -match '[.!?]\s*$') {
                return $low.Substring(0,1).ToUpperInvariant() + $low.Substring(1)
            }
            return $low
        })

        # Numbers, percent, ordinals
        $line = [regex]::Replace($line, '(?<![\w.])(\d+(?:\.\d+)?)\s*%', {
            param($cm)
            $v = [double]$cm.Groups[1].Value
            if ($v -eq [Math]::Floor($v)) { (Convert-NumberToWords [long]$v) + ' percent' }
            else { $cm.Groups[1].Value + ' percent' }
        })
        $line = [regex]::Replace($line, '(?<![\w.])(\d{1,3}(?:,\d{3})+|\d+)(st|nd|rd|th)\b', {
            param($cm)
            Convert-Ordinal ([long](($cm.Groups[1].Value -replace ',','')))
        })
        $line = [regex]::Replace($line, '(?<![\w.])(\d{1,3}(?:,\d{3})+|\d+)\b', {
            param($cm)
            Convert-NumberToWords ([long](($cm.Groups[1].Value -replace ',','')))
        })
    }
    $lines[$i] = $line
}
$t = $lines -join "`n"

[System.IO.File]::WriteAllText($OutputPath, $t, $utf8NoBom)

$jpLeft = ([regex]::Matches($t, '[\u3040-\u30FF\u4E00-\u9FFF]')).Count
Write-Host ("Cleaned: {0} -> {1} chars | headings: {2} | Japanese chars left: {3}" -f
    $origChars, $t.Length, $headings, $jpLeft)
