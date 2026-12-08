<#
The gate for lang-doc/compiler-source.md: scans the shared compiler source
(compiler\src\*.bas) for what that document forbids. The hosts are not
scanned; they may use what the operating system needs.

Checks, outside comments and text in quotes:
  - ASCII only, CRLF line ends (rule 9);
  - every number has the & suffix (rule 2), hex and octal included;
  - every Const has a type (rule 2);
  - none of the words of section 4, and no / or ^ (floating point).
Exit code 0 when clean, 1 with a list of findings.
#>
$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '..\src'
$findings = New-Object Collections.Generic.List[string]

$forbidden = @(
    'LongLong', 'LongPtr', 'Single', 'Double', 'Currency', 'Decimal', 'Date', 'Variant', 'Object',
    'CDbl', 'CSng', 'Int', 'Fix', 'Sqr', 'Rnd', 'Val', 'New', 'Set', 'Nothing', 'Collection',
    'Implements', 'Event', 'RaiseEvent', 'WithEvents', 'GoSub', 'GoTo', 'Static', 'ParamArray',
    'Shell', 'Command', 'App', 'DoEvents', 'Debug', 'Declare', 'LenB', 'VarPtr', 'StrPtr', 'ObjPtr',
    'Split', 'Join', 'Replace', 'LCase', 'UCase', 'Hex', 'CStr', 'Str', 'Format', 'CLng', 'CInt',
    'CByte', 'CBool', 'Trim', 'LTrim', 'RTrim', 'CallNew', 'SyncLock', 'Intrinsic', 'Asm', 'WasError',
    'Err', 'Error', 'Resume', 'Open', 'Close', 'Print', 'Input', 'Get', 'Put', 'Kill', 'FileLen',
    'Dir', 'vbCr', 'vbLf', 'vbCrLf', 'vbTab', 'Now', 'Timer', 'Environ'
)
$forbiddenPhrases = @('(?<!\w)On\s+Error(?!\w)', '(?<!\w)For\s+Each(?!\w)', '(?<!\w)Exit\s+Loop(?!\w)', '(?<!\w)Option\s+Base(?!\w)', '(?<!\w)Option\s+Compare\s+Text(?!\w)', '(?<!\w)As\s+New(?!\w)', '(?<!\w)String\s*\*', '&&')

foreach ($file in Get-ChildItem $source -Filter *.bas) {
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    for ($index = 0; $index -lt $bytes.Length; $index++) {
        if ($bytes[$index] -gt 127) { $findings.Add("$($file.Name): a byte that is not ASCII at offset $index"); break }
        if ($bytes[$index] -eq 10 -and ($index -eq 0 -or $bytes[$index - 1] -ne 13)) { $findings.Add("$($file.Name): a line end that is not CRLF at offset $index"); break }
    }
    $lines = [IO.File]::ReadAllLines($file.FullName)
    for ($number = 0; $number -lt $lines.Length; $number++) {
        $line = $lines[$number]
        # Remove text in quotes, then the comment.
        $code = [regex]::Replace($line, '"([^"]|"")*"', '""')
        $quote = $code.IndexOf("'")
        if ($quote -ge 0) { $code = $code.Substring(0, $quote) }
        if ($code -match '^\s*Rem\b') { continue }
        if ($code -match '^\s*Attribute\s+VB_Name') { continue }
        $place = "$($file.Name)($($number + 1))"

        # Numbers: decimal, &H, &O. A number is part of a name when a letter,
        # digit or _ comes just before it.
        foreach ($match in [regex]::Matches($code, '(?<![\w.])(&[HhOo][0-9A-Fa-f]+|\d+)(&?)(?![\w.#!@%$])')) {
            if ($match.Groups[2].Value -ne '&') { $findings.Add("${place}: the number $($match.Groups[1].Value) has no & suffix") }
        }
        if ($code -match '\bConst\s+\w+\s*=') { $findings.Add("${place}: a Const without a type") }
        foreach ($word in $forbidden) {
            if ($code -match "(?<![\w.])$word(?![\w])") {
                # A word after a dot is a member name of the compiler's own modules.
                $findings.Add("${place}: $word is not allowed in shared source")
            }
        }
        foreach ($phrase in $forbiddenPhrases) {
            if ($code -match $phrase) { $findings.Add("${place}: '$phrase' is not allowed in shared source") }
        }
        if ($code -match '[/^]') { $findings.Add("${place}: / and ^ (floating point) are not allowed in shared source") }
    }
}

if ($findings.Count -gt 0) {
    $findings | ForEach-Object { Write-Output $_ }
    Write-Output "$($findings.Count) finding(s)"
    exit 1
}
Write-Output 'source rules: clean'
exit 0
