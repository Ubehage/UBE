# Gate: floating-point folding (VB6 build)

Target-Design 6.9, 9.3 and 11.3 (S2 work item 2). `std-lib\src\portable\SoftFloat.bas`
must give the bits SSE2 gives for every operation and conversion on `Single` and
`Double`, and the results exact arithmetic gives where SSE2 has no instruction.
It is the record of the work item: what was built, how it is checked, and the
results.

- The gate writes the cases (`cases.txt`) and what each must give
  (`expected.txt`) into a temporary folder.
- VB6 builds `SoftFloatTest.vbp` (`SoftFloat.bas`, the VB6 host's `Whole.bas`
  and the test module `SoftFloatTest.bas`) into that folder; the program
  works each case out with `SoftFloat` and writes one result per line
  (`results.txt`) and its time per operation (`timing.txt`).
- `SoftFloatOracle.cs`, compiled by the gate's PowerShell, compares the
  results line by line.

Run: `powershell -File std-lib\tests\soft-float\check.ps1` (64-bit PowerShell,
on the VB6 machine). `-Random <n>` sets the random pairs per arithmetic
operation (default 1,000,000); the other counts follow in proportion.

## The oracle: SSE2 and exact arithmetic, never SoftFloat

The gate refuses to run in a 32-bit PowerShell (`[Environment]::Is64BitProcess`):
a 32-bit .NET works `double` and `float` out on the x87.

| Operation | Expected value from |
|---|---|
| `+ - * /`, compare, Double and Single, random pairs | the oracle's C# `double` and `float` arithmetic in the 64-bit process (SSE2); a `float` result is rounded by an explicit cast |
| the same, edge values | PowerShell's own `[double]` arithmetic; `[single]` operands are worked out as `[double]` and rounded to `[single]`, which gives the same bits for these four operations |
| two NaN operands | Intel's rule for SSE2 (the first operand's NaN, made quiet), applied as written: compiled .NET code may swap the operands of `+` and `*`. The gate first checks that PowerShell keeps the first operand's NaN where only one rule can apply |
| negation | C#'s minus sign (`xorps`); PowerShell's works out `0 - x` |
| Single to Double and back, whole numbers to Double | C# casts (`cvtss2sd`, `cvtsd2ss`, `cvtsi2sd`), and for whole numbers also the exact `BigInteger` rounding: both must agree |
| whole numbers to Single, 128-bit whole numbers, Double to whole numbers (64 and 128 bits), `\` and `Mod` of any size | exact `BigInteger` arithmetic |
| Currency | exact: the value times 10,000, ties to even; it must also equal the 64-bit `oleaut32`'s `VarCyFromR8` (and `VarR8FromCy` the other way) |
| Date | the 64-bit `oleaut32`'s `VarDateFromR8` range |
| Decimal | exact (below) |
| decimal text to binary | exact `BigInteger` rounding of the decimal value |
| CStr's text | the 64-bit `oleaut32`'s `VarBstrFromR8` and `VarBstrFromR4` (invariant locale, then the decimal sign changed); 17 digits by exact rounding with the same layout |
| `^` | its SSE2 twin (the same fixed sequence of IEEE operations in C# `double`) bit for bit, and within one unit in the last place of the exact power (`BigInteger`; fixed point with 320 bits for fractional exponents) |

## What is checked

Edge values, all pairs for the binary operations: 0, -0, 1, -1, 0.5, 1.5,
2.5, -2.5, 3.5, the smallest and largest subnormal, the smallest normal, the
largest finite value, infinities, the default NaN, a quiet and a signalling NaN,
2^53 - 1, 2^53, 2^53 + 2, 2^52 - 0.5, 2^63 and its neighbour, -2^63, 2^64,
2^127, 2^127 - ulp, -2^127, 2^128, 0.1, 1/3, 2^1023, the largest Single, the
halfway point above it and just below, the smallest subnormal Single as a
Double and half of it, 10 (41 Doubles; 29 Singles, with -2^127, its
neighbour beyond and the largest Single below 2^127). Whole numbers near 2^24,
2^53, 2^63 with ties, 128-bit numbers near 2^127 and 2^64 with ties, Decimal
edges and records that are no Decimal (`Places` -1, 29, 1,000,000,000 and
-2^31; `High` beyond 32 bits), Currency ties at the fourth decimal and the
ends of its range, the Date range, the spec's `1E+19 Mod 7` and
`1E+300 \ 7`, `-2^63 \ -1`, a divisor that rounds to 0, and text edges
(forms, the limits, the halfway point below the smallest subnormal,
malformed text, exponents such as `1E715827883`, `1E-2147483648`, 20-digit
and zero-padded exponents, 900-digit mantissas with large exponents). `^` at
the edges of its three range rules for eleven bases: |y| at 2^31 - 1, 2^31
and 2^31 + 1, just below and at 2^64, just above, at and below 2^-500, both
signs. `CStr`'s layout at its switches: 15 (7) whole digits and decimal
places, powers of ten and their neighbours.

Random cases (seed 20261207): for each arithmetic operation pairs of random
bits over every exponent, pairs near 1, pairs of nearby size and pairs that
nearly cancel; random conversions in every direction; random decimal text,
17-digit round trips, the exact text of the halfway point between two
neighbours and the texts just above and below it; `^` with whole exponents
up to +-1,100, whole exponents up to 2^31 with bases near 1, bases near 2^996
and above, subnormal results, fractional exponents, negative bases with
whole exponents up to 1.5E+9, and bases within about 2^-40 of 1 with |y|
from 2^31 to 2^63, whole or not.

The gate also checks that the program wrote exactly one result per case and
that each of the 36 operations is present with at least its random count.
Negative control: one bit of the first result of every operation is changed,
and the gate must catch each.

## The interface

Doubles travel as their 64 bits in a `Whole`, Singles as their 32 bits in the
low half (0 to 2^32 - 1). Each operation returns a `FloatStatus`: `FloatOk`,
`FloatWidened` (a `Single` result beyond the largest `Single`, worked out
again as a `Double`, spec 3.11), `FloatInvalidCall` (5), `FloatOverflow` (6),
`FloatDivisionByZero` (11), `FloatTypeMismatch` (13). Errors are results,
never raised; the result bits are always set as SSE2 sets them.

- `DoubleAdd`, `DoubleSubtract`, `DoubleMultiply`, `DoubleDivide`,
  `DoubleNegate`, `DoubleCompare` (`FloatOrder`: less, equal, greater,
  unordered), `DoublePower`; the same for `Single` except `^` (VB6's `^` is a
  `Double`).
- `DoubleToWhole`, `SingleToWhole` (64 bits), `DoubleToWholePair`,
  `SingleToWholePair` (128 bits, Target-Design 6.10): rounded to even, error
  6 beyond the range.
- `DoubleWholeDivide`, `DoubleWholeModulo`: VB6's `\` and `Mod` on values of
  any size (spec 3.11).
- `WholeToDouble`, `WholeToSingle`, `WholePairToDouble`, `WholePairToSingle`:
  rounded once.
- `SingleToDouble`, `DoubleToSingle` (error 6 from 2^128 - 2^103 up, N4).
- `DoubleToCurrency`, `CurrencyToDouble`, `DoubleToDate`, `DecimalToDouble`,
  `DecimalToSingle`, `DoubleToDecimal`, `SingleToDecimal` (`DecimalValue`:
  `High`, `Low`, `Places`, `Negative`).
- `TextToDouble`, `TextToSingle` (a literal's text, nearest value),
  `DoubleToText`, `SingleToText` (CStr's form with a given count of digits
  and decimal sign).

## Decisions where the design is silent

- **CStr's text** is the 64-bit `oleaut32`'s, which the run-time `CStr` uses
  (8.4): the exact value rounded half up, with its layout rule. VB6's 32-bit
  `CStr` differs in the last digit for some Doubles (162 of 44,385 finite
  Doubles in a sample that mixes values chosen near powers of ten with
  random bits, so not a general rate;
  `compiler\vb6-measurements\NUMBERS.md`, "CStr of a Double"). A negative zero
  is written `0`, as VB6 writes it (the 64-bit `oleaut32` writes `-0`); the
  oracle applies the same rule (spec 4, Target-Design 8.4).
- **A Decimal record that is no Decimal** (`Places` outside 0 to 28, `High`
  beyond 32 bits) gives error 5 from `DecimalToDouble` and `DecimalToSingle`,
  as `oleaut32` refuses it with `E_INVALIDARG`.
- **Decimal text with a huge exponent**: the exponent is read exactly up to 13
  digits (a `Whole` from the tenth on); its sum with the mantissa's power of
  ten is held within 2^30 in size, beyond which the value certainly overflows
  or rounds to 0. No `Long` overflows for any text.
- **Decimal**: Decimal to `Double` or `Single` is the exact value rounded once;
  `Double` (`Single`) to Decimal rounds the exact value to 15 (7) significant
  digits, then to at most 28 decimal places, ties to even each time, with the
  smallest scale; error 6 beyond 96 bits. The 64-bit `oleaut32` is not exact
  here (NUMBERS.md), so it is not the reference.
- **A NaN** gives error 6 for `Currency` and `Date` (`oleaut32` accepts it).
- **Currency to Double** is the whole number rounded to a `Double`, divided by
  10,000: two roundings, as `cvtsi2sd` and `divsd` and `VarR8FromCy` give.
- **`^`**: three ranges are decided before the double-double steps, added to
  Target-Design 6.9: a whole exponent of 2^31 or more in size is worked out
  like a fractional one (repeated squaring doubles the relative error with
  each squaring); an exponent below 2^-500 in size gives 1; an exponent of
  2^64 or more gives 1 for x = 1 and otherwise overflow or 0. The second and
  third were found by this gate: the twin's Veltkamp split of y overflowed,
  and subnormal intermediates made TwoProduct inexact. The first came from a
  prototype before the gate.
- **A Single beyond 128 bits** (from 2^127 in size) gives error 6 from
  `SingleToWholePair`; VB6's `\` and `Mod` on it go through `SingleToDouble`
  and the `Double` path (Target-Design 6.10).

## Measured cost and the chosen sizes (Target-Design section 12)

Measured on the VB6 machine (`UBE Build W11`) in the VB6 build, 2026-12-07.
One `Whole` operation, as `SoftFloat` uses them (the test program's `measure`
case, 100,000 runs each): `WholeToHex` 630 ns, `WholeFromLong` 150 ns,
`WholeShiftLeft` 630 ns, `WholeAdd` 150 ns (and, not used by `SoftFloat`,
`WholeAnd` 790 ns, `WholeMultiply` 620 ns, `WholeDivide` 470 ns). `SoftFloat`
unpacks an operand with one `WholeToHex` and packs a result with one
`WholeShiftLeft` and one to three `WholeFromLong` and `WholeAdd`; everything
else is `Long` arithmetic. A whole case of `+ - * /` (reading the line, two
operands made from hex, the operation, the result written) takes 14 to 19
microseconds; `^` 350; text to binary 22 to 64.

So the design's budget holds for the arithmetic: 1,000,000 random pairs for
each of `+ - * /` and compare, `Double` and `Single`. The other counts were
chosen to keep the whole gate within 10 minutes: 200,000 per conversion,
100,000 for `^` (the design's count for the accuracy check), 20,000 for `\`
and `Mod`, 20,000 for Decimal, 10,000 iterations of the text cases (90,000
text cases). The gate took 325 s.

## Verification

On the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6),
2026-12-07, after the review's fixes (below): the working tree on `a5b848c`
written to a tree object through a temporary index, `git archive` of it
unpacked on the clean snapshot "Prepared for builds", then
`powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates1
-Filter "(chain|command-line|internal-errors|seed-builds|soft-float)$"` (the
gates `run-gates.ps1 -Since HEAD -List` selects for these changes): all five
PASS, exit 0, 416 s (chain 9 s, command-line 47 s, internal-errors 6 s,
seed-builds 5 s, soft-float 348 s). The seed builds with the changed
`SoftFloat.bas`.

This gate: 12,958,740 cases (18,739 from edge values, seed 20261207), one
result per case and no line beyond, all 36 operations present with their
counts, **42 of 42 checks passed**; the gate took 346 s:

| Operation | Cases | Operation | Cases |
|---|---|---|---|
| `dadd` `dsub` `dmul` `ddiv` `dcmp` | 1,001,681 each | `sadd` `ssub` `smul` `sdiv` `scmp` | 1,000,841 each |
| `dpow` | 101,881 | `dwdiv`, `dwmod` | 21,688 each |
| `d2s`, `d2w`, `d2p` | 200,041 each | `s2d`, `s2w`, `s2p` | 200,029 each |
| `w2d`, `w2s`, `c2d` | 200,015 each | `p2d`, `p2s` | 200,009 each |
| `d2c` | 200,051 | `d2date` | 200,047 |
| `d2t` | 20,142 | `s2t` | 10,056 |
| `d2dec` | 20,052 | `s2dec` | 20,029 |
| `dec2d`, `dec2s` | 20,024 each | `t2d` / `t2s` | 50,052 / 40,052 |
| `dneg` / `sneg` | 41 / 29 | | |

- Every result equals the oracle's, bit for bit (and status for status).
- `^`: every result equals its SSE2 twin, and all 101,382 results checked
  against the exact power are the nearest `Double` (largest error 0.5000
  units in the last place).
- Time per case in this run: `+ - * /` 14.5 to 18.2 microseconds, `^` 397,
  text to binary 23 to 65; `measure`: `WholeToHex` 630 ns, `WholeFromLong`
  150, `WholeShiftLeft` 470, `WholeAdd` 160.
- The oracle's own checks: PowerShell keeps the first operand's NaN; the
  exact conversions of whole numbers agree with SSE2's; the exact Currency
  rule agrees with `VarCyFromR8` and `VarR8FromCy` on every case.
- Negative control: one changed bit in the first result of each of the 36
  operations is caught.

Found by the gate and fixed before the first run: `^` with a whole exponent
from 2^30 to 2^31 lost the top bit of the count; the odd test missed a whole
exponent whose lowest bit is worth 1 (2^53 - 1); tiny and huge exponents (the
ranges above); VB6 refuses `Scale` as a name (a form statement). The first
run (`6f8278b` plus this work, all eight gates, 41 of 41 checks on
12,957,574 cases) passed before the review.

## The independent review (2026-12-07) and its fixes

- **A crash (VB6 error 6) on a large decimal exponent**: `3 * Power10`
  overflowed a `Long` for text such as `1E715827883` or `1E-800000000`, and
  for a Decimal `Places` outside 0 to 28. Shown before the fix with the
  committed `SoftFloat.bas` (`1E715827883`, `1E-715827883`, `1E999999999` as
  a Single and `1E-800000000` overflow); fixed by the rules under "Decisions"
  above; the regression cases are in the gate's edges.
- `RoundingRemainder` could index below 0 for a subnormal or infinite
  rounding (no path known): it now gives a zero remainder there.
- -0 is written `0` (the owner approved, spec 4).
- Comments and texts corrected: every finite Single does not fit 128 bits;
  `CStr` switches to the exponent form at 16 (8) whole digits; the counts in
  NUMBERS.md. The one-off `CStr` probe is now
  `compiler\vb6-measurements\probes\conversions\cstr-of-floats`, recorded
  native and P-code on the VB6 machine, with `compare.ps1` reproducing
  NUMBERS.md.
- The gate: the new edges and random class above, the operation and line
  count checks, the duplicate lines in `check.ps1` removed.
