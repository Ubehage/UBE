# The cases of the probe declarations (cases.txt) and the module text of each, shared by
# record.ps1 (VB6) and the gate compiler\tests\declarations (UBE).

# The cases: Name, Before (module lines before Main), Body (lines in Main), each with real
# line ends. cases.txt is ASCII: "\n" is a line end and "\uXXXX" the character XXXX.
function Get-DeclarationCases {
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'cases.txt'))) {
        if (-not $line.Trim()) { continue }
        $parts = @($line.Split('|') | ForEach-Object { $_.Trim() })
        [pscustomobject]@{ Name = $parts[0]; Before = (ConvertFrom-CaseText $parts[1]); Body = (ConvertFrom-CaseText $parts[2]) }
    }
}

# A field of cases.txt as text: "\n" a line end, "\uXXXX" a character.
function ConvertFrom-CaseText([string]$Text) {
    $text = $Text.Replace('\n', "`r`n")
    return [regex]::Replace($text, '\\u([0-9A-Fa-f]{4})', { param($m) [string][char][Convert]::ToInt32($m.Groups[1].Value, 16) })
}

# The module of a case. VB6 counts its lines from the line after Attribute VB_Name, from 0,
# so a fault on line n of this text is VB6's line n - 2.
function New-DeclarationCaseSource($Case) {
    return "Attribute VB_Name = `"CaseMain`"`r`nOption Explicit`r`n$($Case.Before)`r`n`r`nSub Main()`r`nDim R As String`r`n$($Case.Body)`r`nEnd Sub`r`n"
}
