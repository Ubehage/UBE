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

The UBE build of `Whole` (the library's, on `LongLong`) is added to this
gate in S4.

Run: `powershell -File compiler\tests\whole-agrees\check.ps1`
