# Gate: Whole agrees (VB6 build)

Target-Design 9.3 and 5.6. Every operation of `bootstrap\host\Whole.bas`
must give the exact result.

- VB6 builds `WholeTest.vbp` (`Whole.bas` and the test module
  `WholeTest.bas`) into a temporary folder.
- The program reads `cases.txt` and writes one result per case.
- PowerShell works out the expected values with `[bigint]` and `[long]`.

The cases are:

- edge values: 0, +-1, the `Long` and 64-bit limits and their neighbours,
  and values near the multiplication boundary 2^31.5;
- 1,000 random pairs (fixed seed) over the whole range and near zero.

What is checked:

- `+ - * \ Mod`, negation and compare on every pair;
- overflow returns `False`;
- division and `Mod` by zero return `False`;
- -2^63 `\` -1 and -2^63 `Mod` -1 return `False` (VB6's own `Mod` fails
  there with error 6);
- `Mod` has the sign of the dividend;
- `And`, `Or`, `Xor` and `Not` work on all 64 bits;
- logical shifts by 0 to 63, and by counts outside that range (result 0);
- decimal, hex (`&H`) and octal (`&O`) text in, including limits, overflow
  and malformed text;
- decimal and hex text out;
- `WholeToLong`, `WholeFromLong`, and a result written into its own
  operands;
- every operation that fails (`False`) leaves its result as it was: the
  result holds a sentinel (4242) before the call and is compared after it.

**The 128-bit part** (Target-Design 6.8, 6.10): every operation of
`compiler\src\WideArithmetic.bas`, the constant folder's 128-bit whole
numbers (a record of two `Whole`s, the signed upper half and the lower 64
bits), on edge values (the 64-bit and 128-bit limits and their neighbours,
carries between the halves, the multiplication boundary near 2^63.5) and
1,000 random pairs: `+ - * \ Mod`, negation, compare, `And`/`Or`/`Xor`/`Not`,
to and from 64 bits, `False` with the result unchanged beyond 128 bits, for a
divisor of 0 and for -2^127 `\` -1, and a result written into its operands.
Verified on the VB6 machine 2026-12-07 with the constant folder (record:
`compiler\tests\constant-folding\README.md`): 36 of 36 checks, 44,419 cases.

The UBE build of `Whole` (the library's, on `LongLong`) is added to this
gate in S4.

Run: `powershell -File compiler\tests\whole-agrees\check.ps1`
