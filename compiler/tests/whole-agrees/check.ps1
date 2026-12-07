# Gate "Whole agrees" (Target-Design 9.3 and 5.6), VB6 build: every operation of
# bootstrap\host\Whole.bas on edge values and random pairs gives the exact result, which
# PowerShell works out with [bigint] and [long]. VB6 builds WholeTest.vbp (Whole.bas and the
# test module WholeTest.bas) into a temporary folder; the program reads the cases and writes
# one result per case.
#
# Covered: 0, +-1, the Long and 64-bit limits and their neighbours, the multiplication
# boundary near 2^31.5, every arithmetic operation returning False on overflow, division
# and Mod by zero returning False, -2^63 \ -1 and -2^63 Mod -1 (VB6's own Mod fails there
# with error 6), Mod with the sign of the dividend as VB6 works it out, And/Or/Xor/Not on
# 64 bits, logical shifts by 0 to 63 and outside that range, decimal, hex and octal text
# in and decimal and hex text out, WholeToLong, WholeFromLong, and a result written into
# its own operands.
# The 128-bit part: every operation of compiler\src\WideArithmetic.bas (Target-Design
# 6.10) on edge values and 1,000 random pairs, against [bigint]: + - * \ Mod, negation,
# compare, And/Or/Xor/Not, to and from 64 bits, False (with the result unchanged) beyond
# 128 bits, for a divisor of 0 and for -2^127 \ -1, and a result written into its operands.
# Gate sources: bootstrap/host/Whole.bas compiler/src/WideArithmetic.bas
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'whole'

$min = [bigint]::Parse('-9223372036854775808')
$max = [bigint]::Parse('9223372036854775807')
$two64 = [bigint]::Pow(2, 64)
$longMin = [bigint](-2147483648)
$longMax = [bigint]2147483647

function Test-Fits([bigint]$Value) { return ($Value -ge $min -and $Value -le $max) }
# The 64 bits of a value as an unsigned number.
function Get-Bits([bigint]$Value) { if ($Value -lt 0) { return $Value + $two64 } return $Value }
# The signed value of 64 bits given as an unsigned number (taken modulo 2^64).
function Get-Signed([bigint]$Bits) {
    $Bits = [bigint]::Remainder($Bits, $two64)
    if ($Bits -lt 0) { $Bits += $two64 }
    if ($Bits -gt $max) { return $Bits - $two64 }
    return $Bits
}
function Format-Checked([bigint]$Value) { if (Test-Fits $Value) { return "ok $Value" } return 'false' }

# The expected result of reading text with WholeFromText.
function Get-TextExpected([string]$Text) {
    if ($Text -match '^-?[0-9]+$') {
        return Format-Checked ([bigint]::Parse($Text))
    }
    if ($Text -match '^&[Hh]([0-9A-Fa-f]+)$') {
        $value = [bigint]::Parse('0' + $Matches[1], [Globalization.NumberStyles]::AllowHexSpecifier)
        if ($value -ge $two64) { return 'false' }
        return "ok $(Get-Signed $value)"
    }
    if ($Text -match '^&[Oo]([0-7]+)$') {
        $value = [bigint]::Zero
        foreach ($digit in $Matches[1].ToCharArray()) { $value = $value * 8 + [int]([string]$digit) }
        if ($value -ge $two64) { return 'false' }
        return "ok $(Get-Signed $value)"
    }
    return 'false'
}

# The expected result line of a case.
function Get-Expected([string]$Operation, [bigint]$A, [bigint]$B) {
    switch ($Operation) {
        'add' { return Format-Checked ($A + $B) }
        'sub' { return Format-Checked ($A - $B) }
        'mul' { return Format-Checked ($A * $B) }
        'div' { if ($B -eq 0) { return 'false' }; return Format-Checked ([bigint]::Divide($A, $B)) }
        'mod' {
            if ($B -eq 0) { return 'false' }
            if (-not (Test-Fits ([bigint]::Divide($A, $B)))) { return 'false' }
            return "ok $([bigint]::Remainder($A, $B))"
        }
        'neg' { return Format-Checked (-$A) }
        'and' { return [string]([long]$A -band [long]$B) }
        'or' { return [string]([long]$A -bor [long]$B) }
        'xor' { return [string]([long]$A -bxor [long]$B) }
        'not' { return [string](-bnot [long]$A) }
        'shl' { if ($B -lt 0 -or $B -gt 63) { return '0' }; return [string](Get-Signed ((Get-Bits $A) * [bigint]::Pow(2, [int]$B))) }
        'shr' { if ($B -lt 0 -or $B -gt 63) { return '0' }; return [string](Get-Signed ([bigint]::Divide((Get-Bits $A), [bigint]::Pow(2, [int]$B)))) }
        'cmp' { return [string]$A.CompareTo($B) }
        'hex' { return ('{0:X}' -f [long]$A) }
        'dec' { return [string]$A }
        'tolong' { if ($A -ge $longMin -and $A -le $longMax) { return "ok $A" }; return 'false' }
        'self' { return Format-Checked ($A + $A) }
    }
    throw "No expected value for $Operation"
}

# The edge values, and random values over the whole range and near zero (fixed seed).
$edges = @('0', '1', '-1', '2', '-2', '3', '-3', '7', '-7', '10', '-10', '255', '-256',
    '2147483647', '-2147483648', '2147483648', '-2147483649', '4294967295', '4294967296', '-4294967296',
    '3037000499', '3037000500', '-3037000499', '-3037000500', '4611686018427387904', '-4611686018427387904',
    '9223372036854775807', '9223372036854775806', '-9223372036854775808', '-9223372036854775807',
    '1234567890123456789', '-987654321987654321') | ForEach-Object { [bigint]::Parse($_) }
$random = New-Object Random 20261206
$buffer = New-Object byte[] 8
function Get-RandomValue {
    $random.NextBytes($buffer)
    $value = [bigint][BitConverter]::ToInt64($buffer, 0)
    switch ($random.Next(4)) {
        0 { return $value }
        1 { return [bigint]::Divide($value, [bigint]::Pow(2, 32)) }
        2 { return [bigint]::Divide($value, [bigint]::Pow(2, 48)) }
        default { return [bigint]::Divide($value, [bigint]::Pow(2, 1 + $random.Next(62))) }
    }
}
$randomValues = @(1..2000 | ForEach-Object { Get-RandomValue })

$cases = New-Object 'System.Collections.Generic.List[string]'
$expected = New-Object 'System.Collections.Generic.List[string]'
function Add-Case([string]$Case, [string]$Result) { $cases.Add($Case); $expected.Add($Result) }

$binary = 'add', 'sub', 'mul', 'div', 'mod', 'and', 'or', 'xor', 'cmp'
foreach ($a in $edges) {
    foreach ($b in $edges) { foreach ($operation in $binary) { Add-Case "$operation $a $b" (Get-Expected $operation $a $b) } }
    foreach ($operation in 'neg', 'not', 'hex', 'dec', 'tolong', 'self') { Add-Case "$operation $a" (Get-Expected $operation $a 0) }
    foreach ($count in -1, 0, 1, 2, 31, 32, 33, 47, 62, 63, 64, 1000) {
        Add-Case "shl $a $count" (Get-Expected 'shl' $a $count)
        Add-Case "shr $a $count" (Get-Expected 'shr' $a $count)
    }
}
for ($index = 0; $index -lt $randomValues.Count; $index += 2) {
    $a = $randomValues[$index]
    $b = $randomValues[$index + 1]
    foreach ($operation in $binary) { Add-Case "$operation $a $b" (Get-Expected $operation $a $b) }
    foreach ($operation in 'neg', 'not', 'hex', 'tolong') { Add-Case "$operation $a" (Get-Expected $operation $a 0) }
    $count = $random.Next(64)
    Add-Case "shl $a $count" (Get-Expected 'shl' $a $count)
    Add-Case "shr $a $count" (Get-Expected 'shr' $a $count)
}
# Text in: decimal, hex and octal, at and past the limits, and malformed text.
$texts = @('0', '-0', '00012', '9223372036854775807', '9223372036854775808', '-9223372036854775808',
    '-9223372036854775809', '99999999999999999999999999999999', '&H0', '&hff', '&H7FFFFFFFFFFFFFFF',
    '&H8000000000000000', '&HFFFFFFFFFFFFFFFF', '&H10000000000000000', '&H00000000000000000001', '&O17', '&o777',
    '&O777777777777777777777', '&O1777777777777777777777', '&O2000000000000000000000', '<empty>', '-', '&H', '&O',
    '&HG', '&O8', '12a', '<space>1', '1<space>','+1', '--1', '&X1', '1.5', '1e3', '&H-1', '&1')
foreach ($text in $texts) {
    $literal = $text
    if ($text -eq '<empty>') { $literal = '' }
    $literal = $literal.Replace('<space>', ' ')
    Add-Case "text $text" (Get-TextExpected $literal)
}
foreach ($value in 0, 1, -1, 2147483647, -2147483648, 65536, -65536) { Add-Case "long $value" "ok $value" }

# The 128-bit part (compiler\src\WideArithmetic.bas, Target-Design 6.10): a value is
# written "<high>:<low>", the signed upper half and the lower 64 bits as a signed number.
$two127 = [bigint]::Pow(2, 127)
$two128 = [bigint]::Pow(2, 128)
function Test-WideFits([bigint]$Value) { return ($Value -ge -$two127 -and $Value -lt $two127) }
function Format-Wide([bigint]$Value) {
    $bits = [bigint]::Remainder($Value, $two128)
    if ($bits -lt 0) { $bits += $two128 }
    $low = Get-Signed ([bigint]::Remainder($bits, $two64))
    $high = Get-Signed ([bigint]::Divide($bits, $two64))
    return "${high}:$low"
}
function Format-WideChecked([bigint]$Value) { if (Test-WideFits $Value) { return "ok $(Format-Wide $Value)" } return 'false' }
function Get-WideExpected([string]$Operation, [bigint]$A, [bigint]$B) {
    switch ($Operation) {
        'wadd' { return Format-WideChecked ($A + $B) }
        'wsub' { return Format-WideChecked ($A - $B) }
        'wmul' { return Format-WideChecked ($A * $B) }
        'wdiv' { if ($B -eq 0) { return 'false' }; return Format-WideChecked ([bigint]::Divide($A, $B)) }
        'wmod' {
            if ($B -eq 0) { return 'false' }
            if (-not (Test-WideFits ([bigint]::Divide($A, $B)))) { return 'false' }
            return "ok $(Format-Wide ([bigint]::Remainder($A, $B)))"
        }
        'wneg' { return Format-WideChecked (-$A) }
        'wcmp' { return [string]$A.CompareTo($B) }
        'wand' { return Format-Wide ([bigint]::op_BitwiseAnd($A, $B)) }
        'wor' { return Format-Wide ([bigint]::op_BitwiseOr($A, $B)) }
        'wxor' { return Format-Wide ([bigint]::op_ExclusiveOr($A, $B)) }
        'wnot' { return Format-Wide ([bigint]::op_OnesComplement($A)) }
        'wto' { if (Test-Fits $A) { return "ok $A" }; return 'false' }
        'wself' { return Format-WideChecked ($A * $A) }
    }
    throw "No expected value for $Operation"
}
# Edges: the 64-bit and 128-bit limits and their neighbours, carries between the halves,
# and the multiplication boundary near 2^63.5 (13043817825332782212 squared is just
# below 2^127).
$wideEdges = @('0', '1', '-1', '2', '-3', '255', '-256', '9223372036854775807', '9223372036854775808',
    '-9223372036854775808', '-9223372036854775809', '18446744073709551615', '18446744073709551616',
    '-18446744073709551616', '-18446744073709551617', '13043817825332782212', '13043817825332782213',
    '-13043817825332782212', '-13043817825332782213', '79228162514264337593543950336',
    '85070591730234615865843651857942052864', '-85070591730234615865843651857942052864',
    '170141183460469231731687303715884105727', '170141183460469231731687303715884105726',
    '-170141183460469231731687303715884105728', '-170141183460469231731687303715884105727',
    '123456789012345678901234567890123456789', '-98765432109876543210987654321') | ForEach-Object { [bigint]::Parse($_) }
$wideBuffer = New-Object byte[] 17
function Get-RandomWide {
    $random.NextBytes($wideBuffer)
    $wideBuffer[16] = 0
    $value = (New-Object Numerics.BigInteger (, $wideBuffer)) - $two127
    return [bigint]::Divide($value, [bigint]::Pow(2, $random.Next(127)))
}
$wideBinary = 'wadd', 'wsub', 'wmul', 'wdiv', 'wmod', 'wcmp', 'wand', 'wor', 'wxor'
foreach ($a in $wideEdges) {
    foreach ($b in $wideEdges) { foreach ($operation in $wideBinary) { Add-Case "$operation $(Format-Wide $a) $(Format-Wide $b)" (Get-WideExpected $operation $a $b) } }
    foreach ($operation in 'wneg', 'wnot', 'wto', 'wself') { Add-Case "$operation $(Format-Wide $a)" (Get-WideExpected $operation $a 0) }
}
for ($index = 0; $index -lt 1000; $index++) {
    $a = Get-RandomWide
    $b = Get-RandomWide
    foreach ($operation in $wideBinary) { Add-Case "$operation $(Format-Wide $a) $(Format-Wide $b)" (Get-WideExpected $operation $a $b) }
    foreach ($operation in 'wneg', 'wnot', 'wto') { Add-Case "$operation $(Format-Wide $a)" (Get-WideExpected $operation $a 0) }
}
foreach ($a in $edges) { Add-Case "wfrom $a" (Format-Wide $a) }

[IO.File]::WriteAllLines((Join-Path $folder 'cases.txt'), $cases.ToArray())

$build = Invoke-Vb6Make -Project (Join-Path $PSScriptRoot 'WholeTest.vbp') -OutDir $folder
Test-Check ($build.ExitCode -eq 0) 'VB6 builds the Whole test program' $build.Log
if ($build.ExitCode -ne 0) { Complete-Gate }
$run = Invoke-Program -Path (Join-Path $folder 'WholeTest.exe') -Arguments @($folder) -TimeoutSeconds 300
Test-Check ($run.ExitCode -eq 0 -and -not $run.TimedOut) 'the Whole test program runs to its end' (Format-Run $run)
Write-Output "$($cases.Count) cases in $($run.Milliseconds) ms"
$resultsPath = Join-Path $folder 'results.txt'
$results = @()
if (Test-Path -LiteralPath $resultsPath) { $results = [IO.File]::ReadAllLines($resultsPath) }
Test-Check ($results.Count -eq $cases.Count) "one result per case ($($results.Count) of $($cases.Count))"

# Each operation is one check; its failures are listed (at most 20 each).
$byOperation = [ordered]@{}
for ($index = 0; $index -lt [Math]::Min($results.Count, $cases.Count); $index++) {
    $operation = $cases[$index].Split(' ')[0]
    if (-not $byOperation.Contains($operation)) { $byOperation[$operation] = New-Object 'System.Collections.Generic.List[string]'; $byOperation[$operation + '#'] = 0 }
    $byOperation[$operation + '#']++
    if ($results[$index] -ne $expected[$index]) {
        $byOperation[$operation].Add("$($cases[$index]): got '$($results[$index])', expected '$($expected[$index])'")
    }
}
foreach ($key in @($byOperation.Keys)) {
    if ($key.EndsWith('#')) { continue }
    $failures = $byOperation[$key]
    Test-Check ($failures.Count -eq 0) "$key agrees on all $($byOperation[$key + '#']) cases" (($failures | Select-Object -First 20) -join "`n")
}
Complete-Gate
