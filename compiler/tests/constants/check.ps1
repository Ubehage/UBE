# Gate "constants" (Target-Design 6.5-6.7, 6.10 and 9.3), VB6 build: P6 works out each
# declaration's type and each Const, Enum member and Optional default as VB6 does. The cases
# are those of the probe compiler\vb6-measurements\probes\constants (cases.txt), with VB6's
# results recorded in its vb6-build.txt. Each case is built by the seed with /dump:symbols,
# and the result is compared with VB6's:
# - VB6 refused it: the seed's first diagnostic is in the same file and line, with the code
#   that stands for VB6's message (codes are compared, never the words; 6.20).
# - VB6 built it: the seed reports nothing. Where VB6's program showed K, the dump's K (the
#   last symbol named K in the main module) must agree: a value with the same VarType and
#   bytes; a declaration without a value with a type of that VarType (a Variant holds any);
#   for "Show UBound(K)" the upper bound of K's type.
# A case listed in the probe's ube-differences.txt is a difference the language
# specification states; its result must be the one listed there instead.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/ compiler/vb6-measurements/probes/constants/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$probe = Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\constants'
. (Join-Path $probe 'case-source.ps1')
$folder = New-GateFolder 'constants'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$ansi = [Text.Encoding]::GetEncoding(1252)

# The code that stands for each of VB6's messages.
$codes = @{
    'A module is not a valid type' = 3002; 'Circular dependencies between modules' = 2006
    'Constant expression required' = 4002; 'Deftype statements must precede declarations' = 2004
    'Division by zero' = 4011; 'Forward reference to user-defined type' = 2005
    'Invalid data type for constant' = 3006; 'Invalid length for fixed-length string' = 3007
    'Invalid optional parameter type' = 2009; 'Invalid procedure call or argument' = 4005
    'Overflow' = 4006; 'Range has no values' = 3008; 'Type mismatch' = 4013
    'User-defined type may not be passed ByVal' = 2008; 'User-defined type not defined' = 3001
    'Variable not defined' = 3003
}
# VB6's VarType of each kind the dump names.
$varTypes = @{ Empty = 0; Null = 1; Integer = 2; Long = 3; Single = 4; Double = 5; Currency = 6; Date = 7
    String = 8; Object = 9; Boolean = 11; Byte = 17; LongLong = 20 }

# The recorded VB6 results and the stated differences, by case name.
$vb6 = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'vb6-build.txt'))) {
    if ($line -match '^([^=]+)=(.*)$') { $vb6[$Matches[1]] = $Matches[2] }
}
$differences = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'ube-differences.txt'))) {
    if ($line -match '^([a-z0-9-]+)=([^|]*)\|') { $differences[$Matches[1]] = $Matches[2].Trim() }
}

# VB6's result in the gate's form: "refused: <file> Line <n> : UBE<code>" or "built: <lines>".
function ConvertFrom-Vb6Result([string]$Text) {
    if ($Text -match '^refused: (\S+) Line (\d+) : (.*?)\s*(Build of .*)?$') {
        $message = $Matches[3]
        $code = $codes[$message]
        if ($message.StartsWith('Expected:') -or $message -like 'Private Enum and user defined types*') {
            if ($message.StartsWith('Expected:')) { $code = 1202 } else { $code = 2007 }
        }
        return "refused: $($Matches[1]) Line $($Matches[2]) : UBE$code"
    }
    return $Text.Trim()
}

# The VarType of a type as the dump writes it, or -1 for a Variant (it holds any).
function Get-TypeVarType([string]$Type) {
    if ($Type -eq 'Variant') { return -1 }
    if ($Type -match '^(.+?)\((.*)\)$') { return 8192 + (Get-TypeVarType $Matches[1]) }
    if ($Type -match '^String \* \d+$') { return 8 }
    if ($varTypes.ContainsKey($Type)) { return $varTypes[$Type] }
    return 3    # an Enum
}

# A value of the dump as Show writes it.
function ConvertTo-ShowLine([string]$Value) {
    if ($Value -match '^String "(.*)"$') {
        $text = $Matches[1].Replace('""', '"')
        $shown = -join ($text.ToCharArray() | ForEach-Object { if ([int]$_ -lt 32 -or [int]$_ -gt 126) { '\u{0:X4}' -f [int]$_ } else { [string]$_ } })
        return "vt=8 text=$shown"
    }
    if ($Value -match '^(\w+)') {
        $line = "vt=$($varTypes[$Matches[1]])"
        if ($Value -match ' bits=([0-9A-F]+)$') { $line += " bytes=$($Matches[1])" }
        return $line
    }
    return "value $Value"
}

$failures = 0
foreach ($case in (Get-ConstantCases)) {
    $caseFolder = Join-Path $root "work\$($case.Name)"
    $null = New-Item -ItemType Directory -Path $caseFolder
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-ConstantCaseSource $case), $ansi)
    $sources = 'Source = "Main.bas"' + "`r`n"
    if ($case.Two) {
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Two.bas'), (New-ConstantTwoSource $case), $ansi)
        $sources += 'Source = "Two.bas"' + "`r`n"
    }
    $project = Join-Path $caseFolder 'Case.UBE'
    [IO.File]::WriteAllText($project, "UBE-Project 1`r`nName = `"ConstantCase`"`r`nKind = `"Exe`"`r`nStartup = `"Main`"`r`nCodePage = `"1252`"`r`n$sources")
    $run = Invoke-Program -Path $exe -Arguments @($project, '/dump:symbols') -WorkingDirectory $caseFolder -TimeoutSeconds 60

    # The seed's result in the gate's form.
    $found = [regex]::Matches($run.Error, '(?m)^(.*?)\((\d+),(\d+)\): error UBE(\d+): ')
    if ($run.TimedOut -or $run.ExitCode -gt 1 -or ($run.ExitCode -eq 1 -and $found.Count -eq 0)) {
        $ube = "did not end normally: $(Format-Run $run)"
    } elseif ($found.Count -gt 0) {
        $first = $found[0]
        $ube = "refused: $(Split-Path $first.Groups[1].Value -Leaf) Line $([int]$first.Groups[2].Value - 2) : UBE$($first.Groups[4].Value)"
    } else {
        # The last line of K in the main module's part of the dump.
        $part = ''
        if ($run.Output -match '(?s)== [^\r\n]*Main\.bas\r?\n(.*?)(\r?\n== |$)') { $part = $Matches[1] }
        $lineOfK = @([regex]::Matches($part, '(?m)^ *[A-Za-z]+(?:\([^)]*\))? K[$%&@!#]? \d+:\d+(.*?)\r?$')) | Select-Object -Last 1
        $type = ''; $value = ''
        if ($lineOfK) {
            $rest = $lineOfK.Groups[1].Value
            if ($rest -match ' = (.*)$') { $value = $Matches[1] }
            if ($rest -match '^ As (.+?)(?: offset \d+)?(?: = .*)?$') { $type = $Matches[1] }
        }
        if ($value) { $ube = "built: $(ConvertTo-ShowLine $value)" }
        elseif ($type) { $ube = "built: type $type" }
        else { $ube = 'built:' }
    }

    # What it must be.
    if ($differences.ContainsKey($case.Name)) {
        $expected = $differences[$case.Name]
        $ok = ($ube -eq $expected)
        $what = "the stated difference: $expected"
    } else {
        $expected = ConvertFrom-Vb6Result $vb6[$case.Name]
        $what = "as VB6: $expected"
        if ($expected.StartsWith('refused:')) {
            $ok = ($ube -eq $expected)
        } elseif (-not $ube.StartsWith('built:')) {
            $ok = $false
        } else {
            $shown = ($expected -replace '^built:\s*', '')
            if (-not $shown) {
                $ok = $true
            } elseif ($case.Body -match 'UBound\(K\)') {
                $ok = ($ube -match '^built: type .*\(\S+ To (-?\d+)\)$') -and ($shown -eq ('vt=3 bytes={0:X8}' -f [int]$Matches[1]))
            } elseif ($ube.StartsWith('built: vt=')) {
                $ok = ($ube -eq "built: $shown")
            } elseif ($ube -match '^built: type (.+)$') {
                $varType = Get-TypeVarType $Matches[1]
                $ok = ($varType -eq -1) -or ($shown -match "^vt=$varType(\s|$)")
            } else {
                $ok = $false
            }
        }
    }
    if (-not $ok) { $failures++ }
    Test-Check $ok "$($case.Name): $what" "UBE: $ube`n$(Format-Run $run)"
}
Write-Output "Cases that differ: $failures"
Complete-Gate
