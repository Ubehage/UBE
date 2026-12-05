# integer-operations gate: checked `*`, `\` and `Mod`

The same gate runs against the bootstrap and against the UBE-written
compiler:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/integer-operations/check.ps1 -CompilerExe <compiler-executable>
```

The gate uses the common command line to emit and build an executable from
source at O0 and O2. The exit code of the native program reports the result.

## What the gate checks

At run time:

- The product of two `Byte` values given to an `Integer`. The bootstrap
  multiplies them as `Integer` and the UBE-written compiler as `Long`. A
  product too large for the `Integer` is error 6 from both; see
  `compiler/tests/number-kinds/README.md`.
- An `Integer` product too large for the `Integer` it is given to.
- Overflow of `Long` and `LongLong` arithmetic in the width of its type, and
  narrowing of the final result.
- Signed quotient and remainder, division by zero, the smallest value divided
  by -1 (overflow) and the smallest value `Mod` -1 (succeeds).
- A new failure is told apart from an `Err` value left by an earlier one.
- A failed assignment leaves its destination unchanged.
- Operands are evaluated exactly once, from left to right. After a failure
  the later operands are not evaluated.
- A value read earlier in an expression is not changed by a later change of
  the variable.

Grammar and constants:

- `*` binds more tightly than `\`, and `\` more tightly than `Mod`, as in
  VB6. All three associate to the left. This holds for source expressions and
  for constant expressions.
- `Mod` needs white space on both sides. `(5)Mod(2)`, `(5) Mod(2)` and
  `(5)Mod (2)` are rejected.
- Folded constants cover all sign combinations and the extreme values,
  including the largest and smallest `LongLong` divided by three and products
  near the signed limits.
- Rejected constants: a product too large even for the Decimal value the
  bootstrap calculates with, division overflow, a zero divisor and narrowing.
  The bootstrap checks the bounds of a constant product before it multiplies.
- A failed emit or build must leave an existing valid IR file or executable
  exactly as it was.

Control: a changed expected `Byte` product must give native exit code 31.
Restoring the source must give the exact original IR hash and native success
again. So compiling without running cannot pass the gate.

The script has two extra switches, `-BaselineRejection` and
`-ModSpacingReproduction`. They reproduce the behaviour of older builds that
did not have these operators or accepted `Mod` without white space.

## Recorded results

The complete corrected suite, including all 16 numerical/grammar negatives, passed:

- Bootstrap `%TEMP%\ube source semantics cf7c9be7-1c06-4b32-8910-5fb75d3b6825\build\UBE-Bootstrap.exe`: evidence `ube integer operations 645ccce3-c497-4764-8be9-bc1df83a562c`.
- Final actual UBE compiler `%TEMP%\ube integer codec compiler final\UBE.exe`: evidence `ube integer operations b5b11006-35b7-4caf-b0e3-17f5ffc660e8`.

These runs are older than the change of 2026-12-04 that made the UBE-written
compiler multiply two `Byte` values as `Long`. The record of that change is
`compiler/tests/number-kinds/README.md`.

These runs are also older than commit `d2763d2` (2026-11-28). That commit
swapped the ranks of the operators. Before it, `\` bound more tightly than
`*`, and `Mod` more tightly than `\`. So the recorded runs checked the
opposite order from the grammar stated above: they required
`A * B \ C = 40` and `A \ B Mod C = 6`. The gate today requires 45 and 2 for
the same two expressions.
