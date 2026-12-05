# Conversions and arithmetic

Conversions between types and the kind of an arithmetic result are Visual
Basic 6's. The rule is in [`language-spec.md`](language-spec.md), sections 3.6
and 6. This document does not describe VB6. It lists where UBE differs, and
where each difference is tested.

A refused program is reported with three numbers: operation, code and reason.
They are written here as, for example, 0/11/25.

## Differences defined by the language

| Difference | Defined in | Tested by |
|---|---|---|
| A result worked out when the program is built takes the next wider kind when it does not fit the kind VB6 gives it: `30000 + 30000` is the `Long` 60000. | `language-spec.md` section 3.10 | `compiler/tests/number-kinds` |
| Whole-number arithmetic works in 64 bits; a result keeps VB6's kind when it fits, else the next wider kind; only the store into a narrower variable fails. `\`, `Mod` and the logical operators on non-whole or large values work in 64 bits too. Not built yet: today the compiler works in 32 bits and gives `Long` where VB6 gives `Integer` or `Byte`. | `language-spec.md` section 3.11; VB6's kinds in `../compiler/vb6-measurements/NUMBERS.md` | `compiler/tests/number-kinds` (encodes today's behaviour) |
| `LongLong` exists. | `language-spec.md` section 3.3 | `compiler/tests/number-kinds` |

## What follows for `LongLong`

VB6 has no `LongLong`, so these rules have no VB6 answer. They are what the
compiler does.

- A `LongLong` is wider than a `Long`. With another whole number the result is
  a `LongLong`. With a `Single` or a `Double` the result is a `Double`.
- `\` and `Mod` with a `LongLong` and a value with a fraction work in
  `LongLong`.
- A pattern of more than 32 bits after `&H` or `&O` is a `LongLong`:
  `&H100000000` is 4294967296. `&&` after the digits makes a `LongLong` of any
  pattern. A pattern of more than 64 bits is refused (0/11/20).
- In a text that is given to a number, a pattern of more than 32 bits is a
  `LongLong` too. A `LongLong`, a `Single` and a `Double` take it. A smaller
  whole-number variable gives error 6.
- `Hex` and `Oct` write a negative `LongLong` with all its 64 bits.
- The lowest `LongLong` `Mod -1` is 0, without an error. The lowest `LongLong`
  `\ -1` is error 6. (`compiler/src/NativeValues.bas`, `CheckedDivision`;
  `ConstantValues.TryBinary`; tested by `bootstrap/tests/integer-operations`.)

Recorded in `compiler/tests/number-kinds/README.md`,
`compiler/tests/text-number/README.md` and
`compiler/tests/conversion-functions/README.md`.

## Other differences in what the compiler does today

These are not language rules. Each is what the compiler does today, and each
is to be brought in line with VB6 and sections 3.10 and 3.11 of
`language-spec.md`, except two: the nearest `Double` (VB6's answer there is a
defect) and `Mod` of -1 by a power of two (VB6's P-code gives -1 too; only its
native code differs). VB6's measured answers are in
`../compiler/vb6-measurements/` (`EXPRESSIONS.md`, `NUMBERS.md`). Each line is
checked by the gate named in it, which encodes today's behaviour.

| Difference | Gate |
|---|---|
| A result that cannot exist is refused when the program is built (0/11/25): `1 / 0`, `i \ 0`, a whole number outside a `LongLong`, a `Double` that is too large. VB6 builds the program and raises error 6 or 11 when the statement runs. | `compiler/tests/number-kinds` |
| A `Boolean` in `+`, `-`, `*`, `\`, `Mod` and after the minus sign is worked on as a `Long`. This follows from section 3.11. VB6 gives an `Integer` with the same value. | `compiler/tests/number-kinds` |
| `Mod` of -1 by a power of two gives -1 for a variable too. VB6 gives 1 or 255 for an `Integer` variable. | `compiler/tests/number-kinds` |
| `And`, `Or`, `Xor`, `Eqv`, `Imp` and `Not` on a number with a fraction that is written in the program and is too large for a `Long` make a `LongLong` of it. For a variable it is error 6, as in VB6. | `compiler/tests/number-kinds` |
| A text beside a number is read when the statement runs. `Const Ten = "5" + 5` is therefore refused (0/11/24). | `compiler/tests/number-kinds` |
| `&` and an octal digit directly after a name, a number, a text or a closing bracket is not an octal number. | `compiler/tests/number-kinds` |
| A text is always read as the nearest `Double`. VB6 does not always give the nearest one for a text with more than some 17 digits. | `compiler/tests/text-number` |
| A character with the code zero inside a text is an ordinary character, so the text is not a number (error 13). In VB6 it ends the text. | `compiler/tests/text-number` |
| `Const` with a text for a number, and a text in `#If`, are read in one fixed form with a full stop, whatever the regional settings are. | `compiler/tests/text-number` |
| `Hex`, `Oct` and `Str` give error 94 for `Null`. VB6 gives `Null`. | `compiler/tests/conversion-functions` |
| `Val("1e99999999999")` is error 6. VB6 gives 0. A zero with a large exponent (`0e99999`) is 0 for every function. VB6 gives error 6 for a whole number. | `compiler/tests/conversion-functions` |

A `Single` or a `Double` never holds an infinity or a value that is not a
number. An operation that would give one is an error. If such a value becomes
text, that is error 6 (`compiler/tests/number-text`). The text `Infinity` is
not a number: error 13 (`compiler/tests/text-number`). The record of `Single`
and `Double` is `compiler/FLOATING-POINT.md`.

## Not built yet

| Missing | Recorded in |
|---|---|
| `Currency`, `Date` and `Decimal` are not values yet. | `compiler/Roadmap.md`, "VB6 values" |
| The currency sign of the regional settings is not passed over in a text given to a number (error 13). | `compiler/tests/text-number` |
| `Format` does not exist. | `compiler/tests/number-text` |
| `CCur`, `CDate`, `CDec`, `CVDate`, `CVErr` and `Error` do not exist. `CLngPtr` waits for `LongPtr`. | `compiler/tests/conversion-functions` |

## Error numbers

The numbers are VB6's: 5 invalid procedure call, 6 overflow, 7 out of memory,
9 subscript out of range, 11 division by zero, 13 type mismatch, 94 invalid
use of `Null`. The library holds 5, 7 and 9 as constants in
`std-lib/src/portable/ErrorNumbers.bas`. Error 94 is raised by code the
compiler emits (`compiler/src/NativeText.bas`, `InvalidUseOfNull`).

What happens to a statement when a conversion or a calculation fails is in
`language-spec.md` section 3.4.

## Where the conversions are built

| Conversion | Code | Gate |
|---|---|---|
| The kind of a number and of a result | `compiler/src/ConstantValues.bas`, `compiler/src/ExpressionBinder.bas` | `compiler/tests/number-kinds` |
| A `Single` or a `Double` as text | `BinaryFloatText` and `Text.ShownFloating` in UBECore | `compiler/tests/number-text` |
| A text as a number | `InvariantNumbers`, `Text.ToFloating`, `Text.ToInteger` and `Text.ToBoolean` in UBECore | `compiler/tests/text-number` |
| `CLng`, `CStr`, `Val`, `Hex` and the other conversion functions | `Conversion.bas` in UBECore | `compiler/tests/conversion-functions` |
| `Empty` and `Null` given to a fixed kind, and error 94 | `compiler/src/NativeText.bas` (`FromVariant`, `ValuelessValue`) | `compiler/tests/variant-values` |
| Operators on a `Variant` | `VariantOperators` in UBECore | `compiler/tests/variant-operators` |
| `IsEmpty`, `IsNull`, `IsMissing`, `VarType` | `VariantValues` in UBECore | `compiler/tests/variant-values` |
