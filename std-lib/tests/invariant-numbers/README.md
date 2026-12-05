# Reading a number in the fixed form

This gate checks two procedures of the UBECore module `InvariantNumbers`:
`TryParseInteger` and `TryParseBoolean`. They read a number from bytes in one
fixed form that does not depend on the regional settings: the decimal sign is
always a full stop.

The compiler uses them where it reads a text as a number itself, as for
`Const N As Long = "12"`. A text that becomes a number while a program runs
is read the way Visual Basic 6 reads it, with the signs of the regional
settings. Other procedures of the same module do that (`TryParseWritten…`);
they are checked by
[`../../../compiler/tests/text-number/README.md`](../../../compiler/tests/text-number/README.md),
not by this gate.

## Test

```powershell
powershell -NoProfile -File std-lib/tests/invariant-numbers/check.ps1 -CompilerExe <UBE.exe>
```

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`.

The gate builds the module and a test program, unoptimized (O0) and
optimized (O2), and runs 163 cases. The expected results do not come from the
library: the script works them out itself with whole numbers of any length
and exact rounding. The cases include:

- texts of 21 to 80 digits from a fixed random sequence;
- the limits of `Byte`, `Integer` and `Long`, with `.4`, `.5` and `.6` after
  them;
- the limits of `LongLong` alone, the highest with `.49` and `.5` after it,
  and the lowest with `.5` and `.500…001` after it;
- numbers exactly in the middle between two whole numbers, and numbers a
  little beside the middle;
- Unicode and number forms that are not valid;
- a part of a longer byte array.

For every failure the gate checks that the result variable is unchanged, and
for every success that an error recorded in `Err` before the call is still
there. At both levels it also changes one expected result on purpose and
requires that the test program then fails.

## The two procedures

```vb
TryParseInteger(Bytes, Offset, Count, Minimum, Maximum, Value)
TryParseBoolean(Bytes, Offset, Count, Value)
```

`Bytes` is a byte array that starts at index 0 and holds UTF-8 text. `Offset`
is the first byte to read and `Count` the number of bytes (not the position
of the last one). The whole text must be a number, after white space around
it is taken off.

A procedure returns `True` and stores the result in `Value`, or returns
`False` and leaves `Value` unchanged. On `True` it does not change `Err`. On
`False` it has recorded the error number in `Err`; it does not raise the
error. A caller that must pass the failure on to its own caller raises it
itself.

| Case | Error |
|---|---|
| `Offset`, `Count`, or `Minimum` above `Maximum`, is not valid | 5 |
| The bytes are not valid UTF-8, or the text is not a number in this form | 13 |
| The whole number is outside `Minimum` to `Maximum` | 6 |

## The form

- **A decimal number** may have a sign, a part after the full stop, and an
  exponent after `E` or `e`. `TryParseInteger` rounds the exact decimal value
  to the nearest whole number; a value in the middle goes to the even one.
  Then it checks the range. The text may have any number of digits. No
  `Double` is used on the way.
- **`&H` and hexadecimal digits, `&O` and octal digits**, with `H` and `O` in
  either case. A sign may stand before the `&`. The digits are a size, not a
  pattern of bits: `&HFFFFFFFF` is 4294967295 and `-&o10` is -8. The size is
  checked against the range.
- **Not accepted:** a type character after the number, white space inside
  the number, anything after the number, and the decimal or grouping signs
  of the regional settings (`1,5`).
- **`TryParseBoolean`** accepts the words `True` and `False` in any case.
  Any other text must be a number, and the result is `True` unless the
  number is exactly zero. The number is not rounded first: `0.1` is `True`,
  and so is a number with a very large negative exponent. `NaN` and
  `Infinity` are error 13.
- **White space around the number** is the Unicode property White_Space:
  U+0009 to U+000D, U+0020, U+0085, U+00A0, U+1680, U+2000 to U+200A,
  U+2028, U+2029, U+202F, U+205F and U+3000. U+FEFF is not white space.

## Compared with VB6

`runtime/tests/managed-text/probe-vb6-numbers.ps1` asks the local VB6 how it
reads such texts. Evidence `75c3c8e3-5bb2-4baa-b050-6348ea3f3058` confirmed
that VB6 passes over the same set of white space and accepts the Boolean
words in any case.

These two procedures differ from VB6 on purpose in three points, because
they read the fixed form:

- VB6 uses the decimal sign of the regional settings; they use a full stop.
- VB6 reads `&H` digits as a pattern of bits with a sign; they read a size.
- VB6 reads a very small number as a `Double`, which is zero; they test the
  exact value.

## Record

Actual second self-build UBE from rebuild `30c8f236` passed the 163-case gate
at O0 and O2, including the changed-result controls.
Evidence: `d9a14c01-fcd3-4ad6-80b4-05772dca853f`.
