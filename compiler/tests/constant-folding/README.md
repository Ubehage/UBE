# Gate: constant folding (VB6 build)

Target-Design 6.10 and 6.9. The constant folder, `compiler\src\ConstantFold.bas` and
`compiler\src\ConstantText.bas`, must give VB6's value, kind and error for every operator
and conversion on constant values, with the differences of language-spec 3.10 and 3.11.

Run: `powershell -File compiler\tests\constant-folding\check.ps1` on the VB6 machine, in
64-bit PowerShell (its `[double]` is SSE2).

## How it runs

`check.ps1` writes `FoldTest.vbp` from `bootstrap\UBE-Bootstrap.vbp`, with the test module
`FoldTest.bas` in place of `HostEntry`, so the test program has every module the folder
uses and no module list is kept twice. VB6 builds it; the program reads the cases and
writes one result per case; each group of cases is one check.

## What is checked

- **The recorded VB6 probe** `compiler\vb6-measurements\probes\operators\kinds`
  (`vb6-native.txt`): every typed (`TT`, `T`) and Variant (`VV`, `V`) line whose operands are
  the probe's `Boolean`, `Byte`, `Integer`, `Long`, `Single`, `Double`, `Currency`, `Date`,
  `String`, `Empty` and `Null` values (4,081 lines), and its constant lines (`CC`, 24),
  against VB6's recorded result, written as the probe writes it. The cases use the
  regional settings of the machine the probe was recorded on (Danish), so the gate does
  not depend on the machine it runs on.
- **Whole numbers** at the limits of `Byte`, `Integer`, `Long` and `LongLong`: `+ - * \
  Mod` and the minus sign, as constants and in Variants (1,880 cases), against `[bigint]`:
  the result takes VB6's kind when it fits, else the next wider kind (spec 3.10); beyond 64
  bits it is a 128-bit value between constants and the nearest `Double` in a Variant
  (spec 3.11). 128-bit operands, and results beyond 128 bits, which go on as a `Double` of
  the operands' `Double`s and fail when given to a whole-number kind.
- **Floating point**: `Single` results too large for a `Single` become `Double`s, `Double`
  overflow, `0 / 0`, divisors of 0 (error 11, or 6 in a Variant), `^` (errors 5), `\` and
  `Mod` rounding to even, beyond 64 and beyond 128 bits (`1E+300 \ 7`, `1E+19 Mod 7`), the
  logical operators beyond 128 bits (error 6), a `Date` result out of range staying a
  `Double`; against SSE2 and `[bigint]`.
- **Currency**: products rounded to ten-thousandths, ties to even; a result beyond
  `Currency` becomes a `Decimal` of 4 places (spec 3.11).
- **Conversions and text** (EXPRESSIONS.md E10 and its summary table): text in arithmetic
  read with the regional settings (`"1.5" + 1` is 16 on a Danish machine), declared kinds
  refusing what does not fit (error 6, 13), `True` as 255 in a `Byte`, rounding to even,
  dates written with the short date and time formats.
- **Literals**: VB6's kinds of number literals, hex and octal as two's complement, suffixes
  that do not fit (6, 13), exact `Currency` literals, string literals, date literals (month
  first, years 100 to 9999, a time alone, two-digit years).
- **Like** by character codes, and the cases that are not built yet (below).

## Decisions where the design is silent (2026-12-07)

- `ConstantValue` holds a kind and a `Whole` (a whole number, `Currency`'s ten-thousandths,
  or IEEE bits), a 128-bit `Wide` with `Beyond64`, a `DecimalValue`, or text; a `Double`
  that stands for a whole-number intermediate beyond 128 bits has `FromBeyond128`.
  Procedures return 0 or VB6's error number; `FoldNotBuilt` and `FoldNotConstant` say the
  folder cannot give the value.
- The 128-bit arithmetic, `WideArithmetic`, works on the 16 bytes of a value held in
  `Long`s, split and joined through the halves' hex text; its gate is "Whole agrees".
- An intermediate beyond 128 bits goes on as a `Double` worked out from the operands'
  `Double`s (spec 3.11 says "the nearest `Double`"; the exact value is not held).
- A `Currency` product beyond `Currency` becomes a `Decimal` rounded to 4 places, as the
  `Currency` it would have been.
- Text read as a number: spaces around it, a sign, digits with the group separator between
  them, the decimal separator, an exponent after `E` or `D`, or `&H` and `&O` (as a
  literal). A `Currency` from text goes through the `Double`.
- Text read as a date: a number is that date; otherwise numbers in the order of the
  regional short date format, English month names, a time with `AM` or `PM`. A date without
  a year is not folded (`FoldNotBuilt`), because its value would depend on the day of the
  build (Target-Design 6.17).
- A date written as text uses the short date and time formats of the regional settings;
  `AM` and `PM` are English, and day and month names are not built yet.
- Hex and octal numbers beyond 32 bits are `LongLong` (language-spec 3.3).
- **Not built yet** (`FoldNotBuilt`): `Decimal` arithmetic (it comes with `CDec` and the
  `Variant`; in a constant a `Decimal` appears only after a `Currency` overflow); text
  comparisons and `Like` under `Option Compare Text`, which need the locale's collation;
  the regional words for True and False beside text in a Variant (NUMBERS.md "A Boolean
  beside text").

Found by this gate: VB6 compares a `Boolean` beside a `Byte` as a `Byte`, `True` as 255
(`True > 7` is True, typed and in Variants). `OperatorRules` compared them in 64 bits; it
now answers `Byte`, with the measurement in `std-lib\tests\operator-rules`.

## Verification

On the VB6 machine `UBE Build W11`, 2026-12-07: the working tree on `5f31bdd` written to a
tree object through a temporary index, `git archive` of it unpacked on the clean snapshot,
then `powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\out-gall`: all
eleven gates PASS, exit 0, 463 s. This gate **17 of 17**, 6,151 cases in 751 ms (the first
run found the `Boolean` beside `Byte` comparison and one wrong expectation of a string
literal in this script). The others: chain 58 of 58, command-line 93 of 93, diagnostics 45
of 45, internal-errors 80 of 80, pass-dumps 8 of 8, project-lists-agree 48 of 48,
seed-builds 122 of 122, whole-agrees 36 of 36 (44,419 cases, the 128-bit part included),
operator-rules 128 of 128, soft-float 42 of 42.

The seed reads its own shared source (`compiler\Compiler.UBE`, now 20 files, and the
library's 2) with zero diagnostics: 237 to 261 ms for P0-P4 in four runs, against 195 to
198 ms for 17 files before; the three new modules add about 2,500 lines.
