# The kind of a number and of a result

Which kind of value a number written in a program is, and which kind the
result of an operator on two numbers is. Changed on 2026-12-03 as the fourth
step of the roadmap item "VB6 values": both are now as in Visual Basic 6,
except that arithmetic on whole numbers works as a `Long` at least (changed
on 2026-12-04). Until this step a number written without a type character
took the kind of the place it was going to (`L = 30000 + 30000` was worked
out as a `Long`), two `Byte`s were added as `Integer`s, and `&HFF` was
refused.

```vb
Dim L As Long
L = &HFF            ' 255
L = &HFFFF          ' -1: sixteen bits are an Integer
L = &HFFFF&         ' 65535: the type character makes it a Long
L = 30000 + 30000   ' 60000: a result known when the program is built is not held to an Integer
L = i * 1000        ' 30000000 with an Integer of 30000: arithmetic works as a Long at least
```

## What it does

Checked against Visual Basic 6.00.9782 with a probe that assigned 158
expressions to a `Variant` and reported its kind and value.

- **A whole number without a type character** is an `Integer` up to 32767, a
  `Long` up to 2147483647 and a `Double` above that. The minus sign before a
  number is not part of the number: `-32768` is a `Long` and `-2147483648` a
  `Double`.
- **A number with a fraction or an exponent** is a `Double`.
- **A type character** names the kind: `%` `Integer`, `&` `Long`, `!`
  `Single`, `#` `Double`, and `&&` `LongLong`. A number that does not fit the
  kind is not built.
- **`&H` and hexadecimal digits, `&O` and octal digits** are a pattern of
  bits with a sign. A pattern of at most 16 bits is an `Integer` (`&HFFFF` is
  -1, `&H8000` is -32768), a longer one of at most 32 bits a `Long`
  (`&HFFFFFFFF` is -1). `&` after the digits makes a `Long` of any pattern of
  at most 32 bits (`&HFFFF&` is 65535), and `%` asks for an `Integer`.
  Leading zeros do not count: `&H0000FFFF` is the `Integer` -1.
- **`+`, `-` and `*`** work in the wider kind of the two values: `Long`,
  `Single`, `Double`. A `Byte` and an `Integer` are worked on as a `Long`
  (see "Different from VB6"); with a `Single` or a `Double` they give that
  kind. A `Single` with a `Long` is a `Double`. A result that does not fit
  the kind is error 6: 2000000000 + 2000000000 in two `Long`s.
- **`/`** gives a `Double`, but a `Single` when one value is a `Single` and
  the other a `Single`, an `Integer` or a `Byte`. **`^`** gives a `Double`.
- **`\` and `Mod`** work in the wider kind of two whole numbers, a `Long` at
  least. A value with a fraction is made a `Long` first, rounded to the even
  number in the middle: `7.5 \ 2` is 4. A value too large for a `Long` is
  error 6.
- **`And`, `Or` and `Not`** on whole numbers work in the wider kind; two
  `Byte`s stay a `Byte` and two `Integer`s an `Integer`, and `Not` of a
  `Byte` is a `Byte` (`Not 200` is 55).
- **The minus sign before a value** keeps the kind, but makes a `Long` of a
  `Byte` and of an `Integer`. The lowest `Long` has no opposite: error 6.
- **A comparison** is a `Boolean`.

## Different from VB6

- **`+`, `-`, `*`, `\`, `Mod` and the minus sign on a `Byte` or an
  `Integer`** work as a `Long`: with `i = 30000`, `i * 1000` is the `Long`
  30000000, `i + i` the `Long` 60000 and `i Mod 7` the `Long` 5; with two
  `Byte`s of 200, `b + b` is the `Long` 400; `-m` with the `Integer` -32768
  is the `Long` 32768. Only storing the result in a narrower variable can
  fail (error 6). Visual Basic 6 works on two `Byte`s as a `Byte` and on two
  `Integer`s as an `Integer`, makes an `Integer` of `-b`, and raises error 6
  in the arithmetic. The owner decided this on 2026-12-03 (section 3.11 of
  `../../../lang-doc/UBE-language.md`); the gate holds 25 such expressions,
  22 of which were in its list of rows as VB6 gives them until then.
- **A result of numbers written in the program, or of constants, that does
  not fit their kind** has the next wider kind that holds it: `30000 + 30000`
  is the `Long` 60000, `200 * 200` the `Long` 40000, `2147483647 + 1` the
  `LongLong` 2147483648, `-&H8000` the `Long` 32768, and a `Single` result
  too large for a `Single` is a `Double`. It holds for `+`, `-`, `*`, `\`
  and the minus sign; `\` makes a `LongLong` of a value with a fraction that
  is too large for a `Long`. Visual Basic 6 raises error 6 when the statement
  runs, and so does UBE when a variable is one of the two and the result
  does not fit a `Long` (`l + l`). The owner decided this on 2026-12-03
  (section 3.10 of
  `../../../lang-doc/UBE-language.md`); until then such a result was refused
  when the program was built.
- **A result that cannot be at all** is refused when the program is built
  (0/11/25): `1 / 0`, `i \ 0`, a whole number outside a `LongLong`, a
  `Double` too large. Visual Basic 6 builds it and raises error 6 or 11 when
  the statement runs.
- **A `LongLong`**, which VB6 does not have, is wider than a `Long`: with a
  whole number the result is a `LongLong`, with a `Single` or a `Double` a
  `Double`. `\` and `Mod` with a `LongLong` and a value with a fraction work
  in `LongLong`.
- **A pattern of more than 32 bits after `&H` or `&O`** is a `LongLong`
  (`&H100000000` is 4294967296, sixteen `F` are -1), and `&&` after the
  digits makes a `LongLong` of any pattern. VB6 refuses a pattern that long.
  More than 64 bits are refused here too (0/11/20).
- **`&` and digits without `O`** (`&17`) is an octal number in VB6. Here it
  is not read as a number (8/3/11).
- **A `Boolean` in arithmetic** (`True + 1`, `-Flag`, `Flag And 5`), **a text
  in arithmetic** (`"5" + 5`, `"5" * 2`) and **`Xor`, `Eqv` and `Imp`** are
  not there yet. They are listed under "VB6 values" in `../../Roadmap.md`.
- **`And` and `Or` on a value with a fraction** (`1.5 And 3`) are refused;
  VB6 makes it a `Long` first.

## The compiler's own source

The compiler and UBECore are built first by the seed, which keeps the old
rule, and then by the compiler itself. Before the rule was changed, a
compiler with a temporary report listed every operator in the two whose kind
is another under the new rule: 2,704 places. All but four are additions,
subtractions and comparisons with a small number (`Node - 1`, `Index + 1`,
`Source(Cursor) = 46`) that now work in a narrower kind with the same
result. The four were rewritten so that they mean the same under both rules:

- `BinaryFloatPower.Add` and `Subtract` added and subtracted two `Byte`s of
  a long number (`A(I) + B(I) + Carry`); as two `Byte`s that is error 6 above
  255 and below 0. They now start from the `Long`.
- `NativeIntrinsics` and `NativeObjects` multiplied a `Long` number of cells
  by 8 where a `LongLong` was wanted; the 8 is now written `8&&`.

`ConstantValues.Minimum` wrote the lowest `Long` as `-2147483648`, which is
a `Double` under the new rule; it is now written `-2147483648&&`.

`Node - 1` with a `Long` is now worked out as a `Long`, where it was a
`LongLong` when the result was an index. In an unoptimized build that is
three more values each time (both operands are cut to 32 bits and the result
is widened again), about 6% for a procedure, and three procedures went over
the frame limit of 4 KB (`undefined symbol: __chkstk`; the limit is an open
item in `../../Roadmap.md`). A part of each was moved into a procedure of its
own: `ExpressionBinder.BindNumericBinary` (from `BindBinary`),
`ExpressionBinder.SelectMember` (from `ResolveMemberValue`) and
`NativeControl.AssignAggregate` (from `TryEmitAssignment`). Three more that
the notes called close to the limit were split the same way while the three
were being looked for: `ExpressionBinder.FindInModules` (from `LookupName`),
`BindNewObject` and `BindNamedValue` (from `BindExpression`), and
`NativeExpressions.CallReceiver` and `EmitGivenArguments` (from `EmitCall`).
None of the splits changes what the compiler does.

## Left for the next step

What VB6 gave for the expressions of the probe that are not in the gate,
because the compiler does not have them yet or does them differently. The
variables are `b = 200`, `c = 100` (`Byte`), `i = 30000` (`Integer`),
`l = 100000` (`Long`), `s = 2.5` (`Single`), `f = True`, `g = False` and
`t = "12"`.

| Expression | VB6 | | Expression | VB6 |
|---|---|---|---|---|
| `&17` | `Integer` 15 | | `"5" + 5` | `Double` 10 |
| `f + f` | `Integer` -2 | | `"5" & 5` | `String` 55 |
| `f + 1` | `Integer` 0 | | `"5" + "5"` | `String` 55 |
| `f - g` | `Integer` -1 | | `"5" * "5"` | `Double` 25 |
| `-f` | `Integer` 1 | | `"5" * 2` | `Double` 10 |
| `f * 2` | `Integer` -2 | | `"5" + 2.5` | `Double` 7.5 |
| `f / g` | error 11 | | `"a" + 5` | error 13 |
| `f \ f` | `Integer` 1 | | `t + i` | `Double` 30012 |
| `f And i` | `Integer` 30000 | | `t * i` | `Double` 360000 |
| `f Or b` | `Integer` -1 | | `t + s` | `Double` 14.5 |
| `f < g` | `Boolean` True | | `t & i` | `String` 1230000 |
| `b Xor c` | `Byte` 172 | | `i + t` | `Double` 30012 |
| `i Xor l` | `Long` 127888 | | `i \ t` | `Long` 2500 |
| `f Eqv g` | `Boolean` False | | `i / t` | `Double` 2500 |
| `b Imp c` | `Byte` 119 | | `-t` | `Double` -12 |
| `b + t` | `Double` 212 | | `Not t` | `Long` -13 |
| `f + t` | `Double` 11 | | | |

The probe also gave, for the results the compiler gives a wider kind:
`30000 + 30000`, `200 * 200`, `32767 + 1`, `2147483647 + 1`, `100 * 1000`,
`3000000000# \ 2` and `-&H8000` error 6; and for those it refuses to build:
`i \ 0`, `i / 0`, `i Mod 0` and `d / 0` error 11; `0 / 0` error 6.

## How it is built

- `ConstantValues.TryLiteral` reads a number and tells its kind. It no longer
  takes the kind of the destination as an argument. `BasedLiteral` reads the
  `&H` and `&O` forms with `InvariantNumbers.TryParsePattern`, the reader that
  a text given to a number uses too.
- `ConstantValues.BinaryType` is the kind in which two values meet, and
  `ConstantValues.BinaryDomain` the kind in which an operator works. The
  binder (`ExpressionBinder.BindBinary`) and the evaluation of constants use
  the same two functions.
- `ConstantValues.TryBinary` and `TryUnary` work a whole-number result out
  as a `LongLong` and give it the kind of `BinaryDomain` or, when it does not
  fit, the next wider one (`WidenedType`). The binder gives the expression
  the kind they return.
- `BinaryDomain` makes a `Long` of a `Byte` and of an `Integer` for `+`,
  `-`, `*`, `\` and `Mod`, and `ExpressionBinder.BindUnary` does the same
  for the minus sign. `NativeValues.EmitArithmetic` and `CheckedDivision`
  therefore never work on a `Byte`; the branches that made a `Byte` of the
  result again were removed.

## Test

```powershell
powershell -NoProfile -File compiler/tests/number-kinds/check.ps1 -CompilerExe <UBE.exe>
```

It builds one program, unoptimized and optimized, that assigns 88
expressions to a `Variant` and compares the kind and the value, or the number
of the error, with what VB6 gave; then 27 expressions with a `LongLong` or a
long pattern, 25 on a `Byte` or an `Integer` that are worked out as a
`Long`, 18 whose result has a wider kind than its numbers, and 14 programs
that must not be built.

## Record

2026-12-03, Visual Basic 6.00.9782 and Clang 23.1.3.

| Command | Result |
|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `compiler/tests/number-kinds/check.ps1 -CompilerExe <UBE.exe>` | Passed, 334 assertions. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | 137 passed, 26 skipped, 4 failed. |

Three of the four are the gates that failed before this step
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1` and
`runtime/tests/managed-text/support-install-check.ps1`). The fourth was
`bootstrap/tests/self-hosting/check.ps1`: its program
`bootstrap/tests/integer-operations/Probe.bas` used `CInt`, which the seed
does not have. The program was changed to give the `Byte` to an `Integer`
first, and the gate then passed alone (1,012 assertions), as did
`bootstrap/tests/integer-operations/check.ps1`. The compiler was not changed
after the run.

Gates whose expected results were written for the old rule and were changed
with this step: `bootstrap/tests/constant-values`,
`bootstrap/tests/integer-operations`,
`runtime/tests/floating-point/frontend` (`RoundedDivision.bas`),
`compiler/tests/class-members` (`execution-main.bas`),
`compiler/tests/conditional-compilation` (`expression-check.ps1`) and
`compiler/tests/conversion-functions` (new rows for `Hex` and `Oct` of a
number written in the program).

After the owner's decision of the same day that a result of numbers written
in the program has the next wider kind when it does not fit:

| Command | Result |
|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `compiler/tests/number-kinds/check.ps1 -CompilerExe <UBE.exe>` | Passed, 358 assertions. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | 138 passed, 26 skipped, 3 failed: the three that failed before. |

Gates changed with it, because they expected the refusal:
`bootstrap/tests/constant-values` (168 vectors),
`bootstrap/tests/integer-operations` (the constants that must not be built
are now given to a kind too narrow for them) and
`compiler/tests/conditional-compilation` (`expression-check.ps1`, 69 cases).

After the owner's decision of 2026-12-03 that arithmetic on whole numbers
works in 32 bits at least, on 2026-12-04:

| Command | Result |
|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `compiler/tests/number-kinds/check.ps1 -CompilerExe <UBE.exe>` | Passed, 364 assertions. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | 138 passed, 26 skipped, 3 failed: the three that failed before. |

Gates changed with it: `bootstrap/tests/constant-values` (two `Byte`s and
two `Integer`s give a `Long`; rows for `\` and `Mod` added),
`bootstrap/tests/integer-operations` (`Probe.bas` gives a result too large
to an `Integer`, which is error 6 from the seed, in the arithmetic, and from
the compiler, when it is stored; the two checks of an `Integer` product
divided again were removed, because the compiler no longer fails there) and
`compiler/tests/conditional-compilation` (`expression-check.ps1`, eight
cases of arithmetic on two `Integer`s are a `Long`).
