# The gates that build the cases of a probe made of small programs (constants, binding) with
# the seed, and compare the result with what VB6 recorded. Needs gate-support.ps1 and the
# probes' module-cases.ps1.

# The VB6 messages these gates meet, and the code of the diagnostic that stands for each
# (codes are compared, never the words; Target-Design 6.20). A message that starts
# "Expected:" is UBE1202.
$script:Vb6MessageCodes = @{
    'A module is not a valid type' = 3002; 'Circular dependencies between modules' = 2006
    'Constant expression required' = 4002; 'Deftype statements must precede declarations' = 2004
    'Division by zero' = 4011; 'Forward reference to user-defined type' = 2005
    'Invalid data type for constant' = 3006; 'Invalid length for fixed-length string' = 3007
    'Invalid optional parameter type' = 2009; 'Invalid procedure call or argument' = 4005
    'Overflow' = 4006; 'Range has no values' = 3008; 'Type mismatch' = 4013
    'User-defined type may not be passed ByVal' = 2008; 'User-defined type not defined' = 3001
    'Variable not defined' = 3003
    'Private Enum and user defined types cannot be used as parameters or return types for public procedures, public data members, or fields of public user defined types' = 2007
}

# VB6's VarType of each kind the dump names.
$script:VarTypes = @{ Empty = 0; Null = 1; Integer = 2; Long = 3; Single = 4; Double = 5; Currency = 6; Date = 7
    String = 8; Object = 9; Boolean = 11; Byte = 17; LongLong = 20 }

# The VarType of a type as the dump writes it, or -1 for a Variant (it holds any).
function Get-TypeVarType([string]$Type) {
    if ($Type -eq 'Variant') { return -1 }
    if ($Type -match '^(.+?)\((.*)\)$') { return 8192 + (Get-TypeVarType $Matches[1]) }
    if ($Type -match '^String \* \d+$') { return 8 }
    if ($script:VarTypes.ContainsKey($Type)) { return $script:VarTypes[$Type] }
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
        $line = "vt=$($script:VarTypes[$Matches[1]])"
        if ($Value -match ' bits=([0-9A-F]+)$') { $line += " bytes=$($Matches[1])" }
        return $line
    }
    return "value $Value"
}

# Adds the codes of a gate's own messages (a hashtable of message = code).
function Add-Vb6MessageCodes([hashtable]$Codes) {
    foreach ($key in $Codes.Keys) { $script:Vb6MessageCodes[$key] = $Codes[$key] }
}

# VB6's recorded result in the gate's form: "refused: <file> Line <n> : UBE<code>" or
# "built: <lines>". An unknown message gives "UBE?<message>".
function ConvertFrom-Vb6Result([string]$Text) {
    if ($Text -match '^refused: (\S+) Line (\d+) : (.*?)\s*(Build of .*)?$') {
        $message = $Matches[3]
        if ($message.StartsWith('Expected:')) { $code = 1202 }
        elseif ($script:Vb6MessageCodes.ContainsKey($message)) { $code = $script:Vb6MessageCodes[$message] }
        else { $code = "?$message" }
        return "refused: $($Matches[1]) Line $($Matches[2]) : UBE$code"
    }
    return $Text.Trim()
}

# Reads a probe's vb6-build.txt (name=result) and its ube-differences.txt (name=result | why)
# into two hashtables.
function Read-ProbeResults([string]$Probe) {
    $vb6 = @{}
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $Probe 'vb6-build.txt'))) {
        if ($line -match '^([^=]+)=(.*)$') { $vb6[$Matches[1]] = $Matches[2] }
    }
    $differences = @{}
    $path = Join-Path $Probe 'ube-differences.txt'
    if (Test-Path $path) {
        foreach ($line in [IO.File]::ReadAllLines($path)) {
            if ($line -match '^([a-z0-9-]+)=([^|]*)\|') { $differences[$Matches[1]] = $Matches[2].Trim() }
        }
    }
    return [pscustomobject]@{ Vb6 = $vb6; Differences = $differences }
}

# The module with Show for the seed: the same name and signature as VB6's, with an empty body.
function New-SeedShowSource {
    return "Attribute VB_Name = `"CaseShow`"`r`nOption Explicit`r`n`r`nPublic Sub Show(ByVal V As Variant)`r`nEnd Sub`r`n"
}

# Builds one case with the seed (Exe) in a folder of its own under Work, with a /dump option.
# Returns the run and the seed's result in the gate's form: "refused: <file> Line <n> :
# UBE<code>" from the first diagnostic (VB6's line: the file's line minus 2), "did not end
# normally: ..." or "built:".
function Invoke-SeedModuleCase([string]$Work, [string]$Exe, $Case, [string]$Dump) {
    $ansi = [Text.Encoding]::GetEncoding(1252)
    $caseFolder = Join-Path $Work $Case.Name
    $null = New-Item -ItemType Directory -Path $caseFolder
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-CaseMainSource $Case), $ansi)
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Show.bas'), (New-SeedShowSource), $ansi)
    $sources = 'Source = "Main.bas"' + "`r`n" + 'Source = "Show.bas"' + "`r`n"
    if ($Case.Two) {
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Two.bas'), (New-CaseTwoSource $Case), $ansi)
        $sources += 'Source = "Two.bas"' + "`r`n"
    }
    $project = Join-Path $caseFolder 'Case.UBE'
    [IO.File]::WriteAllText($project, "UBE-Project 1`r`nName = `"ProbeCase`"`r`nKind = `"Exe`"`r`nStartup = `"Main`"`r`nCodePage = `"1252`"`r`n$sources")
    $run = Invoke-Program -Path $Exe -Arguments @($project, $Dump) -WorkingDirectory $caseFolder -TimeoutSeconds 60
    $found = [regex]::Matches($run.Error, '(?m)^(.*?)\((\d+),(\d+)\): error UBE(\d+): ')
    if ($run.TimedOut -or $run.ExitCode -gt 1 -or ($run.ExitCode -eq 1 -and $found.Count -eq 0)) {
        $result = "did not end normally: $(Format-Run $run)"
    } elseif ($found.Count -gt 0) {
        $first = $found[0]
        $result = "refused: $(Split-Path $first.Groups[1].Value -Leaf) Line $([int]$first.Groups[2].Value - 2) : UBE$($first.Groups[4].Value)"
    } else {
        $result = 'built:'
    }
    return [pscustomobject]@{ Run = $run; Result = $result }
}
