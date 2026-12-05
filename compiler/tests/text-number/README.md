# A text as a number

This gate checks how a `String` becomes a number when it is given to a
number variable or a `Boolean`. The text is read the way Visual Basic 6
reads it, with the signs of the regional settings. It is part of the roadmap
item "VB6 values" in `../../Roadmap.md`.

```vb
Dim D As Double
Dim L As Long
D = "1.000,5"      ' 1000.5 where the decimal sign is a comma
L = "2,5"          ' 2: a half goes to the even whole number
L = "&HFF"         ' 255
L = "(5)"          ' -5
```

## Test

```powershell
powershell -NoProfile -File compiler/tests/text-number/check.ps1 -CompilerExe <UBE.exe>
```

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`.

The gate builds one program, unoptimized and optimized, that gives 175 texts
to a `Double`, a `Long`, a `Boolean`, a `Single`, an `Integer` and a `Byte`,
and nine more to a `LongLong`, a `Long` and a `Double`. Each result must be
the number or the error VB6 gave. Then it checks a text written in the
program, a text in a `Variant`, and a text given to a `Long` parameter.

## What it does

Checked against Visual Basic 6.00.9782 with a probe program of some 300 texts
on a machine whose decimal sign is a comma and whose sign for grouping digits
is a full stop. The examples below are written as on that machine.

- **White space** around the number is passed over: spaces, tabs, line ends
  and the other Unicode spaces. A text that is empty or only white space is
  error 13.
- **The decimal sign** is the one of the regional settings and may stand
  once. It may stand first or last: `,5` is 0.5 and `5,` is 5.
- **The sign that groups digits** is passed over wherever it stands after the
  first digit: `1.000,5` is 1000.5, `1.5` is 15, `1,5.5` is 1.55. Before the
  first digit it is error 13: `.5`.
- **A negative number** is written with a minus sign before it, a minus sign
  after it, or parentheses around it: `-5`, `5-`, `(5)`. White space may
  stand between the mark and the number (`- 5`, `5 -`, `( 5 )`). Two marks
  are error 13: `-5-`, `(-5)`, `--5`. A plus sign may stand before or after.
- **An exponent** follows `E` or `D` in either case, with a sign if wanted
  and at least one digit: `1e3`, `1D-2`, `1,5E+2`. Nothing but a sign after
  the number may follow it: `1e5-` is -100000.
- **`&H` and hexadecimal digits, `&O` or `&` alone and octal digits** are a
  whole number. They take no sign and no parentheses. The digits are a
  pattern of bits with a sign: `&HFFFF` is -1 in an `Integer` and 65535
  elsewhere, and `&HFFFFFFFF` is -1 everywhere.
- **A whole-number variable** gets the nearest whole number, worked out from
  the digits of the text and not from a `Double`. A number in the middle goes
  to the even one: `2,5` is 2, `3,5` is 4 and `2,5000000000000001` is 3. A
  number outside the variable's range after rounding is error 6.
- **A `Single` or a `Double`** gets the nearest number it can hold. A number
  too small to hold is zero; one too large is error 6. A text just above the
  largest number, below the middle to the next step
  (`3,4028235e38` for a `Single`), is the largest number.
- **A `Boolean`** is `True` or `False` for those words in any case, and for
  `#TRUE#` and `#FALSE#` in capitals; white space around a word is not
  accepted. Any other text is read as a `Double` and is `True` unless the
  number is zero. An empty text is error 13. (VB6 gives error 5 only for a
  `String` variable that was never given a value. An empty text that was
  assigned, or written as `""`, is error 13 in VB6 too.)
- **Anything else** is error 13: letters, a type character (`5%`), a second
  decimal sign, digits that are not the ASCII digits, `Infinity`.

A text written in the program (`L = "25"`) is read when the program runs,
with the settings of the machine it runs on, as in VB6. `L = "abc"` is built
and is error 13 when the statement runs.

## Different from VB6

- **The currency sign.** VB6 passes over the currency sign of the regional
  settings before or after a number (`kr. 5` is 5 on a Danish machine). Here
  that is error 13. It belongs with `Currency`, later in "VB6 values".
- **`&H` with more than 32 bits.** Here such a pattern is a `LongLong`: a
  `LongLong`, a `Single` and a `Double` take it, and the smaller whole-number
  variables give error 6. VB6 has no `LongLong`. It gives a `Double` the same
  number, and error 6 to a `Long` up to some length, but error 13 for 16
  digits, and it gives an `Integer` the lower 32 bits (`&HFFFFFFFFFF` is -1).
  An octal pattern of 64 bits is error 13 in VB6 and a number here.
- **The last bit of a `Double`.** VB6 does not always give the nearest
  `Double` for a text with more than some 17 digits
  (`9007199254740993,0000001`); here the nearest is always given.
- **A character with the code zero** ends the text in VB6 (`12`, a zero
  character and `abc` is 12). Here it is an ordinary character: error 13.
- **`Const`** with a text for a number (`Const N As Long = "12"`) and a text
  in `#If` are read by the compiler in one fixed form with a full stop,
  whatever the regional settings are. A text as the default of an `Optional`
  number parameter (`Optional N As Long = "12"`) must be a number in that
  fixed form, or the program is not built; its value is then read when the
  program runs, with the signs of the machine. Not compared with VB6.

`Val`, `CDbl`, `CLng` and the other conversion functions are described in
[../conversion-functions/README.md](../conversion-functions/README.md).

## How it is built

- **Reading** is in `InvariantNumbers` in UBECore:
  `TryParseWrittenFloating`, `TryParseWrittenInteger` and
  `TryParseWrittenBoolean`. They take the decimal sign and the grouping sign
  as arguments and hold no settings themselves. A decimal number is first
  rewritten into the fixed form (`PlainDecimal`) and then read by the
  procedures that read the fixed form, so rounding and range checks are
  shared with the compiler's own reading of numbers.
- **The signs** are asked for by `Text.ToFloating`, `Text.ToInteger` and
  `Text.ToBoolean` at each conversion, with the primitive
  `System.TryLocaleSign`. These are the functions the compiler calls when a
  text becomes a number.
- **The compiler** does not work out the number of a text that is written
  in the program (`ExpressionBinder.ConvertValue` and
  `BindScalarAssignment`). `BindDefaultValue` checks the default of an
  `Optional` parameter.
- **A number above the largest `Single` or `Double`** that rounds to the
  largest one is that number everywhere, also where the compiler reads a
  number written in a program. `BinaryFloat.TryParseDecimal` rounds first
  and reports error 6 only for a number that is too large after rounding.

## Not checked

- A machine whose decimal sign is a full stop, or whose grouping sign is a
  space: the gate rewrites its texts with the signs of the machine it runs
  on, and has run only where they are a comma and a full stop.
- A sign that is more than one character. The first UTF-16 unit of the
  system's sign is used.

## Record

Run on 2026-12-03 with a compiler built from the VB6 seed, on a machine
whose decimal sign is a comma and whose grouping sign is a full stop:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/text-number/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 2174 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them `bootstrap/tests/self-hosting/check.ps1`, `compiler/tests/emission-cancellation/check.ps1` and `compiler/tests/number-text/check.ps1` | 136 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

In this run an empty text given to a `Boolean` was error 5. The gate was
changed to expect error 13 the same day and passed again; that run is
recorded in
[../conversion-functions/README.md](../conversion-functions/README.md).

Gates in other folders that were changed with this work:

- `runtime/tests/floating-point/frontend/check.ps1`: `StringBinding.bas` gave
  the text `1.5` to a `Double`, which is 15 on this machine; it makes its
  texts from numbers. The fixture `ConstantNonfiniteText.bas` (`Value = "NaN"`
  must not build) was removed: that statement is built and is error 13 when
  it runs, which `StringBinding.bas` checks.
- `runtime/tests/managed-text/text-check.ps1`: `TextProbe.bas` wrote `2.5`
  and `3.5` with a full stop, and expected the text `1e-99999` to be `True`
  as a `Boolean`. VB6 reads it as a `Double`, which is zero, so it is `False`
  (`1e-400` in the probe); the probe expects that and uses `1e-320` for a
  small number that is `True`.
- `runtime/tests/managed-text/support-roles-check.ps1`: the symbol numbers of
  the procedures in `Text.bas` moved by one after the added
  `WrittenNumberSigns`.
- `std-lib/tests/floating-point/check.ps1`: its oracle called every text
  above the largest number an overflow; it rounds first, as the library
  does.

`compiler/tests/optional/check.ps1` was not changed. It showed that
`Optional B As Long = "abc"` was built once the compiler did not read texts
itself; the check in `BindDefaultValue` was added for it.
