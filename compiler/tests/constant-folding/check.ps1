# Gate "constant folding" (Target-Design 6.10, 6.9), VB6 build: the constant folder
# (compiler\src\ConstantFold.bas and ConstantText.bas) gives VB6's value, kind and error for
# every operator and conversion, with the differences language-spec 3.10 and 3.11 make.
#
# VB6 builds FoldTest.vbp, written here from bootstrap\UBE-Bootstrap.vbp with the test
# module FoldTest.bas in place of HostEntry, so that the test program has every module the
# folder uses. The program reads the cases and writes one result per case.
#
# The cases and where their expected values come from:
# - every typed (TT, T) and Variant (VV, V) line of the recorded VB6 probe
#   compiler\vb6-measurements\probes\operators\kinds (vb6-native.txt) whose operands are the
#   probe's Boolean, Byte, Integer, Long, Single, Double, Currency, Date, String, Empty and
#   Null values, and its constant (CC) lines: VB6's recorded result, written as the probe
#   writes it, with the regional settings of the machine it was recorded on (Danish);
# - whole-number arithmetic on the limits of Byte, Integer, Long and LongLong, as constants
#   and in Variants, and on 128-bit values: [bigint] (language-spec 3.10, 3.11);
# - Single, Double, ^, \ and Mod beyond 128 bits, Currency to Decimal: 64-bit
#   PowerShell's [double] and [single] (SSE2) and [bigint];
# - conversions, text in arithmetic (EXPRESSIONS.md E10), number, string and date
#   literals, Like, and text written with the regional settings: expected values written
#   here, each with its source.
# Gate sources: compiler/src/ bootstrap/ std-lib/src/portable/ compiler/vb6-measurements/probes/operators/kinds/vb6-native.txt
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
if (-not [Environment]::Is64BitProcess) {
    Test-Check $false 'the gate runs in 64-bit PowerShell, whose [double] is SSE2'
    Complete-Gate
}
$root = Get-UbeRoot
$folder = New-GateFolder 'fold'

# ---------------------------------------------------------------------------------------
# Expected values
# ---------------------------------------------------------------------------------------

$kindNames = @{ Boolean = 'Boolean/11'; Byte = 'Byte/17'; Integer = 'Integer/2'; Long = 'Long/3'; LongLong = 'LongLong/20'
    Single = 'Single/4'; Double = 'Double/5'; Currency = 'Currency/6'; Decimal = 'Decimal/14'; Date = 'Date/7'
    String = 'String/8'; Empty = 'Empty/0'; Null = 'Null/1' }
$two64 = [bigint]::Pow(2, 64)
$two128 = [bigint]::Pow(2, 128)
$two127 = [bigint]::Pow(2, 127)
$max64 = [bigint]::Parse('9223372036854775807')

function Get-DoubleHex([double]$Value) { return [BitConverter]::DoubleToInt64Bits($Value).ToString('X16') }
function Get-SingleHex([single]$Value) { return [BitConverter]::ToInt32([BitConverter]::GetBytes($Value), 0).ToString('X8') }
function Get-Signed64([bigint]$Bits) {
    $Bits = [bigint]::Remainder($Bits, $two64)
    if ($Bits -lt 0) { $Bits += $two64 }
    if ($Bits -gt $max64) { return $Bits - $two64 }
    return $Bits
}
# "<high>:<low>" of a 128-bit value, as the test program writes it.
function Get-WideText([bigint]$Value) {
    $bits = [bigint]::Remainder($Value, $two128)
    if ($bits -lt 0) { $bits += $two128 }
    return "$(Get-Signed64 ([bigint]::Divide($bits, $two64))):$(Get-Signed64 ([bigint]::Remainder($bits, $two64)))"
}
# The nearest Double of a whole number, ties to even, worked out exactly.
function Get-BigDouble([bigint]$Value) {
    if ($Value -eq 0) { return [double]0 }
    $negative = $Value -lt 0
    $magnitude = [bigint]::Abs($Value)
    $length = 0
    $probe = $magnitude
    while ($probe -gt 0) { $probe = [bigint]::Divide($probe, 2); $length++ }
    $shift = [Math]::Max(0, $length - 53)
    $scale = [bigint]::Pow(2, $shift)
    $quotient = [bigint]::Divide($magnitude, $scale)
    $rest = $magnitude - $quotient * $scale
    if ($shift -gt 0) {
        $half = [bigint]::Pow(2, $shift - 1)
        if ($rest -gt $half -or ($rest -eq $half -and -not $quotient.IsEven)) { $quotient += 1 }
    }
    $result = [double]$quotient * [Math]::Pow(2, $shift)
    if ($negative) { $result = -$result }
    return $result
}
$wholeRank = @{ Byte = 1; Integer = 2; Long = 3; LongLong = 4 }
$wholeLimits = @{ Byte = @(0, 255); Integer = @(-32768, 32767); Long = @(-2147483648, 2147483647)
    LongLong = @([bigint]::Parse('-9223372036854775808'), $max64) }
# The kind a whole-number constant result takes: Kind when it fits, else the next wider.
function Get-NarrowestKind([bigint]$Value, [string]$Kind) {
    foreach ($candidate in 'Byte', 'Integer', 'Long', 'LongLong') {
        if ($wholeRank[$candidate] -lt $wholeRank[$Kind]) { continue }
        if ($Value -ge $wholeLimits[$candidate][0] -and $Value -le $wholeLimits[$candidate][1]) { return $candidate }
    }
    return $null
}
# A whole-number result (language-spec 3.10, 3.11): its kind, a 128-bit value beyond 64 bits
# between constants (Form 1), the nearest Double in a Variant (Form 2).
function Format-WholeResult([bigint]$Value, [string]$Kind, [int]$Form) {
    $narrowest = Get-NarrowestKind $Value $Kind
    if ($narrowest) { return "$($kindNames[$narrowest])/$Value" }
    if ($Form -eq 2) { return "Double/5/$(Get-DoubleHex (Get-BigDouble $Value))" }
    return "LongLong/20/wide $(Get-WideText $Value)"
}

# ---------------------------------------------------------------------------------------
# Cases
# ---------------------------------------------------------------------------------------

$cases = New-Object 'System.Collections.Generic.List[string]'
$expected = New-Object 'System.Collections.Generic.List[string]'
$groups = New-Object 'System.Collections.Generic.List[string]'
function Add-Case([string]$Group, [string]$Case, [string]$Result) { $groups.Add($Group); $cases.Add($Case); $expected.Add($Result) }
function Add-Setting([string]$Name) { Add-Case 'setting' "set $Name" 'ok' }
# Text with the characters that would split a case written as %xx.
function Get-Escaped([string]$Text) {
    $builder = New-Object Text.StringBuilder
    foreach ($character in $Text.ToCharArray()) {
        if ($character -eq ' ' -or $character -eq '%' -or $character -eq ':' -or [int]$character -gt 126) {
            [void]$builder.Append('%' + ([int]$character).ToString('X2'))
        } else { [void]$builder.Append($character) }
    }
    return $builder.ToString()
}

# The probe's operands (probes\operators\kinds\Main.bas, InitValues).
$probeValues = @{ Boolean = 'Boolean:True'; Byte = 'Byte:7'; Integer = 'Integer:5'; Long = 'Long:3'
    Single = "Single:$(Get-SingleHex 2.5)"; Double = "Double:$(Get-DoubleHex 1.25)"; Currency = 'Currency:105000'
    Date = "Date:$(Get-DoubleHex 3.25)"; String = 'String:12'; Empty = 'Empty:'; Null = 'Null:' }
$formOf = @{ TT = 0; T = 0; VV = 2; V = 2 }

# Where UBE gives another answer than the record, by language-spec 3.10 and 3.11: the
# record's line, and UBE's answer with the reason.
$differences = @{}

Add-Setting 'danish'
$record = Join-Path $root 'compiler\vb6-measurements\probes\operators\kinds\vb6-native.txt'
foreach ($line in [IO.File]::ReadAllLines($record)) {
    if ($line -match '^(TT|VV) (\w+) (\w+) (\w+)=(.+)$') {
        $forms = $Matches[1]; $operation = $Matches[2]; $left = $Matches[3]; $right = $Matches[4]; $result = $Matches[5]
        if ($operation -eq 'Is' -or -not $probeValues.ContainsKey($left) -or -not $probeValues.ContainsKey($right)) { continue }
        $case = "P op $operation $($formOf[$forms]) 0 $($probeValues[$left]) $($probeValues[$right])"
    } elseif ($line -match '^(T|V) (Negate|Not) (\w+)=(.+)$') {
        $forms = $Matches[1]; $operation = $Matches[2]; $right = $Matches[3]; $result = $Matches[4]
        if (-not $probeValues.ContainsKey($right)) { continue }
        $case = "P op $operation $($formOf[$forms]) 0 None: $($probeValues[$right])"
    } else { continue }
    $key = $line.Substring(0, $line.IndexOf('='))
    if ($differences.ContainsKey($key)) { $result = $differences[$key] }
    Add-Case "record $($forms)" $case $result
}
# The probe's constant lines (Constants), with their own operands.
$constantLines = @(
    @('CC Add Currency Double', 'P op Add 1 0 Currency:105000 Double:3FF4000000000000', 'Currency/6/11.75'),
    @('CC Multiply Currency Single', "P op Multiply 1 0 Currency:105000 Single:$(Get-SingleHex 2.5)", 'Double/5/26.25'),
    @('CC Divide Currency Currency', 'P op Divide 1 0 Currency:105000 Currency:20000', 'Double/5/5.25'),
    @('CC Divide Currency Integer', 'P op Divide 1 0 Currency:105000 Integer:2', 'Double/5/5.25'),
    @('CC And Null Integer 0', 'P op And 1 0 Null: Integer:0', 'Integer/2/0'),
    @('CC And Null Integer -1', 'P op And 1 0 Null: Integer:-1', 'Null/1/Null'),
    @('CC Or Null Integer 0', 'P op Or 1 0 Null: Integer:0', 'Null/1/Null'),
    @('CC Or Null Integer -1', 'P op Or 1 0 Null: Integer:-1', 'Integer/2/-1'),
    @('CC Or Null Integer 5', 'P op Or 1 0 Null: Integer:5', 'Integer/2/5'),
    @('CC And Null Integer 5', 'P op And 1 0 Null: Integer:5', 'Null/1/Null'),
    @('CC Imp Integer Null 0', 'P op Imp 1 0 Integer:0 Null:', 'Integer/2/-1'),
    @('CC Imp Integer Null -1', 'P op Imp 1 0 Integer:-1 Null:', 'Null/1/Null'),
    @('CC Imp Null Integer -1', 'P op Imp 1 0 Null: Integer:-1', 'Integer/2/-1'),
    @('CC Imp Null Integer 0', 'P op Imp 1 0 Null: Integer:0', 'Null/1/Null'),
    @('CC And Null Boolean False', 'P op And 1 0 Null: Boolean:False', 'Boolean/11/False'),
    @('CC Or Null Boolean True', 'P op Or 1 0 Null: Boolean:True', 'Boolean/11/True'),
    @('CC Xor Null Integer 0', 'P op Xor 1 0 Null: Integer:0', 'Null/1/Null'),
    @('CC Eqv Null Integer 0', 'P op Eqv 1 0 Null: Integer:0', 'Null/1/Null'),
    @('CC Join Null Null', 'P op Join 1 0 Null: Null:', 'Null/1/Null'),
    @('CC Join Null String', 'P op Join 1 0 Null: String:a', 'String/8/"a"'),
    # VB6: E6; language-spec 3.11 (E11): the rounded value works in 64 bits, a LongLong.
    @('CC IntegerDivide String Integer 3E9', 'P op IntegerDivide 1 0 String:3000000000 Integer:1', 'LongLong/20/3000000000'),
    # VB6: E6; language-spec 3.10: a Single result too large for a Single becomes a Double.
    @('CC Multiply Single Single overflow', "X op Multiply 1 0 Single:$(Get-SingleHex 3E+38) Single:$(Get-SingleHex 10)",
        "Double/5/$(Get-DoubleHex ([double][single]3E+38 * [double][single]10))"),
    @('CC Divide Single Single overflow', "X op Divide 1 0 Single:$(Get-SingleHex 3E+38) Single:$(Get-SingleHex 0.1)",
        "Double/5/$(Get-DoubleHex ([double][single]3E+38 / [double][single]0.1))"),
    @('CC Add Single Single overflow', "X op Add 1 0 Single:$(Get-SingleHex 3E+38) Single:$(Get-SingleHex 3E+38)",
        "Double/5/$(Get-DoubleHex ([double][single]3E+38 + [double][single]3E+38))"))
foreach ($item in $constantLines) { Add-Case 'record CC' $item[1] $item[2] }

# Whole-number arithmetic at the limits (language-spec 3.10, 3.11), as constants (Form 1)
# and in Variants (Form 2).
$wholeValues = @{ Byte = @('0', '7', '255'); Integer = @('-32768', '-1', '0', '1', '181', '32767')
    Long = @('-2147483648', '-1', '2', '46341', '2147483647')
    LongLong = @('-9223372036854775808', '-1', '3', '3037000500', '4294967296', '9223372036854775807') }
$pairs = @(@('Byte', 'Byte'), @('Integer', 'Integer'), @('Long', 'Long'), @('LongLong', 'LongLong'),
    @('Byte', 'Integer'), @('Integer', 'Long'), @('Long', 'LongLong'))
function Get-WholeExpected([string]$Operation, [bigint]$A, [bigint]$B, [string]$Kind, [int]$Form) {
    switch ($Operation) {
        'Add' { return Format-WholeResult ($A + $B) $Kind $Form }
        'Subtract' { return Format-WholeResult ($A - $B) $Kind $Form }
        'Multiply' { return Format-WholeResult ($A * $B) $Kind $Form }
        'IntegerDivide' { if ($B -eq 0) { return 'E11' }; return Format-WholeResult ([bigint]::Divide($A, $B)) $Kind $Form }
        'Modulo' { if ($B -eq 0) { return 'E11' }; return Format-WholeResult ([bigint]::Remainder($A, $B)) $Kind $Form }
    }
}
foreach ($form in 1, 2) {
    foreach ($pair in $pairs) {
        $kind = $pair[0]; if ($wholeRank[$pair[1]] -gt $wholeRank[$kind]) { $kind = $pair[1] }
        foreach ($a in $wholeValues[$pair[0]]) {
            foreach ($b in $wholeValues[$pair[1]]) {
                foreach ($operation in 'Add', 'Subtract', 'Multiply', 'IntegerDivide', 'Modulo') {
                    Add-Case "whole form $form" "X op $operation $form 0 $($pair[0]):$a $($pair[1]):$b" (Get-WholeExpected $operation ([bigint]::Parse($a)) ([bigint]::Parse($b)) $kind $form)
                }
            }
        }
    }
    foreach ($kind in 'Byte', 'Integer', 'Long', 'LongLong') {
        $resultKind = $kind; if ($kind -eq 'Byte') { $resultKind = 'Integer' }
        foreach ($a in $wholeValues[$kind]) {
            Add-Case "whole form $form" "X op Negate $form 0 None: ${kind}:$a" (Format-WholeResult (-[bigint]::Parse($a)) $resultKind $form)
        }
    }
}
# 128-bit values: an operand beyond 64 bits, and results beyond 128 bits, which go on as a
# Double of the Doubles of the operands (language-spec 3.11, "What still fails").
$wide64 = $two64; $wide100 = -[bigint]::Pow(2, 100); $wide126 = [bigint]::Pow(2, 126)
function Get-WideOperand([bigint]$Value) { return "Wide:$(Get-WideText $Value)" }
foreach ($item in @(
        @('Add', $wide126, $wide126), @('Multiply', $wide64, $wide64), @('Subtract', $wide100, $wide126),
        @('Multiply', $wide126, [bigint]4))) {
    $exact = switch ($item[0]) { 'Add' { $item[1] + $item[2] } 'Subtract' { $item[1] - $item[2] } 'Multiply' { $item[1] * $item[2] } }
    $x = Get-BigDouble $item[1]; $y = Get-BigDouble $item[2]
    $double = switch ($item[0]) { 'Add' { $x + $y } 'Subtract' { $x - $y } 'Multiply' { $x * $y } }
    if ($exact -ge -$two127 -and $exact -lt $two127) { $want = "LongLong/20/wide $(Get-WideText $exact)" } else { $want = "Double/5/$(Get-DoubleHex $double) beyond128" }
    $right = Get-WideOperand $item[2]; if ($item[2] -eq 4) { $right = 'LongLong:4' }
    Add-Case 'wide' "X op $($item[0]) 1 0 $(Get-WideOperand $item[1]) $right" $want
}
Add-Case 'wide' "X op Multiply 1 0 $(Get-WideOperand $wide64) LongLong:3" "LongLong/20/wide $(Get-WideText (3 * $wide64))"
Add-Case 'wide' "X op IntegerDivide 1 0 $(Get-WideOperand $wide64) LongLong:2" "LongLong/20/wide $(Get-WideText ([bigint]::Pow(2, 63)))"
Add-Case 'wide' "X op IntegerDivide 1 0 $(Get-WideOperand $wide64) LongLong:4294967296" 'LongLong/20/4294967296'
Add-Case 'wide' "X op Modulo 1 0 $(Get-WideOperand $wide64) Integer:7" "LongLong/20/$([bigint]::Remainder($wide64, 7))"
Add-Case 'wide' "X op Subtract 1 0 $(Get-WideOperand $wide64) LongLong:1" "LongLong/20/wide $(Get-WideText ($wide64 - 1))"
Add-Case 'wide' "X op Greater 1 0 $(Get-WideOperand $wide64) LongLong:9223372036854775807" 'Boolean/11/True'
Add-Case 'wide' "X op Less 1 0 $(Get-WideOperand $wide100) LongLong:-9223372036854775808" 'Boolean/11/True'
Add-Case 'wide' "X op And 1 0 $(Get-WideOperand $wide64) LongLong:-1" "LongLong/20/wide $(Get-WideText $wide64)"
Add-Case 'wide' "X conv Double $(Get-WideOperand $wide64)" "Double/5/$(Get-DoubleHex 18446744073709551616.0)"
Add-Case 'wide' "X conv Long $(Get-WideOperand $wide64)" 'E6'
Add-Case 'wide' "X conv LongLong $(Get-WideOperand $wide64)" 'E6'

# Single, Double, ^, \ and Mod (SSE2 and [bigint]; EXPRESSIONS.md summary table, E11).
$e300 = [bigint]1E+300; $e19 = [bigint]1E+19
foreach ($item in @(
        @("X op Multiply 1 0 Double:$(Get-DoubleHex 1E+308) Integer:10", 'E6'),
        @('X op Divide 1 0 Integer:0 Integer:0', 'E6'),
        @('X op Divide 1 0 Integer:1 Integer:0', 'E11'),
        @('X op Divide 2 0 Integer:1 Integer:0', 'E6'),
        @('X op IntegerDivide 1 0 Integer:5 Integer:0', 'E11'),
        @('X op Modulo 1 0 Integer:5 Integer:0', 'E11'),
        @('X op Power 1 0 Integer:0 Integer:-1', 'E5'),
        @("X op Power 1 0 Integer:-8 Double:$(Get-DoubleHex (1.0 / 3.0))", 'E5'),
        @('X op Power 1 0 Integer:2 Integer:10', "Double/5/$(Get-DoubleHex 1024)"),
        @('X op Power 1 0 Integer:2 Integer:-1', "Double/5/$(Get-DoubleHex 0.5)"),
        @('X op Divide 1 0 Integer:1 Integer:3', "Double/5/$(Get-DoubleHex (1.0 / 3.0))"),
        @("X op IntegerDivide 1 0 Integer:7 Double:$(Get-DoubleHex 3000000000)", 'Long/3/0'),
        @("X op IntegerDivide 1 0 Double:$(Get-DoubleHex 1E+300) Integer:7", "Double/5/$(Get-DoubleHex (Get-BigDouble ([bigint]::Divide($e300, 7))))"),
        @("X op Modulo 1 0 Double:$(Get-DoubleHex 1E+300) Integer:7", "Double/5/$(Get-DoubleHex ([double][int][bigint]::Remainder($e300, 7)))"),
        @("X op Modulo 1 0 Double:$(Get-DoubleHex 1E+19) Integer:7", "Long/3/$([bigint]::Remainder($e19, 7))"),
        @("X op IntegerDivide 1 0 Double:$(Get-DoubleHex 1E+19) Integer:1", "LongLong/20/wide $(Get-WideText $e19)"),
        @("X op And 1 0 Double:$(Get-DoubleHex 1E+300) Integer:1", 'E6'),
        @("X op Not 1 0 None: Double:$(Get-DoubleHex 1E+20)", "LongLong/20/wide $(Get-WideText (-([bigint]1E+20) - 1))"),
        @("X op IntegerDivide 1 0 Double:$(Get-DoubleHex 2.5) Integer:1", 'Long/3/2'),
        @("X op IntegerDivide 1 0 Double:$(Get-DoubleHex 3.5) Integer:1", 'Long/3/4'),
        @("X op IntegerDivide 1 0 Currency:105000 Integer:2", 'Long/3/5'),
        @("X op Add 1 0 Date:$(Get-DoubleHex 3.25) Double:$(Get-DoubleHex 1E+10)", "Double/5/$(Get-DoubleHex (3.25 + 1E+10))"),
        @("X op Add 1 0 Date:$(Get-DoubleHex 3.25) Integer:1", "Date/7/$(Get-DoubleHex 4.25)"))) {
    Add-Case 'float' $item[0] $item[1]
}
# Currency (language-spec 3.11): a product rounded to ten-thousandths, ties to even; a
# result beyond Currency becomes a Decimal (96 bits, 4 places).
$currencyMax = [bigint]::Parse('9223372036854775807'); $currencyMin = -$currencyMax - 1
function Get-DecimalText([bigint]$Scaled) {
    $magnitude = [bigint]::Abs($Scaled)
    $text = "$(Get-Signed64 ([bigint]::Divide($magnitude, $two64)) ):$(Get-Signed64 ([bigint]::Remainder($magnitude, $two64)))/4"
    if ($Scaled -lt 0) { $text = '-' + $text }
    return "Decimal/14/$text"
}
foreach ($item in @(
        @('X op Multiply 1 0 Currency:15000 Currency:15000', 'Currency/6/22500'),
        @('X op Multiply 1 0 Currency:1 Currency:5000', 'Currency/6/0'),
        @('X op Multiply 1 0 Currency:3 Currency:5000', 'Currency/6/2'),
        @('X op Multiply 1 0 Currency:-3 Currency:5000', 'Currency/6/-2'),
        @('X op Multiply 1 0 Currency:9223372036854770000 Integer:10', (Get-DecimalText ([bigint]::Parse('9223372036854770000') * 10))),
        @("X op Add 1 0 Currency:$currencyMax Currency:$currencyMax", (Get-DecimalText (2 * $currencyMax))),
        @("X op Negate 1 0 None: Currency:$currencyMin", (Get-DecimalText (-$currencyMin))),
        @('X op Add 1 0 Currency:105000 Integer:2', 'Currency/6/125000'))) {
    Add-Case 'currency' $item[0] $item[1]
}
# Text in arithmetic and conversions in declarations (EXPRESSIONS.md E10, summary table),
# with the Danish settings E10 was measured with.
$ten = Get-DoubleHex 10
foreach ($item in @(
        @('X op Add 1 0 String:5 Integer:5', "Double/5/$ten"),
        @('X op Add 1 0 Integer:5 String:5', "Double/5/$ten"),
        @('X op Multiply 1 0 String:5 String:2', "Double/5/$ten"),
        @('X op Subtract 1 0 String:5 Integer:2', "Double/5/$(Get-DoubleHex 3)"),
        @('X op Add 1 0 String:&H10 Integer:0', "Double/5/$(Get-DoubleHex 16)"),
        @('X op Add 1 0 String:1,5 Integer:1', "Double/5/$(Get-DoubleHex 2.5)"),
        @('X op Add 1 0 String:1.5 Integer:1', "Double/5/$(Get-DoubleHex 16)"),
        @('X op Add 1 0 String:5 String:5', 'String/8/"55"'),
        @('X op Add 1 0 String:abc Integer:5', 'E13'),
        @("X conv Double String:1,5", "Double/5/$(Get-DoubleHex 1.5)"),
        @("X conv Double String:1.5", "Double/5/$(Get-DoubleHex 15)"),
        @('X conv Long String:12', 'Long/3/12'),
        @('X conv Boolean String:True', 'Boolean/11/True'),
        @('X conv Long String:abc', 'E13'),
        @('X conv Integer String:40000', 'E6'),
        @('X conv Integer Long:40000', 'E6'),
        @('X conv Byte Integer:-1', 'E6'),
        @("X conv Integer Double:$(Get-DoubleHex 1E+300)", 'E6'),
        @("X conv Long Double:$(Get-DoubleHex 3000000000)", 'E6'),
        @('X conv Byte Boolean:True', 'Byte/17/255'),
        @('X conv Integer Boolean:True', 'Integer/2/-1'),
        @("X conv Integer Double:$(Get-DoubleHex 2.5)", 'Integer/2/2'),
        @("X conv Integer Double:$(Get-DoubleHex -2.5)", 'Integer/2/-2'),
        @('X conv Long Currency:25000', 'Long/3/2'),
        @('X conv Long Currency:35000', 'Long/3/4'),
        @("X conv Currency Double:$(Get-DoubleHex (1.0 / 3.0))", 'Currency/6/3333'),
        @("X conv Single Double:$(Get-DoubleHex 1E+300)", 'E6'),
        @("X conv Date Double:$(Get-DoubleHex 1E+10)", 'E6'),
        @('X conv Date String:12', "Date/7/$(Get-DoubleHex 12)"),
        @("X conv String Date:$(Get-DoubleHex 3.25)", 'String/8/"02-01-1900 06:00:00"'),
        @("X conv String Date:$(Get-DoubleHex 0)", 'String/8/"00:00:00"'),
        @("X conv String Date:$(Get-DoubleHex 36526)", 'String/8/"01-01-2000"'),
        @("X conv String Date:$(Get-DoubleHex -1.25)", 'String/8/"29-12-1899 06:00:00"'),
        @('X conv String Currency:105000', 'String/8/"10,5"'),
        @('X conv String Currency:-1', 'String/8/"-0,0001"'),
        @("X conv String Double:$(Get-DoubleHex 1E+20)", 'String/8/"1E+20"'),
        @("X conv String Double:$(Get-DoubleHex 0.25)", 'String/8/"0,25"'),
        @('X conv String Null:', 'E94'),
        @('X conv Long Empty:', 'Long/3/0'),
        @('X conv String Empty:', 'String/8/""'))) {
    Add-Case 'conversion' $item[0] $item[1]
}
Add-Setting 'plain'
Add-Case 'conversion' "X conv String Double:$(Get-DoubleHex 1.25)" 'String/8/"1.25"'
Add-Case 'conversion' "X conv String Date:$(Get-DoubleHex 36526.5)" 'String/8/"1/1/2000 12:00:00 PM"'
Add-Case 'conversion' 'X conv Double String:1,000.5' "Double/5/$(Get-DoubleHex 1000.5)"
Add-Case 'conversion' 'X conv Double String:%20-2.5E2%20' "Double/5/$(Get-DoubleHex -250)"
Add-Case 'conversion' 'X conv Double String:1e' 'E13'

# Number literals (VB6's kinds; hex beyond 32 bits a LongLong), string and date literals.
# Flags: base (1 hex, 2 octal) + 4 point or exponent + 8 D exponent + suffix * 1024
# (1 %, 2 &, 3 !, 4 #, 5 @, 7 &&).
foreach ($item in @(
        @('0 5', 'Integer/2/5'), @('0 32767', 'Integer/2/32767'), @('0 32768', 'Long/3/32768'),
        @('0 2147483648', "Double/5/$(Get-DoubleHex 2147483648)"),
        @('1 &HFFFF', 'Integer/2/-1'), @('2049 &HFFFF&', 'Long/3/65535'), @('1 &H8000', 'Integer/2/-32768'),
        @('1 &HFFFFFFFF', 'Long/3/-1'), @('1 &H100000000', 'LongLong/20/4294967296'),
        @('1 &HFFFFFFFFFFFFFFFF', 'LongLong/20/-1'), @('1 &H10000000000000000', 'E6'), @('1025 &H10000%', 'E6'),
        @('1024 40000%', 'E6'), @('1028 1.5%', 'E13'), @('12 1D5', "Double/5/$(Get-DoubleHex 100000)"),
        @('3076 2.5e-1!', "Single/4/$(Get-SingleHex 0.25)"), @('5124 10.5@', 'Currency/6/105000'),
        @('5124 922337203685477.5807@', 'Currency/6/9223372036854775807'), @('5124 922337203685477.5808@', 'E6'),
        @('5120 7@', 'Currency/6/70000'), @('5124 0.00005@', 'Currency/6/0'), @('5124 0.00015@', 'Currency/6/2'),
        @('5124 1E3@', 'Currency/6/10000000'),
        @('7168 7&&', 'LongLong/20/7'), @('2 &17', 'Integer/2/15'), @('2050 &O17&', 'Long/3/15'),
        @('4 .5', "Double/5/$(Get-DoubleHex 0.5)"), @('4096 3#', "Double/5/$(Get-DoubleHex 3)"),
        @('3072 3!', "Single/4/$(Get-SingleHex 3)"), @('2048 5&', 'Long/3/5'))) {
    Add-Case 'literal' "X lit $($item[0])" $item[1]
}
Add-Case 'literal' 'X str "abc"' 'String/8/"abc"'
Add-Case 'literal' 'X str "a""b"' 'String/8/"a"b"'
Add-Case 'literal' 'X str """"' 'String/8/"""'
Add-Case 'literal' 'X str ""' 'String/8/""'
function Get-DateHex([string]$Text) { return Get-DoubleHex ([datetime]::Parse($Text, [Globalization.CultureInfo]::InvariantCulture).ToOADate()) }
foreach ($item in @(
        @('#1/1/2000#', "Date/7/$(Get-DateHex '2000-01-01')"), @('#12/30/1899#', "Date/7/$(Get-DoubleHex 0)"),
        @('#1/1/2000%2012:00:00%20PM#', "Date/7/$(Get-DateHex '2000-01-01T12:00:00')"),
        @('#2000-01-15#', "Date/7/$(Get-DateHex '2000-01-15')"), @('#13/1/2000#', "Date/7/$(Get-DateHex '2000-01-13')"),
        @('#2/29/2000#', "Date/7/$(Get-DateHex '2000-02-29')"), @('#2/30/2000#', 'E13'), @('#2/29/1900#', 'E13'),
        @('#1/1#', 'NB'), @('#Jan%205,%202001#', "Date/7/$(Get-DateHex '2001-01-05')"),
        @('#6:00:00%20AM#', "Date/7/$(Get-DoubleHex 0.25)"), @('#12/29/1899%206:00#', "Date/7/$(Get-DoubleHex -1.25)"),
        @('#1/1/100#', "Date/7/$(Get-DateHex '0100-01-01')"), @('#12/31/9999#', "Date/7/$(Get-DateHex '9999-12-31')"),
        @('#1/1/99#', "Date/7/$(Get-DateHex '1999-01-01')"), @('#1/1/29#', "Date/7/$(Get-DateHex '2029-01-01')"),
        @('#12:30%20PM#', "Date/7/$(Get-DoubleHex (45000.0 / 86400.0))"), @('#25:00#', 'E13'))) {
    Add-Case 'literal' "X date $($item[0])" $item[1]
}

# Like (Option Compare Binary), and the text compare mode, not built yet.
foreach ($item in @(
        @('abc', 'a*', 'True'), @('abc', 'a?c', 'True'), @('abc', '[a-c]bc', 'True'), @('xbc', '[!x]bc', 'False'),
        @('a5c', 'a#c', 'True'), @('abc', '*c', 'True'), @('abc', '*b', 'False'), @('', '*', 'True'), @('', '', 'True'),
        @('a', '', 'False'), @('abc', 'a[]bc', 'True'), @('aXb', 'a[!a-z]b', 'True'), @('a-b', 'a[-]b', 'True'),
        @('aBc', 'abc', 'False'), @('abcabd', '*ab?', 'True'), @('ab', 'a*b*', 'True'))) {
    Add-Case 'like' "X op Like 1 0 String:$(Get-Escaped $item[0]) String:$(Get-Escaped $item[1])" "Boolean/11/$($item[2])"
}
Add-Case 'like' 'X op Like 1 0 String:a String:[' 'E93'
Add-Case 'like' 'X op Like 1 0 String:a String:[z-a]' 'E93'
Add-Case 'like' 'X op Like 1 1 String:a String:A' 'NB'
Add-Case 'like' 'X op Equal 1 1 String:a String:A' 'NB'
Add-Case 'like' 'X op Less 1 0 String:a String:b' 'Boolean/11/True'

[IO.File]::WriteAllLines((Join-Path $folder 'cases.txt'), $cases.ToArray())

# ---------------------------------------------------------------------------------------
# The test program: the seed's modules with FoldTest in place of HostEntry
# ---------------------------------------------------------------------------------------

$seedProject = Join-Path $root 'bootstrap\UBE-Bootstrap.vbp'
$seedFolder = Split-Path $seedProject -Parent
$lines = New-Object 'System.Collections.Generic.List[string]'
$lines.Add('Type=Exe')
foreach ($line in [IO.File]::ReadAllLines($seedProject)) {
    if ($line -match '^Module=(\w+);\s*(.+)$') {
        if ($Matches[1] -eq 'HostEntry') { continue }
        $lines.Add("Module=$($Matches[1]); $([IO.Path]::GetFullPath((Join-Path $seedFolder $Matches[2].Trim())))")
    }
}
$lines.Add("Module=FoldTest; $(Join-Path $PSScriptRoot 'FoldTest.bas')")
foreach ($line in 'Startup="Sub Main"', 'Title="FoldTest"', 'ExeName32="FoldTest.exe"', 'Name="FoldGate"', 'CompatibleMode="0"',
    'VersionCompanyName=""', 'CompilationType=0', 'OptimizationType=0', 'BoundsCheck=0', 'OverflowCheck=0', 'FlPointCheck=0',
    'MaxNumberOfThreads=1') { $lines.Add($line) }
$testProject = Join-Path $folder 'FoldTest.vbp'
[IO.File]::WriteAllLines($testProject, $lines.ToArray())

$build = Invoke-Vb6Make -Project $testProject -OutDir $folder
Test-Check ($build.ExitCode -eq 0) 'VB6 builds the folding test program' $build.Log
if ($build.ExitCode -ne 0) { Complete-Gate }
$run = Invoke-Program -Path (Join-Path $folder 'FoldTest.exe') -Arguments @($folder) -TimeoutSeconds 600
Test-Check ($run.ExitCode -eq 0 -and -not $run.TimedOut) 'the folding test program runs to its end' (Format-Run $run)
Write-Output "$($cases.Count) cases in $($run.Milliseconds) ms"
$resultsPath = Join-Path $folder 'results.txt'
$results = @()
if (Test-Path -LiteralPath $resultsPath) { $results = [IO.File]::ReadAllLines($resultsPath) }
Test-Check ($results.Count -eq $cases.Count) "one result per case ($($results.Count) of $($cases.Count))"

# Each group is one check; its failures are listed (at most 40 each).
$byGroup = [ordered]@{}
for ($index = 0; $index -lt [Math]::Min($results.Count, $cases.Count); $index++) {
    $group = $groups[$index]
    if (-not $byGroup.Contains($group)) { $byGroup[$group] = New-Object 'System.Collections.Generic.List[string]'; $byGroup[$group + '#'] = 0 }
    $byGroup[$group + '#']++
    if ($results[$index] -cne $expected[$index]) {
        $byGroup[$group].Add("$($cases[$index]): got '$($results[$index])', expected '$($expected[$index])'")
    }
}
foreach ($key in @($byGroup.Keys)) {
    if ($key.EndsWith('#')) { continue }
    $failures = $byGroup[$key]
    Test-Check ($failures.Count -eq 0) "$key agrees on all $($byGroup[$key + '#']) cases" (($failures | Select-Object -First 40) -join "`n")
}
Complete-Gate
