# Exact floating-point tests

These gates check the UBECore modules that read, write and calculate with
`Single` and `Double` values. These modules do not use the number reading
(parsing), the number writing (formatting) or the floating-point arithmetic
of the machine that runs the compiler. The modules work on the bits of a value:
the IEEE 754 encoding of 32 bits (`Single`, called binary32) or 64 bits
(`Double`, called binary64), held in a `LongLong`.

## The gates

Each gate needs a UBE compiler:

```powershell
powershell -NoProfile -File std-lib/tests/floating-point/<script> -CompilerExe <UBE.exe>
```

| Script | Module it checks | What it checks |
|---|---|---|
| `check.ps1` | `BinaryFloat` | Reading a number from bytes. |
| `arithmetic.ps1` | `BinaryFloatMath` | `+`, `-`, `*`, `/` and comparison. |
| `formatting.ps1` | `BinaryFloatText` | Writing the shortest text that reads back as the same value. |
| `power.ps1` | `BinaryFloatPower` | Raising a `Double` to a power. |
| `integer-conversions.ps1` | `BinaryFloatValues` | Making a `LongLong` of a value. |

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`. `integer-conversions.ps1` does not
take it.

The other scripts are helpers and are not run alone as gates:
`rational-oracle.ps1` holds the exact arithmetic that `arithmetic.ps1` uses,
and `power-oracle.ps1` and `power-integer-oracle.ps1` write the expected
results for `power.ps1`.

Every gate builds its test program unoptimized (O0) and optimized (O2). The
expected results do not come from the library. Each script works them out
itself with whole numbers of any length and exact fractions (the "oracle").
Every gate also changes one expected result on purpose and requires that the
test program then fails. That shows the comparison is really made.

The procedures here return `True` or `False`. On `False` they have recorded
the error number in `Err` and have left their result variable unchanged. On
`True` they do not change `Err`: an error recorded before the call is still
there. For these recorded failures they do not raise the error themselves; a
caller that must pass the failure on does that itself. The gates check this.

There is one exception. When the work area of `BinaryFloatPower.TryPower`
cannot be allocated, `TryPower` raises the error (error 7) and does not
return `False`. `power.ps1` checks that case: it requires error 7 with the
result variable unchanged (see "A failed allocation" below).

Recorded runs of these gates are in
[`../../../compiler/FLOATING-POINT.md`](../../../compiler/FLOATING-POINT.md).

## Reading a number from bytes (`check.ps1`)

`BinaryFloat.TryParse(Bytes, Start, Count, BitWidth, Bits)` reads `Count`
bytes of UTF-8 text starting at `Start`. `BitWidth` is 32 or 64. The result
is the IEEE encoding in `Bits`; for 32 bits only the low 32 bits are used.

- Signs, the decimal point (a full stop), an exponent after `E` or `e`, and
  Unicode white space around the number are accepted as `InvariantNumbers`
  accepts them (see
  [../invariant-numbers/README.md](../invariant-numbers/README.md)).
- `NaN`, `Infinity`, `-Infinity` and other names for values that are not
  finite numbers are error 13.
- A type character after the number and the hexadecimal and octal forms are
  not accepted. A caller that reads a number written in a program must take
  the type character off first.

| Case | Result |
|---|---|
| `Start`, `Count` or `BitWidth` is not valid | Error 5 |
| The text is not a number in this form | Error 13 |
| The number is too large after rounding | Error 6 |
| The number is above the largest value but rounds to it | The largest value, as in IEEE 754 and in VB6 |
| The number is too small to hold | The nearest very small value (a subnormal) or zero, with the sign kept |

Every byte of the text is checked, also in a very large exponent and after
the number. The text may be of any length. The procedure compares the
decimal text with the exact value of each candidate. It finds the two
neighbouring values the text lies between by binary search and then makes
one exact comparison with the middle between them. A text in the middle goes
to the value whose last bit is even. The procedure uses a work area of 1100
bytes; that is enough for the decimal digits of a middle between two
`Double` values and does not limit the length of the text.

The gate has 97 texts, valid and not valid. It also covers: a part of a
longer byte array, UTF-8 that is not valid, ranges and widths that are not
valid, texts in the middle between two subnormal values, the largest values,
overflow after rounding, zero with a sign, the refused names, 1500 digits
after the decimal point, very large exponents, and 40-digit texts from a
fixed random sequence.

This gate checks only the reading of bytes. It does not check the `String`
functions built on it, how the compiler reads numbers and constants,
arithmetic, or writing.

## Arithmetic and comparison (`arithmetic.ps1`)

`BinaryFloatMath.TryBinary(LeftBits, RightBits, BitWidth, Operation, Result)`
expects both values already in the same width. `Operation` is 1 for
addition, 2 for subtraction, 3 for multiplication and 4 for division.

`BinaryFloatMath.TryCompare` gives `Order` as -1, 0 or 1 and sets
`Unordered` to `False`.

| Case | Result |
|---|---|
| An argument is not valid | Error 5 |
| Division by zero | Error 11 |
| An input that is not a finite number, or a result too large after rounding | Error 6 |

The oracle turns each input into an exact fraction, does the exact
arithmetic and rounds to the width by its own code. The gate checks 608
operations and 152 comparisons. The cases include zero with both signs,
refused inputs that are not finite, results where almost everything cancels,
subnormal values, results exactly in the middle between two values,
overflow, values far apart in size, and encodings from a fixed random
sequence.

How it is built: addition and subtraction use an exact row of bits that
covers the whole exponent range of a `Double`. Multiplication gathers an
exact product of 106 bits. Division makes 60 bits of quotient and keeps
whether the exact remainder is not zero. One shared procedure in
`BinaryFloatValues` does the only rounding and refuses a rounded result that
is not finite. The module has no state shared between calls. Raising to a
power is not part of this gate.

## Writing the shortest text (`formatting.ps1`)

`BinaryFloatText` writes, for a value, the text with the fewest digits that
reads back as the same value.

The form of the text:

- First the fewest significant digits are chosen. If several numbers with
  that many digits read back as the value, the nearest is taken; of two
  equally near, the even one.
- Then the shorter of two forms is used: plain digits, or one digit, a full
  stop, the other digits, `E` and the exponent. When both are equally long,
  plain digits are used.
- A number below 1 in plain digits has a zero before the full stop.
- The exponent form has a capital `E`, no plus sign and no leading zeros in
  the exponent.
- Other spellings are not considered, even when they would be shorter: not
  `123E3`, and not `.5`.
- Negative zero is `-0`.
- A value that is not a finite number is error 6.

| Case | Result |
|---|---|
| `Used` is negative | Error 5 |
| The byte array is too small, or does not start at index 0 | Error 9, as the procedures of `ByteText` that fill a counted buffer give |

On a failure the byte array and `Used` are unchanged.

The oracle works out, from the two neighbours of each value, the exact range
of numbers that read back as the value. For 1, 2, 3 and more digits it
works out which numbers with that many digits lie in the range. The first
count of digits with at least one such number is the fewest. It then takes
the nearest, the even one when two are equally near, and compares the whole
text byte for byte. For the largest value the upper end of the range is the
value itself, because reading refuses anything that rounds above it.

The gate has 86 cases: both widths, ordinary and subnormal values, values
at a change of exponent, the largest value, zero with a sign, refused
infinities and values that are not numbers, ordinary decimal numbers and
encodings from a fixed random sequence. Each text of a finite value is also
read back with the reader that `check.ps1` checks. The gate checks the exact
position where the text is added. It also measures the time of writing
alone, without the reading back.

How it is built: the two exact ends of the range are worked out once, and
candidate numbers are compared with them directly. The text is not read back
for each candidate.

## Raising a `Double` to a power (`power.ps1`)

`BinaryFloatPower.TryPower(BaseBits, PowerBits, Bits)` gives the correctly
rounded `Double`. Both inputs must be finite. `BinaryFloatPower.Evaluate` is
the ordinary library function: it raises the error when `TryPower` returns
`False`.

| Case | Result |
|---|---|
| Zero to the power zero | 1 |
| Zero to a negative power | Error 5 |
| A negative base with a power that has a fraction | Error 5 |
| An input that is not a finite number | Error 6 |
| A result too large | Error 6 |
| A result too small to hold | A subnormal value or zero, with its sign |

The gate takes its expected results from two oracles. Neither uses a
logarithm or an exponential function.

- `power-oracle.ps1` compares exact powers of candidate results, and of the
  middles between them, with exact powers of the base. It gives 143 cases:
  positive bases from the smallest subnormal value to the largest value,
  bases near one, whole powers with a sign, and powers with a fraction whose
  denominator is 2, 4, 8 or 16.
- `power-integer-oracle.ps1` squares again and again with bounds below and
  above. It gives 24 cases near one with the powers +/-2^52, +/-2^53 and
  +/-2^63. Each of its results is confirmed a second time with twice the
  precision.

Thirteen more cases check zero, negative bases, refused inputs that are not
finite, and very large powers. The gate also checks that `Evaluate` passes a
failure on and leaves its destination unchanged.

These tests do not try every pair of `Double` values.

Two more controls use a changed copy of the library source in the temporary
folder. Production code has no counters and no state shared between calls.

- **Refinement.** The copy counts how often the precision is raised and is
  meant to start at 56 bits after the point. The gate requires that the
  precision was raised and that all expected results still match.
  `power.ps1` makes the lower start by replacing the text
  `Dim FractionBytes As Long = 8`. That text is not in
  `BinaryFloatPower.bas` today (the start is the constant
  `InitialFractionBytes`), so that replacement does nothing. This is listed
  in `../../../compiler/Roadmap.md`.
- **A failed allocation.** The copy makes the first allocation of the work
  area fail. Unoptimized and optimized, the gate requires a failure with
  error 7 and an unchanged destination, and then a second call that succeeds
  with the exact result while `Err` still holds 7. The control does not
  depend on how much memory the machine has.

### How the power is worked out

The numbers are held as bytes (digits in base 256) with `P` bits after the
point. `P` starts at 64. Every step is done twice: once rounded down, for a
lower bound, and once rounded up, for an upper bound.

1. A positive base is written as `m * 2^k` with `1 <= m < 2`.
2. The logarithm of `m` comes from the atanh series with the argument
   `(m-1)/(m+1)`, which is at most 1/3. The same formula gives ln(2). With
   `N = ceil(P/3)` terms, what is left out is positive and less than `9^-N`,
   so at most `2^-P`. One unit is added to the upper bound for it.
3. The logarithm is multiplied by the power, which is an exact binary
   fraction.
4. A whole number `n` is taken so that `r = abs(y*ln(x)) - n*ln(2)` lies in
   `[0,1]`. If the bounds are too far apart to show that, the precision is
   raised.
5. `exp(r)` comes from its series. With `N = P/2` terms after the 1, what is
   left out is below `3/(N+1)! < 2^-P` for an even `P` of 16 or more.
6. When the product of step 3 is negative, the reciprocal is taken, again
   with a lower and an upper bound.
7. The final multiplication by a power of two is exact.

The answer is accepted only when the lower and the upper bound round to the
same `Double`. Otherwise `P` is doubled and the work is done again. If the
work area cannot be allocated, or `P` cannot be raised further, the call
fails. It never returns a guessed result.

Results that are exact binary fractions are found first, on a separate
path. The reason: bounds can never decide a result that lies exactly in the
middle between two `Double` values, so raising the precision would never
end. Such a middle has an odd significand of at most 54 bits. The procedure
reduces the denominator of the power and tests for repeated exact square
roots, which shows whether a power with a fraction can be an exact fraction
at all. Small odd powers of this kind, and powers of two, are worked out
exactly. No other result can lie exactly in a middle, so for them the bounds
decide the rounding after a limited number of rounds.

## Making a `LongLong` of a value (`integer-conversions.ps1`)

`BinaryFloatValues.TryToInteger(Bits, BitWidth, Value)` gives the nearest
whole number; a value in the middle goes to the even one. A value that is
not a finite number, or whose result is outside a `LongLong`, is error 6,
and `Value` is unchanged.

The gate has 320 cases and works out each expected result as an exact
fraction. For each width it takes values around every limit that matters (zero, the smallest
values, one half, one, 2^31, 2^63, the largest values, infinity and values
that are not numbers), with four patterns of the lower bits each, and 32
values from a fixed random sequence, all with both signs.
