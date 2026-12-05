# The conversion functions

This gate checks `CBool`, `CByte`, `CInt`, `CLng`, `CSng`, `CDbl`, `CStr`,
`CVar`, `Hex`, `Oct`, `Str`, `Val`, `Int` and `Fix`, and `CLngLng` for the
`LongLong` that VB6 does not have. They are ordinary UBE code in the module
`Conversion` of UBECore (`std-lib/src/portable/Conversion.bas`); the
compiler knows nothing about them. They are part of the roadmap item "VB6
values" in `../../Roadmap.md`.

```vb
Dim L As Long
L = CLng("1.000,5")     ' 1000 where the decimal sign is a comma; 1000,5 rounds to the even 1000
Print #1, Hex(255)      ' FF
Print #1, Str(0.5)      ' " .5": a full stop whatever the regional settings say
Print #1, Val("12abc")  ' 12
Print #1, Int(-2.5)     ' -3
```

## Test

```powershell
powershell -NoProfile -File compiler/tests/conversion-functions/check.ps1 -CompilerExe <UBE.exe>
```

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`.

The gate builds one program, unoptimized and optimized, that gives 240
values (an `Integer`, a `Long`, a `Byte`, a `Boolean`, a `Variant` that holds
nothing, a `Single`, a `Double` and 173 texts) to each of the 14 functions
and compares the kind and the value of every result, or the number of the
error, with what VB6 gave. Then 29 checks of what VB6 does not have or was
not asked: a `LongLong`, the names with a type character, and a `Boolean`
given to a `Byte`. The recorded run is older than five of these 29 checks:
it had 24. The program takes some minutes, because of the slow texts
named under "Found, not solved". On a machine with other regional settings
than the probe's, the results that depend on them are passed over.

## What they do

Checked against Visual Basic 6.00.9782 with a probe that gave 240 values to
the 14 functions, on a machine whose decimal sign is a comma.

- **The functions that start with `C`** do what an assignment to a variable
  of that kind does. A number with a fraction goes to the nearest whole
  number and one in the middle to the even one (`CLng(2.5)` is 2, `CLng(3.5)`
  is 4); a number outside the range is error 6; a text is read with the
  regional settings, as [../text-number/README.md](../text-number/README.md)
  describes; `CStr` of a number with a fraction has the decimal sign of the
  regional settings, as [../number-text/README.md](../number-text/README.md)
  describes. `CStr` of a `Variant` that holds nothing is the empty text.
- **`Hex` and `Oct`** write a whole number without a sign. A negative number
  is written as its pattern of bits: 16 bits for an `Integer`, a `Byte` and a
  `Boolean` (`Hex(-1)` with an `Integer` is `FFFF`), 32 bits for anything
  else, which is made a `Long` first as `CLng` makes it (`Hex(-1&)` is
  `FFFFFFFF`, `Hex(255.5)` is `100`, `Hex(4294967296#)` is error 6). A whole
  number written without a type character is an `Integer` when it fits
  ([../number-kinds/README.md](../number-kinds/README.md)), so `Hex(-1)` is
  `FFFF`.
- **`Str`** writes a number with a full stop whatever the regional settings
  say, without a zero before the full stop, and with a space before a number
  that is not negative: ` .5`, `-.5`, ` 1.5E+20`, ` 255`. A text is read as a
  number first, with the regional settings (`Str("1,5")` is ` 1.5`). `True`
  and `False` are those words.
- **`Val`** reads the number a text starts with, with a full stop whatever the
  regional settings say, and stops at the first character that cannot belong
  to it: `Val("12abc")` is 12, `Val("1,5")` is 1 and `Val("abc")` is 0.
  - Spaces, tabs, line feeds, carriage returns and the wide space U+3000 are
    passed over wherever they stand: `Val("1 2 3")` is 123 and
    `Val("1 e 3")` is 1000.
  - One sign may stand first. A full stop may stand once, also first
    (`Val(".5")` is 0.5). An exponent follows `E` or `D` in either case; an
    exponent without digits is not read (`Val("1e")` is 1).
  - After an ampersand come hexadecimal digits (`&H`) or octal digits (`&O`
    or the ampersand alone). The digits are a pattern of 32 bits, and what
    does not fit is lost. A pattern of 16 bits or less is an `Integer` with a
    sign (`Val("&HFFFF")` is -1), a longer one a `Long` with a sign. An
    ampersand after the digits makes any pattern a `Long`
    (`Val("&HFFFF&")` is 65535); a percent sign asks for an `Integer` and is
    error 6 when the pattern is longer. A sign before the ampersand makes the
    result 0.
  - A number too large for a `Double` is error 6. `Val` of a number is `Val`
    of its text, so `Val(1.5)` is 1 where the decimal sign is a comma.
- **`Int` and `Fix`** take the fraction off: `Int` goes down (`Int(-2.5)` is
  -3) and `Fix` towards zero (`Fix(-2.5)` is -2). The result is the kind of
  value that was given: a `Single` stays a `Single`. A text is read as a
  `Double`, and a `Boolean` and a `Variant` that holds nothing give an
  `Integer`.
- **A name with a type character** is the same function: `Hex$`, `Oct$`,
  `Str$`.
- **A `Boolean` given to a `Byte`** is 255 for `True`, as in VB6, also in
  `Const … As Byte = True`. The seed refuses it; the compiler's own source
  does not use it.

## Different from VB6

- **`Null`** in these functions is described in
  [../variant-values/README.md](../variant-values/README.md). `Hex`, `Oct`
  and `Str` give error 94 for `Null`, where VB6 gives `Null`.
- **`CCur`, `CDate`, `CDec`, `CVDate`, `CVErr` and `Error`** wait for
  `Currency`, `Date` and the rest of `Variant`. **`CLngPtr`** waits for
  `LongPtr`.
- **A `LongLong`** is written by `Hex` and `Oct` with all its 64 bits when it
  is negative (`Hex` of -1 is sixteen `F`). VB6 has no `LongLong`.
- **A pattern of more than 32 bits after `&H` or `&O`** in a text given to a
  function that starts with `C`, or to `Hex`, `Oct`, `Str`, `Int` and `Fix`,
  is a `LongLong` here; VB6 gives each kind of variable something else
  ([../text-number/README.md](../text-number/README.md)). `Val` loses the
  upper bits, as in VB6.
- **`Val("1e99999999999")`** is error 6 here. VB6 gives 0: it loses the upper
  digits of the exponent.
- **`0e99999`**, a zero with a large exponent, is 0 for every function here.
  VB6 gives 0 as a `Double` and error 6 as a whole number.

## Found, not solved

- **Every call hands its value over in a `Variant`.** That is how one
  function can take a number or a text, but it costs more than the
  conversion itself. Where the compiler knows the kind of the argument it
  could do the conversion in place, as it does for an assignment.
- **Reading a text with a very large or very small exponent as a `Single` or
  `Double` is slow**: about half a second for `1e308` and over a second for
  `4,9e-324` in an optimized program, where `12` or `1e22` take no time that
  can be measured. The time is spent in `BinaryFloat.TryParseDecimal`, which
  works with whole decimal expansions; it is the same code that reads a
  number written in a program. These functions did not cause it. Listed in
  `../../Roadmap.md`.

## How it is built

- `Conversion.bas` is listed in `std-lib/UBECore.UBE` and needs no support
  from the compiler: a program reaches a public function of UBECore by its
  plain name.
- A function that starts with `C` is one assignment from a `ByVal … As
  Variant` parameter to the result.
- `Hex` and `Oct` share `InBase`, `Int` and `Fix` share `WholePart`.
- `Val` rewrites what it reads into the one form `BinaryFloat.TryParse`
  reads, so the rounding is the one used everywhere else.
- `Str` uses `Text.PlainFloating`, which `Write #` uses too.

## Record

Run on 2026-12-03 with a compiler built from the VB6 seed, on a machine
whose decimal sign is a comma and whose grouping sign is a full stop:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/conversion-functions/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 7188 assertions |
| `compiler/tests/text-number/check.ps1 -CompilerExe <UBE.exe>` | An empty text given to a `Boolean` is error 13 | Passed, 2174 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them `bootstrap/tests/self-hosting/check.ps1` | 136 passed, 26 skipped, 4 failed |
| `bootstrap/tests/constant-values/check.ps1 -BootstrapExe <seed>` | The fourth failure, after its expectation was changed | Passed |

Three of the four failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

The fourth, `bootstrap/tests/constant-values/check.ps1`, builds the
compiler's `ConstantValues.bas` with the seed and expected the constant
`True` given to a `Byte` to be out of range. It expects 255. It was run
again alone, with no source changed after the full run; the full run was not
repeated.

`compiler/tests/text-number/check.ps1` was changed with this work too: it
expects error 13 for an empty text given to a `Boolean`.

The rows for `Hex` and `Oct` of a number written in the program were added
later, with the work recorded in
[../number-kinds/README.md](../number-kinds/README.md). The gate has not
been recorded again in this file since; the count of 7188 assertions is from
before those rows.
