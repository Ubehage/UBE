# Gate "floating-point folding" (Target-Design 6.9, 9.3, 11.3), VB6 build: SoftFloat
# (std-lib\src\portable\SoftFloat.bas) gives the bits SSE2 gives for every operation and
# conversion, and the results exact arithmetic gives where SSE2 has no instruction.
#
# VB6 builds SoftFloatTest.vbp (SoftFloat.bas, the VB6 host's Whole.bas and the test module)
# into a temporary folder. The gate writes the cases, the program works each out with
# SoftFloat and writes one result per case, and SoftFloatOracle.cs (compiled here, in a
# 64-bit process, so .NET's double and float arithmetic is SSE2's) says what each must be:
# SSE2 for + - * / compare negate and the conversions between Single, Double and whole
# numbers; exact BigInteger arithmetic for decimal text, Currency, Decimal, whole numbers
# beyond 64 bits and VB6's \ and Mod beyond 128 bits; the 64-bit oleaut32 for CStr's text;
# for ^ its SSE2 twin bit for bit, and the exact power within one unit in the last place.
# The edge values are worked out by PowerShell's own [double] and [single] arithmetic,
# whose NaN results keep the first operand's NaN as SSE2 does (checked first). Negative
# controls show that one changed bit in any operation's results is caught.
#
# -Random sets the random pairs per arithmetic operation; the other counts scale with it.
# Gate sources: std-lib/src/portable/SoftFloat.bas bootstrap/host/Whole.bas
param([int]$Random = 1000000, [int]$Conversions = 0, [int]$Text = 0, [int]$Power = 0, [int]$Decimal = 0, [int]$WholeDivision = 0, [int]$Seed = 20261207)
. (Join-Path $PSScriptRoot '..\..\..\compiler\tests\support\gate-support.ps1')

if (-not [Environment]::Is64BitProcess) {
    Write-Output 'FAIL  the gate runs in a 64-bit PowerShell: a 32-bit .NET works out double and float on the x87, not with SSE2'
    exit 1
}
# The other counts, unless given: their sizes below (chosen from the measured cost, README),
# or smaller in proportion when -Random is smaller than its 1,000,000.
$share = [Math]::Min(1.0, $Random / 1000000.0)
if ($Conversions -le 0) { $Conversions = [Math]::Max(100, [int](200000 * $share)) }
if ($Text -le 0) { $Text = [Math]::Max(100, [int](10000 * $share)) }
if ($Power -le 0) { $Power = [Math]::Max(100, [int](100000 * $share)) }
if ($Decimal -le 0) { $Decimal = [Math]::Max(100, [int](20000 * $share)) }
if ($WholeDivision -le 0) { $WholeDivision = [Math]::Max(100, [int](20000 * $share)) }
$gateTimer = [Diagnostics.Stopwatch]::StartNew()
$folder = New-GateFolder 'soft-float'

if (-not ('SoftFloatOracle' -as [type])) {
    Add-Type -ReferencedAssemblies System.Numerics -TypeDefinition ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'SoftFloatOracle.cs')))
}
[SoftFloatOracle]::Reset($Seed, $folder)

function Get-DoubleBits([double]$Value) { return [SoftFloatOracle]::Hex16([SoftFloatOracle]::Bits($Value)) }
function Get-SingleBits([single]$Value) { return [SoftFloatOracle]::Hex8([SoftFloatOracle]::Bits($Value)) }
function ConvertTo-Double([string]$Hex) { return [SoftFloatOracle]::Double([Convert]::ToUInt64($Hex, 16)) }
function ConvertTo-Single([string]$Hex) { return [SoftFloatOracle]::Single([Convert]::ToUInt32($Hex, 16)) }

# The oracle's NaN rule: PowerShell's arithmetic keeps the first operand's NaN, made quiet,
# as SSE2 does; the edge cases below rely on it.
$signalling = ConvertTo-Double '7FF0000000000001'
$quiet = ConvertTo-Double 'FFF8000000000002'
$nanOrder = (Get-DoubleBits ($signalling + $quiet)) -eq '7FF8000000000001' -and (Get-DoubleBits ($quiet + $signalling)) -eq 'FFF8000000000002' -and
    (Get-DoubleBits ($quiet * $signalling)) -eq 'FFF8000000000002' -and (Get-DoubleBits ($signalling / $quiet)) -eq '7FF8000000000001'
Test-Check $nanOrder "PowerShell's [double] arithmetic keeps the first operand's NaN (SSE2's rule), so the edge cases can use it"

# ---- edge values -------------------------------------------------------------------
$doubleEdges = @('0000000000000000', '8000000000000000', '3FF0000000000000', 'BFF0000000000000', '3FE0000000000000',
    '3FF8000000000000', '4004000000000000', 'C004000000000000', '400C000000000000', '0000000000000001', '8000000000000001',
    '000FFFFFFFFFFFFF', '0010000000000000', '7FEFFFFFFFFFFFFF', 'FFEFFFFFFFFFFFFF', '7FF0000000000000', 'FFF0000000000000',
    'FFF8000000000000', '7FF8000000000001', '7FF0000000000001', '4340000000000000', '4340000000000001', '433FFFFFFFFFFFFF',
    '432FFFFFFFFFFFFF', '43E0000000000000', 'C3E0000000000000', '43DFFFFFFFFFFFFF', '43F0000000000000', '47E0000000000000',
    '47DFFFFFFFFFFFFF', '47F0000000000000', 'C7E0000000000000', '3FB999999999999A', '3FD5555555555555', '7FE0000000000000',
    '47EFFFFFE0000000', '47EFFFFFF0000000', '47EFFFFFEFFFFFFF', '36A0000000000000', '3690000000000000', '4024000000000000')
$singleEdges = @('00000000', '80000000', '3F800000', 'BF800000', '3F000000', '3FC00000', '40200000', 'C0200000', '00000001',
    '007FFFFF', '00800000', '7F7FFFFF', 'FF7FFFFF', '7F800000', 'FF800000', 'FFC00000', '7FC00001', '7F800001', '4B800000',
    '4B7FFFFF', '5F000000', 'DF000000', '5F800000', '7F000000', '3EAAAAAB', '41200000', 'FF000000', 'FF000001', '7EFFFFFF')

# VB6's status of a Double result, and the Single result or its widening to Double.
foreach ($a in $doubleEdges) {
    foreach ($b in $doubleEdges) {
        $x = ConvertTo-Double $a; $y = ConvertTo-Double $b
        $sum = $x + $y; $difference = $x - $y; $product = $x * $y; $quotient = $x / $y
        # Two NaN operands: SSE2 gives the first, made quiet (Intel SDM table 4-7); compiled .NET code may
        # swap the operands of + and *, so the rule is applied here as written.
        if ([double]::IsNaN($x) -and [double]::IsNaN($y)) { $sum = $difference = $product = $quotient = [SoftFloatOracle]::QuietDouble([Convert]::ToUInt64($a, 16)) }
        [SoftFloatOracle]::Add("dadd $a $b", [SoftFloatOracle]::DoubleStatus('dadd', $x, $y, $sum) + ' ' + (Get-DoubleBits $sum))
        [SoftFloatOracle]::Add("dsub $a $b", [SoftFloatOracle]::DoubleStatus('dsub', $x, $y, $difference) + ' ' + (Get-DoubleBits $difference))
        [SoftFloatOracle]::Add("dmul $a $b", [SoftFloatOracle]::DoubleStatus('dmul', $x, $y, $product) + ' ' + (Get-DoubleBits $product))
        [SoftFloatOracle]::Add("ddiv $a $b", [SoftFloatOracle]::DoubleStatus('ddiv', $x, $y, $quotient) + ' ' + (Get-DoubleBits $quotient))
        if ([double]::IsNaN($x) -or [double]::IsNaN($y)) { $order = '2' } elseif ($x -lt $y) { $order = '-1' } elseif ($x -gt $y) { $order = '1' } else { $order = '0' }
        [SoftFloatOracle]::Add("dcmp $a $b", $order)
        [SoftFloatOracle]::Add("dwdiv $a $b", [SoftFloatOracle]::WholeDivisionExpected([Convert]::ToUInt64($a, 16), [Convert]::ToUInt64($b, 16), $false))
        [SoftFloatOracle]::Add("dwmod $a $b", [SoftFloatOracle]::WholeDivisionExpected([Convert]::ToUInt64($a, 16), [Convert]::ToUInt64($b, 16), $true))
        [SoftFloatOracle]::Add("dpow $a $b", [SoftFloatOracle]::PowerTwin([Convert]::ToUInt64($a, 16), [Convert]::ToUInt64($b, 16)))
    }
    $x = ConvertTo-Double $a
    $bits = [Convert]::ToUInt64($a, 16)
    [SoftFloatOracle]::Add("dneg $a", [SoftFloatOracle]::Negate($bits))
    $narrow = [single]$x
    if ([single]::IsInfinity($narrow) -or [single]::IsNaN($narrow)) { $status = '6' } else { $status = '0' }
    [SoftFloatOracle]::Add("d2s $a", $status + ' ' + (Get-SingleBits $narrow))
    [SoftFloatOracle]::Add("d2w $a", [SoftFloatOracle]::ToWholeExpected($bits, $false, $false))
    [SoftFloatOracle]::Add("d2p $a", [SoftFloatOracle]::ToWholeExpected($bits, $false, $true))
    [SoftFloatOracle]::Add("d2c $a", [SoftFloatOracle]::OleCurrency($bits))
    [SoftFloatOracle]::Add("d2date $a", [SoftFloatOracle]::OleDate($bits))
    [SoftFloatOracle]::Add("d2t $a 15 .", [SoftFloatOracle]::OleText($bits, $false))
    [SoftFloatOracle]::Add("d2t $a 15 ,", ([SoftFloatOracle]::OleText($bits, $false)).Replace('.', ','))
    [SoftFloatOracle]::Add("d2dec $a", [SoftFloatOracle]::FloatToDecimalExpected($bits, $false))
}
foreach ($a in $singleEdges) {
    foreach ($b in $singleEdges) {
        $x = ConvertTo-Single $a; $y = ConvertTo-Single $b
        foreach ($operation in 'sadd', 'ssub', 'smul', 'sdiv') {
            # PowerShell works [single] operands out as [double]; rounding that to [single] gives the
            # same bits for these four operations (a double holds more than twice a single's bits).
            switch ($operation) { 'sadd' { $wide = [double]$x + [double]$y } 'ssub' { $wide = [double]$x - [double]$y } 'smul' { $wide = [double]$x * [double]$y } 'sdiv' { $wide = [double]$x / [double]$y } }
            $narrow = [single]$wide
            if ([single]::IsNaN($x) -and [single]::IsNaN($y)) { $narrow = [SoftFloatOracle]::QuietSingle([Convert]::ToUInt32($a, 16)) }
            if ($operation -eq 'sdiv' -and $y -eq 0 -and $x -ne 0 -and -not [single]::IsNaN($x)) { $line = '11 ' + (Get-SingleBits $narrow) }
            elseif ([single]::IsInfinity($narrow) -and -not [single]::IsInfinity($x) -and -not [single]::IsInfinity($y) -and -not [single]::IsNaN($x) -and -not [single]::IsNaN($y)) { $line = '1 ' + (Get-DoubleBits $wide) }
            elseif ([single]::IsInfinity($narrow) -or [single]::IsNaN($narrow)) { $line = '6 ' + (Get-SingleBits $narrow) }
            else { $line = '0 ' + (Get-SingleBits $narrow) }
            [SoftFloatOracle]::Add("$operation $a $b", $line)
        }
        if ([single]::IsNaN($x) -or [single]::IsNaN($y)) { $order = '2' } elseif ($x -lt $y) { $order = '-1' } elseif ($x -gt $y) { $order = '1' } else { $order = '0' }
        [SoftFloatOracle]::Add("scmp $a $b", $order)
    }
    $x = ConvertTo-Single $a
    $bits = [Convert]::ToUInt32($a, 16)
    [SoftFloatOracle]::Add("sneg $a", [SoftFloatOracle]::NegateSingle($bits))
    [SoftFloatOracle]::Add("s2d $a", (Get-DoubleBits ([double]$x)))
    [SoftFloatOracle]::Add("s2w $a", [SoftFloatOracle]::ToWholeExpected($bits, $true, $false))
    [SoftFloatOracle]::Add("s2p $a", [SoftFloatOracle]::ToWholeExpected($bits, $true, $true))
    [SoftFloatOracle]::Add("s2t $a 7 .", [SoftFloatOracle]::OleText($bits, $true))
    [SoftFloatOracle]::Add("s2dec $a", [SoftFloatOracle]::FloatToDecimalExpected($bits, $true))
}
# Whole numbers near 2^24, 2^53, 2^63 and 2^127, with ties.
$wholeEdges = @(0, 1, -1, 16777217, -16777217, 16777219, 9007199254740993, 9007199254740995, -9007199254740993, 18014398509481989,
    9223372036854775807, -9223372036854775808, -9223372036854775807, 4611686018427387905, 1152921504606846977)
foreach ($value in $wholeEdges) {
    $big = [bigint]$value
    $hex = ([uint64]([bigint]::Remainder($big + [bigint]::Pow(2, 64), [bigint]::Pow(2, 64)))).ToString('X16')
    [SoftFloatOracle]::Add("w2d $hex", (Get-DoubleBits ([double][long]$value)))
    [SoftFloatOracle]::Add("w2s $hex", [SoftFloatOracle]::WholeToFloatExpected($big, $true))
    [SoftFloatOracle]::Add("c2d $hex", [SoftFloatOracle]::OleCurrencyToDouble([long]$value))
}
$pairEdges = @(('7FFFFFFFFFFFFFFF', 'FFFFFFFFFFFFFFFF'), ('8000000000000000', '0000000000000000'), ('0000000000000001', '0000000000000000'),
    ('0000000000000000', '8000000000000000'), ('FFFFFFFFFFFFFFFF', 'FFFFFFFFFFFFFFFF'), ('0000000000000000', '0000000000000000'),
    ('0000000000000001', '0000000000000401'), ('0000000000000001', '0000000000000C00'), ('FFFFFFFFFFFFFFFF', '0000000000000000'))
foreach ($pair in $pairEdges) {
    $value = [bigint]::Parse('0' + $pair[0] + $pair[1], [Globalization.NumberStyles]::AllowHexSpecifier)
    if ($value -ge [bigint]::Pow(2, 127)) { $value -= [bigint]::Pow(2, 128) }
    [SoftFloatOracle]::Add("p2d $($pair[0]) $($pair[1])", [SoftFloatOracle]::WholeToFloatExpected($value, $false))
    [SoftFloatOracle]::Add("p2s $($pair[0]) $($pair[1])", [SoftFloatOracle]::WholeToFloatExpected($value, $true))
}
# Decimal edges: zero, the largest, the smallest step, halfway cases.
$decimalEdges = @(('0000000000000000', '0000000000000000', 0), ('00000000FFFFFFFF', 'FFFFFFFFFFFFFFFF', 0), ('00000000FFFFFFFF', 'FFFFFFFFFFFFFFFF', 28),
    ('0000000000000000', '0000000000000001', 28), ('0000000000000000', '0020000000000001', 0), ('0000000000000000', '0000000000000005', 1),
    # Records that are no Decimal: error 5.
    ('0000000000000000', '0000000000000001', 29), ('0000000000000000', '0000000000000001', -1), ('0000000000000000', '0000000000000001', 1000000000),
    ('0000000000000000', '0000000000000001', -2147483648), ('0000000100000000', '0000000000000000', 0), ('8000000000000000', '0000000000000001', 5))
foreach ($edge in $decimalEdges) {
    $n = [bigint]::Parse('0' + $edge[0] + $edge[1], [Globalization.NumberStyles]::AllowHexSpecifier)
    foreach ($negative in $false, $true) {
        $sign = if ($negative) { '1' } else { '0' }
        [SoftFloatOracle]::Add("dec2d $($edge[0]) $($edge[1]) $($edge[2]) $sign", [SoftFloatOracle]::DecimalToFloatExpected($n, $edge[2], $negative, $false))
        [SoftFloatOracle]::Add("dec2s $($edge[0]) $($edge[1]) $($edge[2]) $sign", [SoftFloatOracle]::DecimalToFloatExpected($n, $edge[2], $negative, $true))
    }
}
foreach ($value in 1.5E-28, 2.5E-28, 3.5E-28, 5E-29, 4.9E-29, 1.25E-27, 7.92281625142643E+28, 7.922816251426434E+28, 79228162514264.337593543950335, 0.1, 100) {
    [SoftFloatOracle]::Add("d2dec $(Get-DoubleBits $value)", [SoftFloatOracle]::FloatToDecimalExpected([SoftFloatOracle]::Bits([double]$value), $false))
}
# Currency edges: ties at the fourth decimal and the ends of the range.
foreach ($value in 0.03125, 0.09375, -0.03125, 922337203685477.5, -922337203685477.5, 922337203685477.625, -922337203685477.625, 0.00005, -0.00005, 1E-300) {
    [SoftFloatOracle]::Add("d2c $(Get-DoubleBits $value)", [SoftFloatOracle]::CurrencyExpected([SoftFloatOracle]::Bits([double]$value)))
}
# Date edges: VB6's range is from more than -657435 to less than 2958466 days.
foreach ($value in -657435.0, -657434.99999, -657434.0, 2958465.99999, 2958466.0, 2958465.9999999991) {
    [SoftFloatOracle]::Add("d2date $(Get-DoubleBits $value)", [SoftFloatOracle]::OleDate([SoftFloatOracle]::Bits([double]$value)))
}
# \ and Mod of the language-spec's examples: 1E+19 Mod 7, 1E+300 \ 7, -2^63 \ -1, a divisor that rounds to 0.
foreach ($pair in @(('1E+19', '7'), ('1E+300', '7'), ('-9223372036854775808', '-1'), ('5.5', '2'), ('7', '0.4'), ('-7.5', '2'), ('1E+308', '3E+307'))) {
    $a = [SoftFloatOracle]::Bits([double]::Parse($pair[0], [Globalization.CultureInfo]::InvariantCulture))
    $b = [SoftFloatOracle]::Bits([double]::Parse($pair[1], [Globalization.CultureInfo]::InvariantCulture))
    [SoftFloatOracle]::Add("dwdiv $([SoftFloatOracle]::Hex16($a)) $([SoftFloatOracle]::Hex16($b))", [SoftFloatOracle]::WholeDivisionExpected($a, $b, $false))
    [SoftFloatOracle]::Add("dwmod $([SoftFloatOracle]::Hex16($a)) $([SoftFloatOracle]::Hex16($b))", [SoftFloatOracle]::WholeDivisionExpected($a, $b, $true))
}
# ^ edges: 0 ^ 0, 0 to a negative power, a negative base with a fraction, overflow and
# subnormal results, a whole exponent beyond 2^31, odd and even powers of negative bases.
foreach ($pair in @((0, 0), (0, -1), (0, 3), (-8, (1 / 3)), (2, 1024), (2, -1074), (2, -1075), (10, -310), (10, -323), (-2, 3), (-2, 1E+16), (-1, 9007199254740993),
        (1, 1E+308), (10, 308), (10, 309), (1.0000001, 7.1e9), (0.5, 1074), (0.5, 1075), (2, 0.5), (1E+300, 1.1), (1E-300, -1.1), (1.5, 1100), (1.5, -1100), (-1.5, 1101))) {
    $a = [SoftFloatOracle]::Bits([double]$pair[0]); $b = [SoftFloatOracle]::Bits([double]$pair[1])
    [SoftFloatOracle]::Add("dpow $([SoftFloatOracle]::Hex16($a)) $([SoftFloatOracle]::Hex16($b))", [SoftFloatOracle]::PowerTwin($a, $b))
}
# ^ at the edges of its three range rules (Target-Design 6.9), both signs of y: |y| at 2^31 - 1,
# 2^31 and 2^31 + 1; just below and at 2^64; just above, at and just below 2^-500.
# Bases: 1 and its neighbours, about 1 + 1E-6 and 1 - 2E-6, 2, 0.5, -1 and its neighbour, the
# smallest and the largest Double.
$powerBases = @('3FF0000000000000', '3FF0000000000001', '3FEFFFFFFFFFFFFF', '3FF000010C6F7A0B', '3FEFFFFDE7210BE9', '4000000000000000', '3FE0000000000000',
    'BFF0000000000000', 'BFF0000000000001', '0000000000000001', '7FEFFFFFFFFFFFFF')
$powerExponents = @('41DFFFFFFFC00000', '41E0000000000000', '41E0000000100000', '43EFFFFFFFFFFFFF', '43F0000000000000', '20B0000000000001', '20B0000000000000', '20AFFFFFFFFFFFFF')
foreach ($a in $powerBases) {
    foreach ($e in $powerExponents) {
        # y and -y: the sign bit set in the first hex digit.
        $minus = '{0:X}' -f ([Convert]::ToInt32($e.Substring(0, 1), 16) -bor 8)
        foreach ($b in $e, ($minus + $e.Substring(1))) {
            [SoftFloatOracle]::Add("dpow $a $b", [SoftFloatOracle]::PowerTwin([Convert]::ToUInt64($a, 16), [Convert]::ToUInt64($b, 16)))
        }
    }
}
# CStr's layout at its switches: 15 (7) whole digits and decimal places, powers of ten and
# their neighbours.
$layoutValues = @(999999999999999.5, 999999999999999.0, 1E15, 1E15 + 2, 1E14, 99999999999999.95, 1E-15, 0.000000000000001, 1.5E-15, 1E-14, 1.23456789012345E-5, 1E-5, 0.1, 1, 10, 1E16, 1E21, 1E22, 1E-16)
foreach ($value in $layoutValues) {
    $bits = [SoftFloatOracle]::Bits([double]$value)
    foreach ($b in $bits, ($bits + [uint64]1), ($bits - [uint64]1)) {
        [SoftFloatOracle]::Add("d2t $([SoftFloatOracle]::Hex16($b)) 15 .", [SoftFloatOracle]::OleText($b, $false))
    }
}
foreach ($value in 9999999.5, 9999999.0, 1E7, 1E6, 1E-7, 0.0000001, 1E-6, 1E8, 0.1) {
    $bits = [SoftFloatOracle]::Bits([single]$value)
    foreach ($b in $bits, ($bits + [uint32]1), ($bits - [uint32]1)) {
        [SoftFloatOracle]::Add("s2t $([SoftFloatOracle]::Hex8($b)) 7 .", [SoftFloatOracle]::OleText($b, $true))
    }
}
# Text edges: forms, limits, the halfway point below the smallest subnormal, malformed text.
foreach ($t in '0', '-0', '.5', '5.', '1D3', '1d-3', '+2', '1E309', '1E-400', '1.7976931348623157E308', '1.7976931348623158E308', '1.797693134862315807E308',
    '2.4703282292062327E-324', '2.4703282292062328E-324', '4.9406564584124654E-324', '123456789012345678901234567890', '0.000000000000000000000000000001',
    '9007199254740993', '9007199254740993.0000000000000000001', '3.4028235E38', '3.40282356779733E38', '3.4028236E38', '1E-46', '7E-46', '<empty>', 'abc', '1E', '1.2.3', '--1', '<space>1', '1<space>', '1E+', '.', 'E5',
    # Exponents whose size passes a Long's third, a Long, and 13 digits; leading zeros.
    '1E715827883', '1E-715827883', '1E999999999', '-1E999999999', '1E-999999999', '1E-2147483648', '1E2147483648', '1E1000000000', '1E-1000000000',
    '1E99999999999999999999', '0.5E-99999999999999999999', '1E0000000000000000300', '1E-0000000000000000300', ('9' * 900) + 'E-1199', '0.' + ('0' * 900) + '1E1200') {
    $plain = if ($t -eq '<empty>') { '' } else { $t.Replace('<space>', ' ') }
    [SoftFloatOracle]::Add("t2d $t", [SoftFloatOracle]::TextExpected($plain, $false))
    [SoftFloatOracle]::Add("t2s $t", [SoftFloatOracle]::TextExpected($plain, $true))
}
$edgeCount = [SoftFloatOracle]::Count

# ---- random cases ------------------------------------------------------------------
[SoftFloatOracle]::AddArithmetic($Random)
[SoftFloatOracle]::AddConversions($Conversions)
[SoftFloatOracle]::AddWholeDivision($WholeDivision)
[SoftFloatOracle]::AddDecimal($Decimal)
[SoftFloatOracle]::AddText($Text)
[SoftFloatOracle]::AddPower($Power)
[SoftFloatOracle]::AddMeasure(100000)
Write-Output "$([SoftFloatOracle]::Count) cases: $edgeCount from edge values, the rest random (seed $Seed; $Random pairs per arithmetic operation, $Conversions per conversion, $WholeDivision for \ and Mod, $Decimal for Decimal, $Text for text, $Power for ^)"
[SoftFloatOracle]::Close()
Write-Output "Cases written in $([int]$gateTimer.Elapsed.TotalSeconds) s."

# ---- build and run -------------------------------------------------------------------
$build = Invoke-Vb6Make -Project (Join-Path $PSScriptRoot 'SoftFloatTest.vbp') -OutDir $folder
Test-Check ($build.ExitCode -eq 0) 'VB6 builds the SoftFloat test program' $build.Log
if ($build.ExitCode -ne 0) { Complete-Gate }
$run = Invoke-Program -Path (Join-Path $folder 'SoftFloatTest.exe') -Arguments @($folder) -TimeoutSeconds 1200
Test-Check ($run.ExitCode -eq 0 -and -not $run.TimedOut) 'the SoftFloat test program runs to its end' (Format-Run $run)
Write-Output "The test program took $($run.Milliseconds) ms. Time per operation (all its cases, reading and writing included):"
$timing = Join-Path $folder 'timing.txt'
if (Test-Path -LiteralPath $timing) {
    $byOperation = [ordered]@{}
    foreach ($line in [IO.File]::ReadAllLines($timing)) {
        $parts = $line.Split(' ')
        if (-not $byOperation.Contains($parts[0])) { $byOperation[$parts[0]] = @(0, 0.0) }
        $byOperation[$parts[0]] = @(($byOperation[$parts[0]][0] + [int]$parts[1]), ($byOperation[$parts[0]][1] + [double]$parts[2]))
    }
    foreach ($operation in $byOperation.Keys) {
        $count = $byOperation[$operation][0]; $microseconds = $byOperation[$operation][1]
        Write-Output ("  {0,-7} {1,9} cases {2,10:0} ms {3,10:0.0} us per case" -f $operation, $count, ($microseconds / 1000), ($microseconds / $count))
    }
}

# ---- compare -------------------------------------------------------------------------
$notes = ''
$resultCount = 0
$groups = [SoftFloatOracle]::Compare($folder, $false, [ref]$notes, [ref]$resultCount)
Test-Check ($resultCount -eq [SoftFloatOracle]::Count -and [SoftFloatOracle]::ExtraResults -eq 0) "one result per case ($resultCount of $([SoftFloatOracle]::Count), $([SoftFloatOracle]::ExtraResults) lines beyond the last case)"
foreach ($line in ($notes -split "`r?`n")) { if ($line) { Write-Output $line } }
# Every operation is present with at least its random count (the edge-only negations with 20).
$minimum = [ordered]@{}
foreach ($operation in 'dadd', 'dsub', 'dmul', 'ddiv', 'dcmp', 'sadd', 'ssub', 'smul', 'sdiv', 'scmp') { $minimum[$operation] = $Random }
foreach ($operation in 'd2s', 'd2w', 'd2p', 's2d', 's2w', 's2p', 'w2d', 'w2s', 'c2d', 'p2d', 'p2s', 'd2c', 'd2date') { $minimum[$operation] = $Conversions }
foreach ($operation in 'd2dec', 's2dec', 'dec2d', 'dec2s') { $minimum[$operation] = $Decimal }
foreach ($operation in 'd2t', 's2t', 't2d', 't2s') { $minimum[$operation] = $Text }
foreach ($operation in 'dwdiv', 'dwmod') { $minimum[$operation] = $WholeDivision }
$minimum['dpow'] = $Power
$minimum['dneg'] = 20
$minimum['sneg'] = 20
$present = @{}
foreach ($group in $groups) { $present[$group.Operation] = $group.Cases }
$short = @(foreach ($operation in $minimum.Keys) { if (-not $present.ContainsKey($operation) -or $present[$operation] -lt $minimum[$operation]) { "$operation`: $([int]$present[$operation]) cases, at least $($minimum[$operation]) expected" } })
Test-Check ($short.Count -eq 0) "all $($minimum.Count) operations are present, each with at least its count of cases" ($short -join "`n")
foreach ($group in $groups) {
    if ($group.Operation -eq 'measure') { continue }
    Test-Check ($group.FailureCount -eq 0) "$($group.Operation) agrees on all $($group.Cases) cases" ((@("$($group.FailureCount) disagree") + $group.Failures) -join "`n")
}
$missed = [SoftFloatOracle]::NegativeControl($folder)
Test-Check ($missed.Count -eq 0) 'negative control: one changed bit in the first result of each operation is caught' ("not caught: " + ($missed -join ', '))
Write-Output "The gate took $([int]$gateTimer.Elapsed.TotalSeconds) s."
Complete-Gate
