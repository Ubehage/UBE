# A number as text

How a `Single` and a `Double` become text. Changed on 2026-12-02 as the first
step of the roadmap item "VB6 values": the text is now the one Visual Basic 6
makes, where it was the shortest text that reads back as the same number.

```vb
Dim S As String
S = 0.1 + 0.2      ' "0.3", or "0,3" where the decimal sign is a comma
S = 1 / 3          ' "0.333333333333333"
S = 2 ^ 53         ' "9.00719925474099E+15"
```

## What it does

Checked against Visual Basic 6.00.9782 with two probe programs on a machine
whose decimal sign is a comma. The rules are what VB6 did; the table shows
them on a few numbers, written here with a full stop.

A number becomes text when it is assigned to a `String`, joined with `&`,
held in a `Variant` that is assigned to a `String`, or printed with
`Print #`:

- **Digits.** At most 15 for a `Double` and 7 for a `Single`. The last one is
  rounded, and a half goes away from zero. Zeros at the end are left out.
- **The decimal sign** is the one of the user's regional settings, read each
  time. `lang-doc/UBE-language.md` (section 6) says the regional settings
  apply where VB6 uses them.
- **A number below 1** has a zero before the sign: `0.5`, `-0.5`.
- **Plain digits** are used when the whole part has at most 15 digits (7 for
  a `Single`), and for a number below 1 when the zeros after the sign and the
  digits together are at most 15 (7).
- **Otherwise** the form is one digit, the sign, the other digits, `E`, a
  plus or minus, and at least two digits of exponent.

| Number | `Double` | `Single` |
|---|---|---|
| 0.1 + 0.2 | `0.3` | |
| 1 / 3 | `0.333333333333333` | `0.3333333` |
| 100000000000000 | `100000000000000` | `1E+14` |
| 1E+15 | `1E+15` | |
| 1234567890123456 | `1.23456789012346E+15` | |
| 12345678 | `12345678` | `1.234568E+07` |
| 0.00001 | `0.00001` | `0.00001` |
| 0.0000123456789012345 | `1.23456789012345E-05` | |
| 0.00012345 | `0.00012345` | `1.2345E-04` |
| 1125899906842625 | `1.12589990684263E+15`: the sixteenth digit, a five, goes up | |

`Write #` writes the same digits with a full stop whatever the system's sign
is and without the zero before it (`.5`, `-.25`), as VB6 does.

Whole numbers, `True` and `False` are unchanged.

## Different from VB6

- **Text to a number** still reads a full stop and not the system's sign, so
  on a machine with a comma a number written to text is not read back by an
  assignment (`"0,5"` is error 13). That is the next step of "VB6 values".
- **`Str`, `CStr`, `Format` and `Val`** do not exist yet. `Str` would give the
  form of `Write #` with a space before a number that is not negative.
- **`Currency`, `Date` and `Decimal`** are not values yet.
- **An infinity and a value that is not a number** are error 6 when they
  become text. An arithmetic result of that kind is an error before it gets
  that far, so this was not compared with VB6.

## How it is built

- **The digits** come from `BinaryFloatText.TryAppendShown` in UBECore. It
  takes the exact decimal expansion of the number
  (`BinaryFloat.TryDecimalDigits`), keeps the highest 15 or 7 digits, rounds,
  and chooses the form. It always writes a full stop.
- **The sign** is put in by `Text.ShownFloating`, which asks the runtime for
  the decimal sign with the new primitive `System.TryLocaleSign` (on Windows
  `GetLocaleInfoW`, the user's default locale). `Text.PlainFloating` gives the
  form with a full stop and no zero for `Write #`.
- **The compiler** calls a library function when a `Single` or a `Double`
  becomes text. That function was `Text.FromFloating`; it is now
  `Text.ShownFloating` (`compiler/text/catalog.json`, the group
  `SupportName`). `Text.FromFloating` still gives the shortest text that
  reads back, with a full stop, for code that needs that.
- **The bits of a number.** `Get`, `Put` and `Write #` used the text of a
  number to reach its bits. They now use two new primitives,
  `FloatPrimitives.TryToBits` and `TryFromBits`, so a number goes to and from
  a file exactly and without a conversion.

## Not checked

- A decimal sign that is not one character of the Basic Multilingual Plane.
  The first UTF-16 unit of the system's sign is used.
- A change of the regional settings while a program runs. The sign is asked
  for at each conversion, so the next conversion uses the new one.
- A machine whose decimal sign is a full stop: the gate takes the sign from
  the machine it runs on, and has run only where it is a comma.

## Test

```powershell
powershell -NoProfile -File compiler/tests/number-text/check.ps1 -CompilerExe <UBE.exe>
```

It builds one program, unoptimized and optimized, that writes 49 `Double`
values and 18 `Single` values as text, then a number joined to a text, two in
a `Variant`, a `Print #` and a `Write #`. Each line must be the text VB6 gave,
with VB6's comma replaced by the decimal sign of the machine.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed, on a machine
whose decimal sign is a comma:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/number-text/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 150 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them the four in `compiler/tests/numbered-files/` and `compiler/tests/emission-cancellation/check.ps1` | 135 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

Two gates were changed with this step, because they held the old text of a
number or the old name of the library function:
`runtime/tests/floating-point/frontend/StringBinding.bas` now accepts either
decimal sign and `0` for a negative zero, and
`runtime/tests/managed-text/support-roles-check.ps1` names `ShownFloating`
and the new symbol numbers of `Text.bas`.
