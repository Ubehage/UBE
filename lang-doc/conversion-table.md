# Conversions and arithmetic

Conversions between types and the kind of an arithmetic result are Visual
Basic 6's. The rule is in [`language-spec.md`](language-spec.md), sections 3.6
and 6. This document does not describe VB6. It lists where UBE differs.

Implementation state: not built yet. The earlier compiler, its library and its
tests were removed on 2026-12-06 (Git tag `old-compiler-final`). The new
compiler builds these rules as `../project-docs/Target-Design.md` describes
(one rule table, `OperatorRules`, and exact constants with `SoftFloat`, in
`std-lib/src/portable/`, section 6.9; conversions of native types, section
3.5); its gates are named there.

A refused program is reported with three numbers: operation, code and reason.
They are written here as, for example, 0/11/25.

## Differences defined by the language

| Difference | Defined in |
|---|---|
| A result worked out when the program is built takes the next wider kind when it does not fit the kind VB6 gives it (`+`, `-`, `*`, `/`, `\`, `Mod`, the minus sign): `30000 + 30000` is the `Long` 60000; a whole number beyond `LongLong` is a `Double`, and so is a `Single` too large for a `Single` (`3E+38! / 0.1!`); intermediates are exact in 128 bits. | `language-spec.md` section 3.10 |
| Every arithmetic result too large for its kind takes the larger kind instead of failing: `Single` and `Date` become `Double`, `Currency` becomes `Decimal` while it fits 96 bits and then `Double`, `Decimal` beyond 96 bits becomes `Double`; between typed values the calculation goes on in the larger kind and only the store into a narrower declared kind fails. Only a `Double` beyond the largest `Double` (`^` included), the logical operators beyond 128 bits and typed whole intermediates beyond 128 bits are error 6. | `language-spec.md` section 3.11, "The same rule for every kind" |
| Whole-number arithmetic works in 64 bits and never fails there; a result keeps VB6's kind when it fits, else the next wider kind. Between typed values an intermediate beyond 64 bits goes on exactly in 128 bits (error 6 only beyond 128 bits); beside a `Variant` it becomes a `Double`; only the store into a narrower variable fails. `\`, `Mod` and the logical operators round values with a fraction into 128 bits; beyond 128 bits `\` and `Mod` work on the floating-point value and only the logical operators fail. | `language-spec.md` section 3.11; VB6's kinds in `../compiler/vb6-measurements/NUMBERS.md` |
| `LongLong` exists. | `language-spec.md` section 3.3 |

## What follows for `LongLong`

VB6 has no `LongLong`, so these rules have no VB6 answer.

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
  `\ -1` is 9223372036854775808: between typed values the calculation goes on
  in 128 bits and storing it in a `LongLong` is error 6; in a `Variant` it is
  the `Double` 9223372036854775808 (`language-spec.md` 3.11).

## Differences in the earlier compiler

These were not language rules. Each is what the earlier compiler did, and each
was to be brought in line with VB6 and sections 3.10 and 3.11 of
`language-spec.md`, except two: the nearest `Double` (VB6's answer there is a
defect) and `Mod` of -1 by a power of two (VB6's P-code gives -1 too; only its
native code differs). VB6's measured answers are in
`../compiler/vb6-measurements/` (`EXPRESSIONS.md`, `NUMBERS.md`).

| Difference |
|---|
| A result that cannot exist is refused when the program is built (0/11/25): `1 / 0`, `i \ 0`, a whole number outside a `LongLong`, a `Double` that is too large. VB6 builds the program and raises error 6 or 11 when the statement runs. |
| A `Boolean` in `+`, `-`, `*`, `\`, `Mod` and after the minus sign is worked on as a `Long`. This follows from section 3.11. VB6 gives an `Integer` with the same value. |
| `Mod` of -1 by a power of two gives -1 for a variable too. VB6 gives 1 or 255 for an `Integer` variable. |
| `And`, `Or`, `Xor`, `Eqv`, `Imp` and `Not` on a number with a fraction that is written in the program and is too large for a `Long` make a `LongLong` of it. For a variable it is error 6, as in VB6. |
| A text beside a number is read when the statement runs. `Const Ten = "5" + 5` is therefore refused (0/11/24). |
| `&` and an octal digit directly after a name, a number, a text or a closing bracket is not an octal number. |
| A text is always read as the nearest `Double`. VB6 does not always give the nearest one for a text with more than some 17 digits. |
| A character with the code zero inside a text is an ordinary character, so the text is not a number (error 13). In VB6 it ends the text. |
| `Const` with a text for a number, and a text in `#If`, are read in one fixed form with a full stop, whatever the regional settings are. |
| `Hex`, `Oct` and `Str` give error 94 for `Null`. VB6 gives `Null`. |
| `Val("1e99999999999")` is error 6. VB6 gives 0. A zero with a large exponent (`0e99999`) is 0 for every function. VB6 gives error 6 for a whole number. |

In the earlier compiler a `Single` or a `Double` never held an infinity or a
value that is not a number: an operation that would give one was an error; if
such a value became text, that was error 6; the text `Infinity` was not a
number (error 13).

## Error numbers

The numbers are VB6's: 5 invalid procedure call, 6 overflow, 7 out of memory,
9 subscript out of range, 11 division by zero, 13 type mismatch, 94 invalid
use of `Null`.

What happens to a statement when a conversion or a calculation fails is in
`language-spec.md` section 3.4.
