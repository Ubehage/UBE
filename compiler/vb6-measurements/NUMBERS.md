# VB6 measurements: kinds of results, numbers, conversions

> **The earlier compiler is removed.** "UBE today" and "what UBE does today" below describe the earlier compiler, removed in commit 76066fc on 2026-12-06; its paths (`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`, `bootstrap/`, `runtime/`, `std-lib/src/`) name files in the Git tag `old-compiler-final`. The VB6 results stand; they become probes of the VB6 comparison suite (`../../project-docs/Target-Design.md` 9.2, step S1).

Measured on 2026-12-05 by running real VB6 programs. This file is the
specification that the new compiler is to be built and tested against.

Items from the findings list of 2026-12-05: E9, N1, N2, N3, N4, N5, N6, N7, R9.

## How it was measured

- Each probe was built with `VB6.EXE /make` twice: as native code
  (`CompilationType=0`, `OptimizationType=0`, no advanced switches) and as
  P-code (`CompilationType=-1`). Both programs were run.
- The same source was built with the UBE compiler of 2026-12-05
  (`%TEMP%\ube fail wording 021419\compiler\UBE.exe`, `--build`).
- The machine uses Danish settings: the decimal sign is a comma (`1,5`).
- The probe folder was `%TEMP%\verify-e9n` (temporary; it will not last).
  Everything a reader needs is in this file.
- Where native code and P-code differ, this file says so. Where they agree,
  the result is given once.

Each probe line has this form. `Report` writes `VarType|TypeName|value`, or
`E<number>` when an error happened, or `Null`.

```vb
Public Sub Report(ByVal Label As String, ByRef V As Variant)
    Dim T As String
    If Err.Number <> 0 Then
        T = "E" & Err.Number
    ElseIf IsNull(V) Then
        T = "1|Null|Null"
    Else
        T = VarType(V) & "|" & TypeName(V) & "|" & CStr(V)
    End If
    Print #1, Label & "|" & T
    Err.Clear
End Sub

' In each probe procedure (with On Error Resume Next):
Err.Clear: MV = Empty: MV = Sxb + Sxi: Report "S|+|Byte|Integer", MV
```

`MV` is a `Variant`. Storing a result in a `Variant` keeps its kind, so
`VarType(MV)` shows the kind VB6 gave the result.

## E9: the kind of an arithmetic result

### The operands that were tried

Every operator was tried on every pair of these 19 operands:

| Name | Typed variable | Variant holding it | Written constant |
|---|---|---|---|
| Byte | `Dim xb As Byte` = 7 | `CByte(7)` | (none in VB6) |
| Integer | `Dim xi As Integer` = 5 | `CInt(5)` | `5` |
| Long | `Dim xl As Long` = 3 | `CLng(3)` | `100000` |
| Boolean | `Dim xf As Boolean` = True | `True` | `True` |
| Single | `Dim xs As Single` = 2.5 | `CSng(2.5)` | `2.5!` |
| Double | `Dim xd As Double` = 1.25 | `CDbl(1.25)` | `1.25` |
| Empty | | `Empty` | |
| Null | | `Null` | |

Operators: `+`, `-`, `*`, `\`, `Mod`, and the minus sign before one value.
That is 1,824 cases with small values. Then the same operands with large
values (Byte 200, Integer 30000, Long 2000000000, Single 3E+38,
Double 1E+308) for `+` and `*`, and negative values on the left
(Byte 0, Integer -30000, Long -2000000000, Single -3E+38, Double -1E+308)
for `-`. That is 1,046 more cases.

### Result: the kind does not depend on the form

With small values, a typed variable, a `Variant` holding the same kind and a
written constant of the same kind always give **the same result kind**.
`Boolean` always acts as an `Integer`. So the tables below need only the
kind of each value. (Native code and P-code agree on all small-value cases.)

Row = left value, column = right value.

#### `+` and `*`

| left \ right | Byte | Integer | Long | Boolean | Single | Double | Empty | Null |
|---|---|---|---|---|---|---|---|---|
| **Byte** | Byte | Integer | Long | Integer | Single | Double | Byte | Null |
| **Integer** | Integer | Integer | Long | Integer | Single | Double | Integer | Null |
| **Long** | Long | Long | Long | Long | **Double** | Double | Long | Null |
| **Boolean** | Integer | Integer | Long | Integer | Single | Double | Integer | Null |
| **Single** | Single | Single | **Double** | Single | Single | Double | Single | Null |
| **Double** | Double | Double | Double | Double | Double | Double | Double | Null |
| **Empty** | Byte | Integer | Long | Integer | Single | Double | Integer | Null |
| **Null** | Null | Null | Null | Null | Null | Null | Null | Null |

Note: `Long` with `Single` gives `Double`. `Empty` with `Empty` gives
`Integer` 0.

#### `-`

The same as `+`, with one exception: **`Empty - Byte` is `Integer`**.
(`Byte - Empty` stays `Byte`, and `Empty + Byte` and `Empty * Byte` stay
`Byte`.)

#### `\` and `Mod`

| left \ right | Byte | Integer | Long | Boolean | Single | Double | Empty | Null |
|---|---|---|---|---|---|---|---|---|
| **Byte** | Byte | Integer | Long | Integer | Long | Long | E11 | Null |
| **Integer** | Integer | Integer | Long | Integer | Long | Long | E11 | Null |
| **Long** | Long | Long | Long | Long | Long | Long | E11 | Null |
| **Boolean** | Integer | Integer | Long | Integer | Long | Long | E11 | Null |
| **Single** | Long | Long | Long | Long | Long | Long | E11 | Null |
| **Double** | Long | Long | Long | Long | Long | Long | E11 | Null |
| **Empty** | Integer | Integer | Long | Integer | Long | Long | E11 | Null |
| **Null** | Null | Null | Null | Null | Null | Null | Null | Null |

A `Single` or `Double` value makes the result a `Long`. Dividing by `Empty`
is error 11 (division by zero).

#### The minus sign before one value

| Value | Result |
|---|---|
| Byte 7 | **Integer** -7 |
| Integer 5 | Integer -5 |
| Long 3 | Long -3 |
| Boolean True | **Integer** 1 |
| Single 2.5 | Single -2,5 |
| Double 1.25 | Double -1,25 |
| Empty | **Integer** 0 |
| Null | Null |

One difference between native code and P-code: `-V` with `V` a `Variant`
holding `Byte` 0 gives `Byte` 0 in P-code and `Integer` 0 in native code.
(`-V` with a `Variant` holding `Byte` 7 or 200 gives `Integer` in both.)

#### `Hex` shows the kind

| Expression | VB6 |
|---|---|
| `Hex(i - 2)` with `Dim i As Integer`, i = 1 | `FFFF` |
| `Hex(-i)`, i = 1 | `FFFF` |
| `Hex(b - 8)` with `Dim b As Byte`, b = 7 | `FFFF` |
| `Hex(-b)`, b = 7 | `FFF9` |
| `Hex(True + 0)` | `FFFF` |
| `Hex(-1 + 0)` | `FFFF` |

### Result: what VB6 does when the result is too large

**When no operand is a `Variant`** (typed variables and written constants
only): error 6, for every kind (P-code). Examples, all error 6:
`Byte 200 + Byte 200`, `Integer 30000 + Integer 30000`,
`Integer 30000 + 30000`, `Long + Long`, `Single 3E+38 + Single 3E+38`,
`Integer -32768 \ Integer -1`, **`Integer -32768 Mod Integer -1`**,
`Long -2147483648 Mod Integer -1`, `-(Integer -32768)`, `-(Long -2147483648)`.

Native code does not check every case. In native code these give no error:

| Expression | Native code | P-code |
|---|---|---|
| `Byte 200 * Byte 200` (typed) | `Byte` 64 | E6 |
| `-(Integer -32768)` (typed) | `Integer` -32768 | E6 |
| `-(Long -2147483648)` (typed) | `Long` -2147483648 | E6 |

P-code is the reference here: it checks, as VB6's documentation says.

A statement made only of written numbers that overflows is built by VB6 and
fails **when it runs**, with error 6: `V = 30000 + 30000`,
`V = 100000 * 100000`. Inside a `Const` it is a build error ("Overflow").

**When at least one operand is a `Variant`**, VB6 does not fail. It gives the
result the next wider kind that holds it:

| Kind VB6 would give | Too large: VB6 gives | Examples (native = P-code) |
|---|---|---|
| Byte | Integer, or Long, or Double | `V(Byte 200) + V(Byte 200)` = Integer 400; `V(Byte 200) * V(Byte 200)` = Long 40000; `Byte 0 - V(Byte 200)` = Integer -200; five Bytes of 200 multiplied = Double 320000000000 |
| Integer | Long, or Double | `Integer 30000 + V(Integer 30000)` = Long 60000; `V(Integer 200) * V(Integer 200)` = Long 40000; `V(Integer -32768) * V(Integer -1)` = Long 32768 |
| Long | **Double** | `V(Long 200000) * V(Long 200000)` = Double 40000000000; `Long 2000000000 + V(Long 2000000000)` = Double 4000000000; `V(Long -2147483648) * V(Long -1)` = Double 2147483648 |
| Single | **Double** | `V(Single 3E+38) * V(Single 3E+38)` = Double 9,00000003298653E+76; `V(Single 3E+38) + V(Single 3E+38)` = Double 6,00000001099551E+38; `Byte 200 * V(Single 3E+38)` = Double 6,00000001099551E+40 |
| Double | error 6 | `V(Double 1E+308) * V(Double 1E+308)` = E6 |

`\`, `Mod` and the minus sign with a `Variant`:

| Expression | VB6 (native = P-code) |
|---|---|
| `V(Integer -32768) \ V(Integer -1)` | Long 32768 |
| `V(Integer -32768) Mod V(Integer -1)` | Integer 0 |
| `V(Long -2147483648) \ V(Long -1)` | **E6** (no widening) |
| `V(Long -2147483648) Mod V(Long -1)` | Long 0 |
| `-V(Integer -32768)` | Long 32768 |
| `-V(Long -2147483648)` | Double 2147483648 |
| `V(Double 1E+10) \ 1` | E6 |
| `V(Double 1E+10) Mod 7` | E6 |
| `V(Single 1E+10) \ 1` | E6 |
| `V(True) + V(True)` | Integer -2 |
| `-V(True)` | Integer 1 |
| `Empty + Empty` (written) | Integer 0 |
| `-Empty` (written) | Integer 0 |
| `Empty * 1` (written) | Integer 0 |

### What UBE does today (E9)

- Every result that VB6 makes `Byte` or `Integer` is a `Long` in UBE. Out of
  2,870 cases, 562 give `Long` where VB6 gives `Integer`, and 41 give `Long`
  where VB6 gives `Byte`. The minus sign before a `Byte`, `Integer`,
  `Boolean` or `Empty` also gives `Long`.
- `Hex(i - 2)` and the other `Hex` lines above give `FFFFFFFF` (and
  `FFFFFFF9`).
- A `Single` that overflows with a `Variant` operand is error 6 (33 cases).
  VB6 gives `Double`.
- A `Long` that overflows with a `Variant` operand is a `Double`, as in VB6.
- Typed `Long + Long` and `Long * Long` that overflow are error 6 (section
  3.11 is not built in full yet).
- `Integer -32768 Mod Integer -1` gives `Long` 0.

Source:

- `compiler/src/ConstantValues.bas`, `BinaryDomain`, lines 563-565: makes
  `Byte` and `Integer` results `Long`.
- `compiler/src/ExpressionBinder.bas`, `UnaryType`, line 1754: makes the minus
  sign before `Boolean`, `Byte` and `Integer` give `Long`.
- `std-lib/src/portable/VariantOperators.bas`: `LongOrDouble` (line 294),
  `WholeResult` (line 312), `WholeQuotient` (line 338), `Opposite`
  (line 532).

### What UBE must do (E9)

1. **The kind of a result that fits** is VB6's kind, from the tables above.
   This holds for typed values, `Variant` values and constants alike
   (language-spec.md 3.11, last paragraphs; 3.10 for constants).
   So `Hex(i - 2)` is `FFFF`, `True + 0` is an `Integer`, `100 + 100` is an
   `Integer`, and `Byte + Byte` in a `Variant` is a `Byte`.
2. **Whole numbers that do not fit** (`Byte`, `Integer`, `Long`, `Boolean`,
   `Empty`, `LongLong`) are worked out in 64 bits (3.11). The result gets the
   next wider kind that holds it, in this order: `Byte`, `Integer`, `Long`,
   `LongLong`. This applies with or without a `Variant` operand.
   - `Byte 200 + Byte 200` gives `Integer` 400 where no variable sets the
     kind (VB6: error 6).
   - `V(Byte 200) * V(Byte 200)` gives `Long` 40000 (as VB6).
   - **A `Long` that overflows gives `LongLong`, not `Double`** (3.11, the
     owner on 2026-12-05). `V(Long 200000) * V(Long 200000)` gives
     `LongLong` 40000000000. `-V(Long -2147483648)` gives `LongLong`
     2147483648.
   - Only a result beyond 64 bits becomes a `Double` in a `Variant` (3.11).
     A typed whole-number result beyond 64 bits is error 6 (3.11).
   - `Integer -32768 \ Integer -1` gives `Long` 32768.
     `Integer -32768 Mod Integer -1` gives `Integer` 0.
     `V(Long -2147483648) \ V(Long -1)` gives `LongLong` 2147483648
     (VB6: error 6).
3. **`\` and `Mod` with a `Single` or `Double` value** are worked out in 64
   bits after rounding as VB6 rounds (to even). The result is `Long` when it
   fits, otherwise `LongLong` (3.11). `V(Double 1E+10) \ 1` gives `LongLong`
   10000000000 (VB6: error 6). `V(Double 1E+10) Mod 7` gives `Long` 4.
4. **`Single` that overflows**: a `Double`, with a `Variant` operand as in
   VB6, and with typed values and constants too, where VB6 gives error 6
   (language-spec 3.10, 3.11 "The same rule for every kind", 2026-12-06);
   stored into a `Single` it is error 6 at the store. The same table makes a
   `Date` a `Double`, a `Currency` a `Decimal` (then a `Double`) and a
   `Decimal` beyond 96 bits a `Double`.
5. **`Double` that overflows**: error 6, as in VB6.
6. **The minus sign** follows the table above: `Byte` gives `Integer`,
   `Boolean` gives `Integer`, `Empty` gives `Integer` 0.
   `-(Integer -32768)` gives `Long` 32768. `-(Long -2147483648)` gives
   `LongLong` 2147483648.
   Open detail: `-V` with `V` holding `Byte` 0 is `Byte` in P-code and
   `Integer` in native code. Suggested: `Integer`, the same as for every
   other `Byte` value.
7. **`Empty - Byte` is `Integer`**, while `Empty + Byte`, `Empty * Byte` and
   `Byte - Empty` are `Byte`. This is VB6 and must be kept.
8. The gates `number-kinds`, `variant-operators` and `variant-values` expect
   `Long` today and must be changed with the fix.

## N1 (and constant text): a number turned into text when the program is built

Probe (with `Dim V As Variant`):

```vb
Const KA = "a" & 1.5
V = KA
V = "a" & 1.5
V = "a" & (1 / 3)
' ... one line per row below
d = 1.5: V = "a" & d          ' d is a Double variable
```

| Expression | VB6 (native = P-code) | UBE, worked out at build time |
|---|---|---|
| `Const KA = "a" & 1.5` | `a1,5` | `a1.5` |
| `Const KB = "a" & 1E+20` | `a1E+20` | `a1E20` |
| `"a" & 1.5` | `a1,5` | `a1.5` |
| `"a" & (1 / 3)` | `a0,333333333333333` | `a0.3333333333333333` |
| `"a" & (1! / 3!)` | `a0,3333333` | `a0.33333334` |
| `"a" & (2! / 3)` | `a0,6666667` | `a0.6666667` |
| `"a" & 1E+20` | `a1E+20` | `a1E20` |
| `"a" & 1E+15` | `a1E+15` | `a1E15` |
| `"a" & 1E+16` | `a1E+16` | `a1E16` |
| `"a" & 1E-05` | `a0,00001` | `a1E-5` |
| `"a" & 0.0001` | `a0,0001` | `a1E-4` |
| `"a" & 0.1` | `a0,1` | `a0.1` |
| `"a" & -0.5` | `a-0,5` | `a-0.5` |
| `"a" & 2.5!` | `a2,5` | `a2.5` |
| `"a" & 123456789012345#` | `a123456789012345` | `a123456789012345` |
| `"a" & 1234567890123456#` | `a1,23456789012346E+15` | `a1234567890123456` |
| `"a" & (0.1 + 0.2)` | `a0,3` | `a0.30000000000000004` |
| `1.5 & ""` | `1,5` | `1.5` |
| `CStr(1.5)` | `1,5` | `1,5` |
| `Str(1.5)` | ` 1.5` | ` 1.5` |
| `"a" & d`, d = 1.5 | `a1,5` | `a1,5` |
| `"a" & d`, d = 1 / 3 | `a0,333333333333333` | `a0,333333333333333` |
| `"a" & d`, d = 1E+20 | `a1E+20` | `a1E+20` |
| `"a" & s`, s = 1! / 3! | `a0,3333333` | `a0,3333333` |

VB6 gives the same text at build time and at run time. UBE is right at run
time and wrong at build time.

UBE source: `compiler/src/ConstantText.bas`, `TryAppendScalar` (line 5), which
uses `BinaryFloatText.TryAppend` (shortest exact form with a full stop).

**UBE must** give at build time exactly the text that `CStr` gives at run
time: the regional decimal sign, at most 15 significant digits for a
`Double` and 7 for a `Single`, and VB6's exponent form (`1E+20`,
`1,23456789012346E+15`). VB6 rule 1; language-spec.md section 6 ("Conversions:
VB6's implicit conversions, including regional settings"). The simplest safe
way: do not fold a floating number into text at build time; leave it to the
run-time conversion.

## N2 and R9: `0 / 0`

Probe: `d = 0: V = d / d`, and the same for each kind.

| Expression | VB6 (native = P-code) | UBE today |
|---|---|---|
| `Double 0 / Double 0` | E6 | E11 |
| `Single 0 / Single 0` | E6 | E11 |
| `Integer 0 / Integer 0` | E6 | E11 |
| `Long 0 / Long 0` | E6 | E11 |
| `V(Double 0) / V(Double 0)` | E6 | E6 |
| `V(Integer 0) / V(Integer 0)` | E6 | E6 |
| `Empty / Empty` | E6 | E6 |
| `Double 0 / 0` (written 0) | E6 | refused at build (0/11/25) |
| `Double 1 / Double 0` | E11 | E11 |
| `-Double 1 / Double 0` | E11 | E11 |
| `Double 1 / V(Double 0)` | **E6** | E6 |
| `Double 0 \ Double 0` | E11 | E11 |
| `Double 0 Mod Double 0` | E11 | E11 |
| `Double 0 ^ -1` | E5 | E5 |
| `V = 0 / 0` (written) | E6 when it runs | refused at build (0/11/25) |
| `V = 1 / 0` (written) | E11 when it runs | refused at build (0/11/25) |
| `Const K = 0 / 0` | build error "Overflow" | refused at build |

Note the row `Double 1 / V(Double 0)`: with a `Variant` divisor, VB6 gives
error 6 even when the dividend is not 0. UBE matches this today.

UBE source: `compiler/src/NativeValues.bas`, `FloatingBinary`, lines 51-56.
It checks for a zero divisor before dividing and raises error 11.

**UBE must** (VB6 rule 1): for `/` on typed values, error 6 when both values
are 0 (the result is not a number), error 11 when only the divisor is 0.
Keep the `Variant` behaviour. A written `0 / 0` or `1 / 0` in a statement is
built, and fails when it runs (error 6 and 11); this is finding E2.

## N3: a `Variant` compared with another value

Probe: one line per comparison, both orders, `=` and `<`. The result was
stored in a `Variant`. Native code and P-code agree on every line.

Values on the left (all `Variant`): number `CInt(10)`, numeric text `"10"`,
other text `"abc"`, `Empty`, `Null`.

Values on the right: declared `String` (`"9"`, `"10"`, `"10.0"`, `"abc"`,
`""`), declared `Integer` (9, 10, 0), declared `Double` 10, written `"9"`,
`"10"`, `9`, `10`, and `Variant` (`CInt(9)`, `CInt(10)`, `"9"`, `"10"`,
`"abc"`, `""`, `Empty`, `Null`).

### Full table

`V(...)` is a `Variant`. `S"..."` is a declared `String`. `I9` is a declared
`Integer`. `D10` is a declared `Double`. `lit` is a written value. `N` =
`Null`. T = True, F = False.

**Left: `V(10)` (a `Variant` holding the number 10)**

| right | V(10) = right | right = V(10) | V(10) < right | right < V(10) |
|---|---|---|---|---|
| S"9" | F | F | T | F |
| S"10" | **T** | **T** | F | F |
| S"10.0" | F | F | T | F |
| S"abc" | F | F | T | F |
| S"" | F | F | F | T |
| I9 | F | F | F | T |
| I10 | T | T | F | F |
| I0 | F | F | F | T |
| D10 | T | T | F | F |
| lit "9" | F | F | T | F |
| lit "10" | **T** | **T** | F | F |
| lit 9 | F | F | F | T |
| lit 10 | T | T | F | F |
| V(9) | F | F | F | T |
| V(10) | T | T | F | F |
| V("9") | F | F | T | F |
| V("10") | F | F | T | F |
| V("abc") | F | F | T | F |
| V("") | F | F | T | F |
| V(Empty) | F | F | F | T |
| V(Null) | N | N | N | N |

**Left: `V("10")` (a `Variant` holding the text "10")**

| right | V("10") = right | right = V("10") | V("10") < right | right < V("10") |
|---|---|---|---|---|
| S"9" | F | F | T | F |
| S"10" | T | T | F | F |
| S"10.0" | F | F | T | F |
| S"abc" | F | F | T | F |
| S"" | F | F | F | T |
| I9 | F | F | F | T |
| I10 | **T** | **T** | F | F |
| I0 | F | F | F | T |
| D10 | **T** | **T** | F | F |
| lit "9" | F | F | T | F |
| lit "10" | T | T | F | F |
| lit 9 | F | F | F | T |
| lit 10 | **T** | **T** | F | F |
| V(9) | F | F | F | T |
| V(10) | F | F | F | T |
| V("9") | F | F | T | F |
| V("10") | T | T | F | F |
| V("abc") | F | F | T | F |
| V("") | F | F | F | T |
| V(Empty) | F | F | F | T |
| V(Null) | N | N | N | N |

**Left: `V("abc")`**

| right | V("abc") = right | right = V("abc") | V("abc") < right | right < V("abc") |
|---|---|---|---|---|
| S"9", S"10", S"10.0" | F | F | F | T |
| S"abc" | T | T | F | F |
| S"" | F | F | F | T |
| I9, I10, I0, D10 | F | F | F | T |
| lit "9", lit "10", lit 9, lit 10 | F | F | F | T |
| V(9), V(10), V("9"), V("10") | F | F | F | T |
| V("abc") | T | T | F | F |
| V(""), V(Empty) | F | F | F | T |
| V(Null) | N | N | N | N |

No line gives error 13.

**Left: `V(Empty)`**

| right | Empty = right | right = Empty | Empty < right | right < Empty |
|---|---|---|---|---|
| S"9", S"10", S"10.0", S"abc" | F | F | T | F |
| S"" | T | T | F | F |
| I9, I10, D10 | F | F | T | F |
| I0 | T | T | F | F |
| lit "9", lit "10", lit 9, lit 10 | F | F | T | F |
| V(9), V(10), V("9"), V("10"), V("abc") | F | F | T | F |
| V("") | T | T | F | F |
| V(Empty) | T | T | F | F |
| V(Null) | N | N | N | N |

**Left: `V(Null)`**: every comparison, in both orders, with every right
value, gives `Null`.

### More cases (native = P-code)

| Comparison | VB6 | UBE today |
|---|---|---|
| `V("+") = I10` | F | F |
| `V("+") < I10` | F | F |
| `I10 < V("+")` | T | T |
| `V("+") < V(10)` | F | F |
| `V(10) < V("+")` | T | T |
| `V(10) < S"+"` | **F** | T |
| `S"+" < V(10)` | **T** | F |
| `V(Double 1.5) = S"1,5"` | **T** | F |
| `V(Double 1.5) = S"1.5"` | F | F |
| `V(True) = S"True"` | F | F |
| `V(True) = S"-1"` | F | F |
| `V(True) = I-1` | T | T |
| `V(" 10") = I10` | **T** | F |
| `V(" 10") = Long 10` | **T** | F |
| `V("1,5") = D1.5` | **T** | F |
| `"10" = Byte 10` | T | T |
| `V(True) = Boolean True` | T | T |
| `V("True") = Boolean True` | F | F |
| `V("abc") = Boolean True` | F | F |
| `V("abc") < Boolean True` | F | F |
| `S"abc" = I5` (no `Variant`) | E13 | E13 |
| `S"10" < I9` (no `Variant`) | F | F |

### The rules VB6 follows

1. **`Variant` beside a declared `String` or a written text**: the `Variant`
   is turned into text (a number with the regional decimal sign) and the two
   are compared as text. `V(10) = "10"` is True; `V(10) < "9"` is True;
   `V(10) < "+"` is False. `Empty` is `""`.
   Not explained: a `Variant` holding `True` is equal to neither `"True"` nor
   `"-1"`.
2. **`Variant` holding text beside a declared number or a written number**:
   when the text is a number (spaces and the regional decimal sign allowed),
   it is turned into a number and compared as a number. `V("10") = 10` is
   True; `V(" 10") = 10` is True. When the text is not a number, there is no
   error: the number is smaller than the text. `V("abc") = 9` is False;
   `9 < V("abc")` is True. `Empty` is 0.
3. **`Variant` beside `Variant`**: a number is always smaller than a text, and
   the text is never turned into a number (`V(10) = V("10")` is False,
   `V(10) < V("10")` is True). Two texts are compared as text. `Empty` is
   `""` beside a text and 0 beside a number.
4. **`Null` on either side** gives `Null`.
5. **No `Variant`** (declared `String` and declared number): the text is
   turned into a number; text that is not a number is error 13.

### UBE today (N3)

UBE uses rule 3 for every comparison that has a `Variant`, also when the
other value has a declared type. 17 of the 420 lines in the full table
differ: every `=` cell in bold above, and the `<` cells of the same rows
(for example `V(10) < S"10"` is True in UBE, `S"" < V(10)` is False in UBE).
In "More cases", the 5 bold lines differ.

Source: `std-lib/src/portable/VariantOperators.bas`, `Compared`, lines
115-179 (the text rule is at lines 135-144).
`compiler/src/ExpressionBinder.bas`, `BindVariantOperator` (line 1673),
sends a typed value to the same rule.
The gate README `variant-operators` states the wrong rule.

**UBE must** follow rules 1 to 5 (VB6 rule 1). The compiler knows the declared
type of the other value, so it can choose rule 1, 2 or 3 when it builds the
program.

## N4: a `Double` turned into a `Single` near the largest `Single`

`mx` is the largest `Single` as a `Double`: `(2# - 2# ^ -23) * 2# ^ 127`.
The next `Single` step above `mx` would be 2^104. Half of it is 2^103.

Probe:

```vb
d = mx + 2# ^ 100
Err.Clear: s = 0: s = d: V = s: Report "N4|s=d", V
Err.Clear: V = Empty: V = CSng(d): Report "N4|CSng(d)", V
V = d
Err.Clear: V = CSng(V): Report "N4|CSng(V)", V
```

| d | P-code: `s = d`, `CSng(d)`, `CSng(V)`; native: `CSng(d)`, `CSng(V)` | Native: `s = d` | UBE (all three) |
|---|---|---|---|
| `mx` | 3,402823E+38 | 3,402823E+38 | 3,402823E+38 |
| `mx + 2^100` | 3,402823E+38 | 3,402823E+38 | **E6** |
| `mx + 2^103 - 2^75` (just below half) | 3,402823E+38 | 3,402823E+38 | **E6** |
| `mx + 2^103` (exactly half) | E6 | 1,#INF | E6 |
| `mx + 2^103 + 2^76` | E6 | 1,#INF | E6 |
| `3.4028235E+38` | 3,402823E+38 | 3,402823E+38 | **E6** |
| `3.40282356779733E+38` | 3,402823E+38 | 3,402823E+38 | **E6** |
| `3.4028236E+38` | E6 | 1,#INF | E6 |
| `-(mx + 2^100)` | -3,402823E+38 | -3,402823E+38 | **E6** |
| `-(mx + 2^103)` | E6 | -1,#INF | E6 |
| `1E-46` | 0 | 0 | 0 |
| `7E-46` | 0 | 0 | 0 |
| `2 * mx` | E6 | 1,#INF | E6 |
| `1E+39` | E6 | 1,#INF | E6 |

The rule (P-code, and `CSng` in native code): a `Double` whose size is below
2^128 - 2^103 (hex `0x47EFFFFFF0000000`, about 3.40282356779733E+38) is
rounded to the nearest `Single`. From that size up, error 6. Native code does
not check a plain assignment `s = d` and stores infinity.

UBE source: template `DoubleSingleOverflow` in `compiler/llvm/templates.json`
(compares with `0x47EFFFFFE0000000`, the largest `Single` itself), used by
`compiler/src/NativeValues.bas` line 139.

**UBE must** give error 6 only when the size is at least
`0x47EFFFFFF0000000`, and round to the nearest `Single` below that (P-code
behaviour, the same as `CSng` in both VB6 builds). The native `s = d`
infinity is a missing check in VB6 native code, not a rule.

## N5: `Val`, `CLng` and the others with large exponents, and NUL in text

### Exponents

Probe: `t` is a `String` variable; for each text:

```vb
V = Val(t): V = CDbl(t): V = CLng(t): V = CInt(t): V = CSng(t)
```

Native code and P-code agree on every line. `0` means the result was 0 with
no error.

| Text | Val | CDbl | CLng | CInt | CSng |
|---|---|---|---|---|---|
| `0e5` | 0 | 0 | 0 | 0 | 0 |
| `0e10` | 0 | 0 | **E6** | 0 | 0 |
| `0e100` | 0 | 0 | E6 | E6 | 0 |
| `0e308` | 0 | 0 | E6 | E6 | 0 |
| `0e309` | 0 | 0 | E6 | E6 | 0 |
| `0e400` | 0 | 0 | E6 | E6 | 0 |
| `0e99999` | 0 | 0 | E6 | (not run) | (not run) |
| `0e2147483648` | 0 | **E13** | E13 | E13 | E13 |
| `1e308` | 1E+308 | | | | |
| `1e309` | E6 | | | | |
| `1e400` | E6 | E6 | | | |
| `-1e400` | E6 | | | | |
| `1e-400` | 0 | 0 | | | |
| `1e99999` | E6 | E6 | E6 | E6 | E6 |
| `1e999999999` | E6 | E6 | E6 | E6 | E6 |
| `1e2147483647` | **0** | **E13** | E13 | E13 | E13 |
| `1e2147483648` | 0 | E13 | E13 | E13 | E13 |
| `1e4294967296` | 0 | E13 | E13 | E13 | E13 |
| `1e4294967297` | 0 | E13 | E13 | E13 | E13 |
| `1e99999999999` | **0** | | | | |
| `1e-99999999999` | 0 | E13 | E13 | E13 | E13 |

Also: `i = "0e99999"` with `Dim i As Integer` is E6. `d = "1e400"` with
`Dim d As Double` is E6.

What this shows:

- An exponent of 2147483647 or more: `Val` gives 0, and `CDbl`, `CLng`,
  `CInt`, `CSng` give error 13. (2147483647 is the largest `Long`.)
- `CLng` of zero with an exponent of 10 or more is error 6. `CInt` of zero
  with exponent 10 is 0, with exponent 100 is error 6. The exact limit for
  `CInt` was not measured. `CDbl`, `CSng` and `Val` give 0.

UBE today:

| Text | Val | CDbl | CLng | CInt | CSng |
|---|---|---|---|---|---|
| `0e10` and up to `0e400`, `0e99999` | 0 | 0 | 0 | 0 | 0 |
| `0e2147483648` | 0 | 0 | 0 | 0 | 0 |
| `1e99999`, `1e999999999` | E6 | E6 | E6 | E6 | E6 |
| `1e2147483647` and larger exponents, `1e99999999999` | E6 | E6 | E6 | E6 | E6 |
| `1e-99999999999` | 0 | 0 | 0 | 0 | 0 |

UBE `i = "0e99999"` gives 0.

UBE source: `std-lib/src/portable/Conversion.bas` (`CLng` line 80, `Val`
line 353) and `std-lib/src/portable/InvariantNumbers.bas`
(`TryParseFloating` line 177, `TryParseInteger` line 246).

**UBE must** give the VB6 results in the first table (VB6 rule 1). The `CInt`
limit for a zero with an exponent lies between 10 and 100 and must be
measured before it is built.

### NUL in text

Probe: `NUL = Chr$(0)`, then:

```vb
V = CLng("12" & NUL & "abc")
l = "12" & NUL & "abc"          ' Dim l As Long
```

| Expression | VB6 (native = P-code) | UBE today |
|---|---|---|
| `CLng("12" & NUL & "abc")` | Long 12 | E13 |
| `CInt("12" & NUL & "abc")` | Integer 12 | E13 |
| `CDbl("1,5" & NUL & "x")` | Double 1,5 | E13 |
| `CLng("12" & NUL)` | Long 12 | E13 |
| `CLng(NUL & "12")` | E13 | E13 |
| `CLng(NUL)` | E13 | E13 |
| `Val("12" & NUL & "3")` | Double 12 | Double 12 |
| `l = "12" & NUL & "abc"` | 12 | E13 |
| `("12" & NUL & "abc") + 1` | Double 13 | E13 |
| `IsNumeric("12" & NUL & "abc")` | True | (not measured) |

VB6 reads a text for a number only up to the first NUL. Text before the NUL
that is a number gives that number. Nothing before the NUL is error 13.

How the UBE side was measured: UBE refuses `Chr$(0)` and `Chr(k)` at build
(0/2/10; there is no `Chr` in the library yet). So UBE read lines with real
NUL bytes from a file with `Line Input #`. (VB6's own `Line Input #` drops NUL
bytes, so the VB6 side was measured with `Chr$(0)` only.)

**UBE must** stop reading a number at the first NUL in every conversion from
text: `CLng`, `CInt`, `CDbl`, `CSng`, the other `C...` functions, and the
implicit conversion in assignments and arithmetic (VB6 rule 1).

## N6: `And`, `Or`, `Xor`, `Not`, `Mod`, `\` on a large written number

A written whole number too large for a `Long` is a `Double` in VB6:
`VarType(3000000000)` = 5, `VarType(2147483648)` = 5. UBE agrees.

Each case below was a separate program (so a build error shows):

```vb
Dim V As Variant
On Error Resume Next
V = 3000000000 And 1
```

| Statement | VB6 (native = P-code) | UBE today |
|---|---|---|
| `V = 3000000000 And 1` | E6 when it runs | LongLong 0 |
| `V = 2147483648 Or 0` | E6 when it runs | LongLong 2147483648 |
| `V = Not 3000000000` | E6 when it runs | LongLong -3000000001 |
| `V = 3000000000 Mod 7` | E6 when it runs | LongLong 4 |
| `V = 3000000000 \ 7` | E6 when it runs | LongLong 428571428 |
| `V = 3000000000 Xor 1` | E6 when it runs | LongLong 3000000001 |
| `V = (3000000000 And 1) = 0` | E6 when it runs | Boolean True |
| `Const K = 3000000000 And 1` | build error "Overflow" | LongLong 0 |
| `Const K = Not 3000000000` | build error "Overflow" | LongLong -3000000001 |
| `Const K = 3000000000 Mod 7` | build error "Overflow" | LongLong 4 |

With a `Double` variable `d = 3000000000#` (and a `Variant` holding it):

| Expression | VB6 (native = P-code) | UBE today |
|---|---|---|
| `d And 1`, `d Or 1`, `d Xor 1`, `d Eqv 1`, `d Imp 1`, `Not d`, `d Mod 7` | E6 | E6 |
| `vd And 1`, `Not vd`, `vd Mod 7`, `vd \ 7` | E6 | E6 |

**UBE must** follow language-spec.md 3.11 (the owner on 2026-12-05): these
operators on a `Single`, `Double`, `Currency`, `Decimal` or a too-large
written number round the value as VB6 does (to even) and work in 64 bits.
Error 6 only when the value or the result does not fit 64 bits. The result
has VB6's kind (`Long`) when it fits, otherwise `LongLong`.

| Expression | UBE must give |
|---|---|
| `3000000000 And 1` | Long 0 |
| `2147483648 Or 0` | LongLong 2147483648 |
| `Not 3000000000` | LongLong -3000000001 |
| `3000000000 Mod 7` | Long 4 |
| `3000000000 \ 7` | Long 428571428 |
| `3000000000 Xor 1` | LongLong 3000000001 |
| `d And 1` (d = 3000000000#) | Long 0 |
| `Not d` | LongLong -3000000001 |
| `vd \ 7` | Long 428571428 |

So UBE today is wrong in two ways: the kind is always `LongLong` (it must be
`Long` when the result fits), and a `Double` variable gives error 6 (it must
work in 64 bits).

## N7: `Hex`, `Oct`, `Str` of `Null`

Probe: `vn = Null: V = Hex(vn)`, and so on.

| Expression | VB6 (native = P-code) | UBE today |
|---|---|---|
| `Hex(vn)` | Null | E94 |
| `Oct(vn)` | Null | E94 |
| `Str(vn)` | Null | E94 |
| `Hex(Null)` (written) | Null | E94 |
| `Hex$(vn)` | E94 | E94 |
| `Oct$(vn)` | E94 | E94 |
| `Str$(vn)` | E94 | E94 |
| `Hex(Empty)` | String `0` | String `0` |
| `Str(Empty)` | String ` 0` | String ` 0` |

UBE source: `std-lib/src/portable/Conversion.bas`, `Hex` (line 194), `Oct`
(line 203), `Str` (line 214). They return `String`, so they cannot return
`Null`.

**UBE must** return `Null` from `Hex`, `Oct` and `Str` given `Null`, and
error 94 from `Hex$`, `Oct$` and `Str$` (VB6 rule 1). Note language-spec.md 3.8:
one function serves both `Hex` and `Hex$`. `Null` is the one case where the
two differ, so the call without `$` must return a `Variant`, or the compiler
must check for `Null` when the call has no `$`.

## Found here, not in the findings list

1. **`Empty - Byte` is `Integer`** while `Empty + Byte` and `Byte - Empty` are
   `Byte` (see E9).
2. **Typed `Integer -32768 Mod Integer -1` is error 6** in VB6, and
   `Long -2147483648 Mod -1` too. With `Variant` values the result is 0.
3. **`V(Long -2147483648) \ V(Long -1)` is error 6** in VB6: `\` does not widen
   to `Double` as `*` does.
4. **A `Single` overflow with a `Variant` operand becomes `Double` in VB6.**
   UBE gives error 6.
5. **VB6 native code skips some overflow checks** (`Byte * Byte`, minus sign
   before the smallest `Integer` or `Long`, `Single = Double`). P-code checks.
6. **`Double 1 / V(Double 0)` is error 6** in VB6 (a `Variant` divisor of 0
   gives error 6, not 11).
7. **A statement made only of written numbers that overflows** (`30000 + 30000`,
   `100000 * 100000`, `0 / 0`, `1 / 0`) is built by VB6 and fails when it
   runs. language-spec.md 3.10 makes the whole-number cases valid constants; for
   `0 / 0` and `1 / 0` UBE must build the program and fail at run time
   (finding E2).
8. **The exponent table of N5** is wider than the finding: an exponent of
   2147483647 or more gives error 13 in `CDbl`, `CLng`, `CInt`, `CSng`, and `CLng`
   of zero fails from exponent 10.
9. **UBE has no `Chr`, `Chr$` or `Len`**: `Chr$(0)`, `Chr(k)` and `Len(A)` are
   refused at build (0/2/10).
10. **VB6 `Line Input #` drops NUL bytes** from the line it reads (a 6-byte line
    `12<NUL>abc` gives a text of length 5).
11. **`V(True)` compared with a declared `String`** is equal to neither
    `"True"` nor `"-1"`. Explained on 2026-12-06: see "A Boolean beside
    text" below.

## Operators on every kind (2026-12-06)

Probe: `probes/operators/kinds/` (`Main.bas`, records `vb6-native.txt` and
`vb6-pcode.txt`, 12,732 lines each), recorded with
`probes/run-probes.ps1 -Record` on the VB6 machine `UBE Build W11` (VB6
6.00.9782; Danish regional settings; the run log names the executables: native 2,215,936 bytes, P-code 1,048,576 bytes). **Native code and P-code agree on every
line.** Measured for `OperatorRules` (Target-Design 6.9). The gate
`std-lib/tests/operator-rules` compares the table's result kind and certain
error with every line of the record whose label is an operator and two kinds
(12,597 lines); the lines with a further word (overflows, divisors of 0, the
constant and text cases, the `locale:` lines) are cited by its expected rows,
not compared by machine.

Operands: typed `Boolean` True, `Byte` 7, `Integer` 5, `Long` 3, `Single`
2.5, `Double` 1.25, `Currency` 10.5, `Date` 3.25, `String` "12"; in
`Variant`s the same values plus `Decimal` 1.5, `Empty`, `Null`, `Nothing`,
`CVErr(5)`, an object without a default member and one whose default member
is the `Long` 4. Every binary operator on every pair in `Variant`s (VV), on
every typed pair (TT) and every typed value beside every `Variant` value
(TV, VT); `Not` and the minus sign on each; written constants in a few cases
(CC, TC, CT, CV, VC).

What the earlier measurements did not cover:

- **`Currency`**: `+` and `-` keep `Currency` beside every number and text
  (`Currency + Double` is the `Currency` 11.75, `Currency + Single` a
  `Currency`); `*` gives a `Double` beside `Single`, `Double` and text, a
  `Currency` beside whole numbers; `/` always gives a `Double`
  (`Currency / Currency` is the `Double` 1). Target-Design 3.6 said
  `Currency + Double` is `Double`; it is corrected. `Currency` max `* 5` and
  `+` itself are error 6, typed and in `Variant`s alike.
- **`Date`**: `+` and `-` keep the `Date` (also beside `Currency` and text),
  `Date - Date` is a `Double`, `*` and `/` give a `Double`, `\` and `Mod` a
  `Long`. A `Date` result outside the years 100 to 9999 is error 6 typed
  (`Date + 1E+10`) and a `Double` in `Variant`s (`V(Date) + V(1E+300)` is
  the `Double` 1E+300).
- **`Decimal`** (only in `Variant`s): every arithmetic operator beside any
  number, text or `Date` gives a `Decimal`, except `^` (`Double`), `\` and
  `Mod` (`Long`). Beyond 96 bits: error 6. A `Decimal` divided by 0 is error
  11, also in a `Variant`.
- **`/`**: a `Single` beside `Byte`, `Integer`, `Boolean`, `Empty` or
  `Single` gives a `Single`, otherwise a `Double`. A divisor of 0 is error 6
  when either operand is in a `Variant` (`V(1.25) / typed 0` too), 11
  between typed values; `x / Empty` is error 6. A `Single` that overflows is
  error 6 typed and a `Double` in `Variant`s (`V(3E+38!) / V(0.1!)`).
- **`\` and `Mod`** with a `Date` or text give a `Long`, as with `Currency`
  and `Decimal` (E11). One oddity, typed only: `Boolean \ String` and
  `Boolean Mod String` read the text as a `Boolean` and give a `Boolean`
  (True `\` "12" is True); in `Variant`s they give a `Long`.
- **The minus sign** keeps `Currency`, `Decimal` and `Date`; text gives a
  `Double`. **`Not`** of `Single`, `Double`, `Currency`, `Decimal`, `Date` or
  text is a `Long`; of `Empty` the `Integer` -1; of the `Byte` 7 the `Byte`
  248.
- **Logical operators**: two `Byte`s give a `Byte`, two `Boolean`s a
  `Boolean`; `Byte` with `Boolean`, `Integer` or `Empty`, and `Empty` with
  `Empty`, give an `Integer`; `Long` gives a `Long`; a value with a fraction,
  a `Date` or text gives a `Long`.
- **`Null` in logical operators** follows the value: `Null And 0` is 0,
  `Null And -1` and `Null And 5` are `Null`; `Null Or 0` is `Null`,
  `Null Or -1` is -1, `Null Or 5` is 5; `0 Imp Null` is True, `-1 Imp Null`
  `Null`, `Null Imp -1` is -1, `Null Imp 0` `Null`; `Xor` and `Eqv` give
  `Null`. The result has the other operand's kind (`Null Or V(Byte 7)` is
  the `Byte` 7).
- **`&`**: every pair of values gives text; `Null & "a"` is "a",
  `Null & Null` is `Null`.
- **`Like`** on every pair of values gives a `Boolean`; with `Null` a
  `Null`, except `V(Null) Like` a typed `Boolean`, which is error 94.
- **`Error` values, `Nothing` and objects**: `+`, `-`, `*` and `/` with an
  `Error` value are error 13, before anything else; then `Null` beside
  `Nothing` or an object gives `Null`; `Nothing` is error 13 and an object
  without a default member 438. In comparisons an object is read first
  (`Nothing` 91, no default member 438, also beside `Null` and `Error`
  values), two `Error` values compare (`CVErr(5) = CVErr(5)` is True), an
  `Error` value beside anything else is 13. For every other operator the
  left operand decides first (`CVErr(5) \ object` is 13, `object \ CVErr(5)`
  is 438). An object whose default member is a `Long` acts as that `Long`.
- **`Is`**: a `Variant` that holds no object (a number, text, `Empty`,
  `Null`, an `Error` value) beside `Is` is error 424; `Nothing Is Nothing`
  is True.
- **A `Boolean` beside a `Byte` in a comparison** is compared as a `Byte`,
  `True` as 255 (as `CByte(True)`): `True > 7` and `7 < True` are True,
  typed (`TT`) and in Variants (`VV`), while `True + 7` is the `Integer` 6.
  Read from this record on 2026-12-07 by the gate
  `compiler\tests\constant-folding`, which checks the values of these lines.

### A Boolean beside text (N3, found 11)

Same probe, procedure `TextAndBoolean`. On the VB6 machine `CStr(True)` is
"True", and so is `True & ""`. Yet:

| Comparison | Result |
|---|---|
| `V(True) = S"True"` | False |
| `V(True) = S"Sand"` | **True** |
| `V(True) = S"-1"`, `= S"1"`, `= S"Sandt"` | False |
| typed `True = S"True"`, `= S"-1"`, `= S"1"` | True |
| typed `True = S"Sand"`, `= S"abc"` | error 13 |
| `V(S"Sand") = typed True`, `V(S"-1") = typed True` | True |
| `V(S"True") = typed True` | False |
| `V(S"Sand") = V(True)` | False |

So rule 1 holds: a `Boolean` in a `Variant` beside a declared text becomes
text, but **the comparison writes it with the regional word** ("Sand",
Danish for True), while `CStr` writes "True". A text in a `Variant` beside a
declared `Boolean` (rule 2) is read as a `Boolean`, with the regional words
and numbers ("Sand", "-1" and "1" are True; "True" is not). Two typed values
(rule 5) read the text as a `Boolean` with the English words and numbers
("True", "-1", "1"; "Sand" is error 13). Two `Variant`s follow rule 3 (the
`Boolean` is a number, smaller than any text). The lines that depend on the
regional settings are marked `locale:` in the record.

### Conversions not measured before

Probe: `probes/conversions/ranges-and-errors/` (records `vb6-native.txt` and
`vb6-pcode.txt`, 93 lines each, identical), recorded the same way.

- `CByte(True)` and `Byte = True` give 255; `CInt`, `CLng`, `CSng`, `CDbl`,
  `CCur`, `CDec` and `CDate` of True give -1; no error.
- `CBool("abc")` is error 13, `CBool("1e400")` error 6, `CBool("1")` True.
- `Currency`: `CCur` of the `Double` 9E+14 fits; 1E+15, -1E+15, the `Single`
  1E+20 and the `Decimal` 9.2E+15 are error 6; the largest `Date` fits.
- `Decimal`: `CDec` of the `Double` 7E+28 and the `Single` 1E+20 fit; 1E+29
  (both) is error 6; `CSng` and `CDbl` of the largest `Decimal` fit, `CCur`
  and `CLng` of it are error 6.
- `Date`: `CDate` of 2958465 and -657434 fit, 2958466 and -657435 are error
  6, the `Integer` -32768 fits; a `Single`, `Currency` or `Double` outside
  the range is error 6, but **a `Decimal` outside the range is error 13**.
  `CLng` of the largest and smallest `Date` fit; `CInt(Date 40000)` and
  `CByte(Date 300)` are error 6.
- Rounding: `CLng` of the `Currency` 2.5 is 2, of 3.5 is 4; `CLng(CDec(2.5))`
  and `CLng(CDate(2.5))` are 2; `CByte(Currency 255.5)` is error 6.
- Objects: `Long = Nothing` and `String = Nothing` are error 91; `=` an
  object without a default member is 438, also `Variant =` it without
  `Set`; an object whose default member is 4 gives 4, "4" and True. `Set` a
  `ProbeClass` variable to a `ProbeDefault` object is error 13. `Set Object =`
  a `Variant` holding 5, text, `Null`, an `Error` value or `Empty` is error
  424.
- `Null` to `Long`, `String`, `Boolean`, `Date`, `Currency`: error 94. An
  `Error` value to `Long`, `String`, `Double`, `Boolean`: error 13 (`CLng`
  and `CStr` of it are library functions and give 5 and "Error 5"). `Empty`
  gives 0, "", False and the zero date.

### Build refusals

Recorder: `probes/operators/build-refusals/record.ps1` (record
`vb6-build.txt`, 18 one-statement programs built with `/make`).

| Statement | VB6 |
|---|---|
| `b = l Is Nothing` (`l` a `Long`), `b = 5 Is Nothing`, `b = t Is v` (`t` a `String`) | Type mismatch |
| `b = v Is Nothing` (`v` a `Variant`), `b = Empty Is Nothing` | builds |
| `Set o = 5`, `Set o = t` (`t` a `String`) | Type mismatch |
| `Set o = Empty`, `Set o = Null` | builds (error 424 when it runs) |
| `l = o`, `v = o + 1` (`o` an `Object`) | builds |
| `Const K = 3E+38! * 10!`, `/ 0.1!`, `+ 3E+38!` | Overflow |
| `Const K = 922337203685477@ * 10` | Overflow |
| `Const K = 3000000000# \ 1` | Overflow |
| `Const K = 10.5@ + 1.25`, `Const K = #1/1/2000# + 1` | builds |

UBE differs deliberately in these. Every `Single` constant that overflows,
`/` included (`Const K = 3E+38! / 0.1!`), gives a `Double` (language-spec
3.10 widens constants of `+`, `-`, `*`, `/`, `\`, `Mod` and the minus sign).
`922337203685477@ * 10` gives a `Decimal` (3.11, "The same rule for every
kind"). `3000000000# \ 1` is 3000000000 (3.11: the rounded value is carried
exactly). Only a declared kind too narrow for the value still refuses it.

## CStr of a Double and a Single, and the conversions of oleaut32 (2026-12-07)

Measured for `SoftFloat` (Target-Design 6.9), whose text must equal the
library's run-time `CStr`, `VarBstrFromR8` and `VarBstrFromR4` of the 64-bit
`oleaut32` (8.4). The probe `probes/conversions/cstr-of-floats` (run on the
VB6 machine with `run-probes.ps1 -Record`) writes the bits and `CStr` of
44,431 Doubles (decimal powers and their neighbours from 1E-330 to 1E+310,
whole numbers plus .5 near 10^14 and 10^15, edge values, random bits over
every exponent) and 19,964 Singles (edges and random bits). Its
`compare.ps1`, in 64-bit PowerShell, calls the 64-bit `oleaut32` on the same
bits, compares both with the exact decimal value worked out with
`BigInteger`, and measures the Currency, Decimal and Date conversions below.
Recorded on the VB6 machine on 2026-12-07 as native code and P-code
(`vb6-native.txt`, `vb6-pcode.txt`, 64,396 lines each); `compare.ps1` gives
the numbers below from either record.

- **The 64-bit `oleaut32`** rounds the exact value half up to 15 significant
  digits for a `Double` and 7 for a `Single` on every value measured. It
  writes the exponent form (`1E+15`, `1,5E-07`; at least two exponent digits,
  always a sign) when the unrounded value has 16 (8) or more whole digits, or
  when the plain form would need more than 15 (7) decimal places; otherwise
  the plain form. So `999999999999999.5` is `1000000000000000` (decided
  before rounding), and `0,000000000000001` is plain. Zero is `0`, -0 is `-0`;
  an infinity is `inf` or `-inf`; a NaN is `nan`, `-nan(ind)` (the default
  NaN) or `nan(snan)` (a signalling NaN).
- **VB6's own `CStr`** (the 32-bit `oleaut32`, on the x87) differs from that in
  the last digit for 162 of the 44,385 finite Doubles: it does not round the
  exact value (`1E-294` for a value whose 16th digit is 4, `1,67020047004155E-17`
  where the exact value rounds to ...156). No rounding of the exact value to
  any count of digits reproduces all of them. It writes -0 as `0`, an infinity
  as `1,#INF`, a NaN as `1,#QNAN` and the default NaN as `-1,#IND`; in
  P-code, `CStr` of a signalling NaN (`7FF0000000000001`) fails with error 6,
  where native code writes `1,#QNAN` (the only line where the two records
  differ). For Singles the two agree on every finite value.
- **Currency** (`VarCyFromR8`, 64-bit): the exact value times 10,000, rounded
  to a whole number with ties to even (0.03125 gives 312, 0.09375 gives 938);
  error 6 beyond 64 bits. It accepts a NaN (as the smallest Currency).
  `VarR8FromCy` is the whole number rounded to a `Double`, then divided by
  10,000 (300,000 random values).
- **Decimal** (64-bit): `VarR8FromDec` is not the nearest `Double` to the exact
  value in 31,428 of 200,000 random cases; `VarDecFromR8` keeps about 15
  significant digits, but differs from the exact value rounded to 15 digits
  half up in 4,090 of 200,000 cases, and from it rounded with ties to even in
  3,876. So the library's run-time `Decimal` conversions cannot
  call them and still agree with constants (Target-Design 6.9); `SoftFloat`
  defines them exactly (`std-lib/tests/soft-float/README.md`).
- **Date** (`VarDateFromR8`, 64-bit): valid from more than -657435 to less
  than 2958466 days, as VB6's `CDate` (above, "Conversions not measured
  before"). It accepts a NaN.

What `SoftFloat` does: `CStr`'s text as the 64-bit `oleaut32` writes it (the
run-time `CStr` of a UBE program uses it, 8.4), so a constant's text can
differ from VB6's in the last digit, and for infinities and NaNs, which a VB6
program makes only with its floating-point checks switched off. A negative
zero, which VB6 programs do make (`d = -d` with `d = 0`), is written `0` as
VB6 writes it, by `SoftFloat` and by the run-time `CStr` (spec 4, 8.4). A NaN
gives error 6 for `Currency` and `Date`.

The sample mixes values chosen near powers of ten and halfway cases with
random bits, so 162 in 44,385 is not a rate for Doubles in general.
