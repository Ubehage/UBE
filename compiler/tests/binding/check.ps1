# Gate "binding" (Target-Design 6.11 and 9.3), VB6 build: P7 binds every procedure body as
# VB6 does. The cases are those of the probe compiler\vb6-measurements\probes\binding
# (cases.txt), with VB6's results recorded in its vb6-build.txt. Each case is built by the
# seed with /dump:bound, and the result is compared with VB6's:
# - VB6 refused it: the seed's first diagnostic is in the same file and line, with the code
#   that stands for VB6's message (codes are compared, never the words; 6.20).
# - VB6 built it: the seed reports nothing. Where VB6's program showed values, each value
#   passed to Show in Main (in order) must have a type of the VarType VB6 showed (a Variant
#   holds any): the value under its conversion to Variant, and when that value is a constant
#   the same bytes as well.
# A case listed in the probe's ube-differences.txt is a difference the language
# specification states; its result must be the one listed there instead.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/ compiler/vb6-measurements/probes/binding/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$probe = Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\binding'
. (Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\module-cases.ps1')
. (Join-Path $PSScriptRoot '..\support\module-case-gate.ps1')
$folder = New-GateFolder 'binding'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'

# The messages VB6 gives in procedure bodies. "Type mismatch" there is a conversion that is
# not allowed (UBE3021); in a constant it stays 4013 (constant folding).
$exitMessages = @('Exit Function not allowed in Sub or Property', 'Exit Property not allowed in Function or Sub',
    'Exit Sub not allowed in Function or Property', 'Exit For not within For...Next', 'Exit Do not within Do...Loop')
$codes = @{
    'Sub or Function not defined' = 3009; 'Argument not optional' = 3010
    'Wrong number of arguments or invalid property assignment' = 3011; 'Named argument not found' = 3012
    'Named argument already specified' = 3013; 'Argument in ParamArray may not be named' = 3014
    'ByRef argument type mismatch' = 3015; "Variable required - can't assign to this expression" = 3016
    'Expected Function or variable' = 3017; 'Expected Sub, Function, or Property' = 3018
    'Assignment to constant not permitted' = 3019
    'Function call on left-hand side of assignment must return Variant or Object' = 3020
    'Type mismatch' = 3021; 'Invalid qualifier' = 3022; 'Invalid or unqualified reference' = 3023
    'Invalid use of Me keyword' = 3024; 'Invalid use of property' = 3025
    "Can't assign to read-only property" = 3026; 'Label not defined' = 3027
    'For control variable already in use' = 3028; 'Invalid Next control variable reference' = 3029
    'Object required' = 3031; 'Expected array' = 3032; 'Wrong number of dimensions' = 3033
    "Can't assign to array" = 3034; 'With object must be user-defined type, Object, or Variant' = 3035
    'Method or data member not found' = 3004; 'Ambiguous name detected' = 2002
}
foreach ($message in $exitMessages) { $codes[$message] = 3030 }
Add-Vb6MessageCodes $codes

# The recorded VB6 results and the stated differences, by case name.
$results = Read-ProbeResults $probe
$vb6 = $results.Vb6
$differences = $results.Differences

# The values passed to Show in the main module's part of a /dump:bound output, in order, each
# as "<type>" or "<type>|<value as /dump:symbols writes it>".
function Get-ShownValues([string]$Output) {
    $part = ''
    if ($Output -match '(?s)== [^\r\n]*Main\.bas\r?\n(.*?)(\r?\n== |$)') { $part = $Matches[1] }
    $lines = @($part -split '\r?\n')
    $shown = @()
    for ($index = 0; $index -lt $lines.Count; $index++) {
        if ($lines[$index] -notmatch '^( *)Call Show \d+:\d+$') { continue }
        $depth = $Matches[1].Length + 2
        $at = $index + 1
        if ($at -lt $lines.Count -and $lines[$at] -match '^ *Convert\(ToVariant\) As Variant ' -and ($lines[$at].Length - $lines[$at].TrimStart().Length) -eq $depth) {
            $at++
            $depth += 2
        }
        $line = ''
        if ($at -lt $lines.Count -and ($lines[$at].Length - $lines[$at].TrimStart().Length) -eq $depth) { $line = $lines[$at].Trim() }
        if ($line -match '^Constant\((.*)\)(?: \S+)? As (.+?) \d+:\d+$') {
            $shown += "$($Matches[2])|$($Matches[1])"
        } elseif ($line -match ' As (.+?) \d+:\d+$') {
            $shown += $Matches[1]
        } else {
            $shown += "?$line"
        }
    }
    return , $shown
}

# Whether a value passed to Show agrees with what VB6 showed for it ("vt=<n>[ ...]").
function Test-ShownValue([string]$Value, [string]$Vb6Line) {
    if ($Value.StartsWith('?')) { return $false }
    $parts = $Value.Split('|', 2)
    $varType = Get-TypeVarType $parts[0]
    if ($varType -eq -1) { return $true }
    if ($Vb6Line -notmatch "^vt=$varType(\s|$)") { return $false }
    if ($parts.Count -eq 2 -and $parts[1] -ne '?') { return ((ConvertTo-ShowLine $parts[1]) -eq $Vb6Line) }
    return $true
}

# The list of VB6's library names that are "not built yet" (compiler\src\Vb6LibraryNames.bas)
# only shrinks: a name the library already declares publicly (a procedure, a Const, a Declare,
# a public variable or a member of a public Enum) must leave the list. The list goes away at
# the exit of S8 (compiler\Roadmap.md).
$listSource = [IO.File]::ReadAllText((Join-Path (Get-UbeRoot) 'compiler\src\Vb6LibraryNames.bas'))
$listed = @{}
foreach ($quoted in [regex]::Matches($listSource, '"([^"]*)"')) {
    foreach ($word in $quoted.Groups[1].Value.Split('|')) { if ($word) { $listed[$word.ToLower()] = $true } }
}
$declared = @()
foreach ($file in (Get-ChildItem -LiteralPath (Join-Path (Get-UbeRoot) 'std-lib\src') -Recurse -File -Include '*.bas', '*.cls')) {
    $inEnum = $false
    foreach ($line in [IO.File]::ReadAllLines($file.FullName)) {
        $text = $line.Trim()
        if ($inEnum) {
            if ($text -match '^End\s+Enum\b') { $inEnum = $false }
            elseif ($text -match '^\[?([A-Za-z_]\w*)\]?') { $declared += [pscustomobject]@{ Name = $Matches[1]; File = $file.Name } }
            continue
        }
        if ($text -match '^(Private|Friend)\b') { continue }
        if ($text -match '^(?:Public\s+|Global\s+)?Enum\s') { $inEnum = $true; continue }
        if ($text -match '^(?:Public\s+|Global\s+)?(?:Static\s+)?(?:Intrinsic\s+)?(?:Function|Sub|Property\s+(?:Get|Let|Set)|Const|Declare\s+(?:Function|Sub)|Convert|Operator)\s+\[?([A-Za-z_]\w*)') {
            $declared += [pscustomobject]@{ Name = $Matches[1]; File = $file.Name }
        } elseif ($text -match '^(?:Public|Global)\s+(?!(?:Type|Native|Event)\b)(?:WithEvents\s+)?\[?([A-Za-z_]\w*)') {
            $declared += [pscustomobject]@{ Name = $Matches[1]; File = $file.Name }
        }
    }
}
$stale = @($declared | Where-Object { $listed.ContainsKey($_.Name.TrimEnd('$').ToLower()) } | ForEach-Object { "$($_.Name) ($($_.File))" })
Test-Check ($listed.Count -gt 0 -and $stale.Count -eq 0) "Vb6LibraryNames lists $($listed.Count) names, none of them declared by the library" ("declared by the library and still listed: " + ($stale -join ', '))

$failures = 0
$work = Join-Path $root 'work'
foreach ($case in (Get-ModuleCases (Join-Path $probe 'cases.txt'))) {
    $built = Invoke-SeedModuleCase $work $exe $case '/dump:bound'
    $run = $built.Run
    $ube = $built.Result
    $values = @()
    if ($ube -eq 'built:') { $values = Get-ShownValues $run.Output }

    # What it must be.
    if ($differences.ContainsKey($case.Name)) {
        $expected = $differences[$case.Name]
        $ok = ($ube -eq $expected)
        $what = "the stated difference: $expected"
    } else {
        $expected = ConvertFrom-Vb6Result $vb6[$case.Name]
        # A run that ended in a run-time error showed nothing.
        $expected = ($expected -replace '\s*\(run: .*$', '')
        $what = "as VB6: $expected"
        if ($expected.StartsWith('refused:')) {
            $ok = ($ube -eq $expected)
        } elseif ($ube -ne 'built:') {
            $ok = $false
        } else {
            $shown = @(($expected -replace '^built:\s*', '') -split ';' | Where-Object { $_ })
            $ok = ($shown.Count -eq 0) -or ($shown.Count -eq $values.Count)
            for ($index = 0; $ok -and $index -lt $shown.Count; $index++) {
                $ok = Test-ShownValue $values[$index] $shown[$index]
            }
            if ($values.Count -gt 0) { $ube = "built: $($values -join '; ')" }
        }
    }
    if (-not $ok) { $failures++ }
    Test-Check $ok "$($case.Name): $what" "UBE: $ube`n$(Format-Run $run)"
}
Write-Output "Cases that differ: $failures"
Complete-Gate
