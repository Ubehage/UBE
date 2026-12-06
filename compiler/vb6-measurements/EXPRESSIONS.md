# VB6 measurements: expressions, operators and build-time errors

> **The earlier compiler is removed.** "UBE today" and "what UBE does today" below describe the earlier compiler, removed in commit 76066fc on 2026-12-06; its paths (`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`, `bootstrap/`, `runtime/`, `std-lib/src/`) name files in the Git tag `old-compiler-final`. The VB6 results stand; they become probes of the VB6 comparison suite (`../../project-docs/Target-Design.md` 9.2, step S1).

This file records what real VB6 does for the items E1, E2, E6, E7, E8, E10,
E11, E12 and R3 of the list of invented behaviour found on 2026-12-05. It is
the specification the new compiler is to be built and tested against.

Each item has four parts:

- **VB6**: the probe and its results.
- **UBE today**: what the compiler does, and where.
- **UBE must**: VB6's behaviour, or the owner's rule where it differs. The
  owner's rules are in `../../lang-doc/language-spec.md`.
- **ID**: the item in the findings list.

## How the measurements were made

- Date: 2026-12-05. VB6 at `C:\Program Files (x86)\Microsoft Visual Studio\VB98`,
  built with `VB6.EXE /make`.
- Every run-time probe was built twice: native code (`CompilationType=0`) and
  P-code (`CompilationType=-1`). **Native code and P-code gave the same results
  in every probe in this file.** Build refusals were checked in native code
  only.
- The machine uses a comma as the decimal sign. So VB6 prints `0,5` for one
  half, and reads `"1,5"` as one and a half.
- UBE: `%TEMP%\ube fail wording 021419\compiler\UBE.exe`, optimization 0. A UBE
  build stops at its first refusal, so each case was built as its own program.
- A UBE refusal is shown as `operation/code/reason` with the line and column,
  as the compiler prints it.
- Probe files: `%TEMP%\verify-expr-E\`. Sources are in `src\`, builds and
  outputs in `out\<name>-<native|pcode|ube>\`. The folder is temporary;
  everything needed is copied below.

The probes write each result with this helper. `VarType` 2 is `Integer`, 3 is
`Long`, 5 is `Double`, 8 is `String`, 11 is `Boolean`, 0 is `Empty`.

```vb
Dim Trace As String

Private Function F(ByVal N As Long) As Long
    Trace = Trace & "F" & N
    F = N
End Function

Private Sub Show(ByVal Label As String, ByVal V As Variant)
    Print #1, Label & " => vt=" & VarType(V) & "|" & V & " err=" & Err.Number & " trace=" & Trace
    Err.Clear
    Trace = ""
End Sub
```

## Summary: where VB6 refuses at build time, and where it waits for run time

VB6 refuses a wrong constant value **only in a declaration**: a `Const`, the
default value of an `Optional` parameter, and the value of an `Enum` member.
In every other statement, the same expression builds, and the error comes when
the statement runs.

| Expression | `Const` | `Optional` default | `Enum` value | Statement (native = P-code) |
|---|---|---|---|---|
| `40000` to `Integer` | build: Overflow | build: Overflow | - | run: error 6 |
| `-1` to `Byte` | build: Overflow | build: Overflow | - | run: error 6 |
| `30000 + 30000` to `Integer` | build: Overflow | build: Overflow | - | run: error 6 |
| `30000 + 30000` to `Long` or untyped | build: Overflow | build: Overflow | build: Overflow | run: error 6 |
| `1E+300` to `Integer` | build: Overflow | - | - | run: error 6 |
| `3000000000#` as a member value | - | - | build: Overflow | - |
| `0 ^ -1` | build: Invalid procedure call or argument | same | same | run: error 5 |
| `(-8) ^ (1 / 3)` | build: Invalid procedure call or argument | - | same | run: error 5 |
| `1E+308 * 10` | build: Overflow | build: Overflow | build: Overflow | run: error 6 |
| `0 / 0` | build: Overflow | build: Overflow | build: Overflow | run: error 6 |
| `1 / 0` | build: Division by zero | - | - | run: error 11 |
| `5 \ 0` | build: Division by zero | build: Division by zero | build: Division by zero | run: error 11 |
| `5 Mod 0` | build: Division by zero | - | - | run: error 11 |
| `7 \ 3000000000#` | build: Overflow | build: Overflow | build: Overflow | run: error 6 (`l \ 3000000000#`) |
| `40000` to a `ByVal`/`ByRef` `Integer` argument | - | - | - | run: error 6 |
| `For i = 1 To 40000` (`i` an `Integer`) | - | - | - | run: error 6 |
| `For by = 3 To 0 Step -1` (`by` a `Byte`) | - | - | - | run: error 6 |
| `"abc" + 5`, `As Long = "abc"` | build: Type mismatch | - | - | - |
| `As Integer = "40000"` | build: Overflow | - | - | - |

"-" means not measured. The build message is VB6's text, for example
`Compile Error in File '...\Probe.bas', Line 1 : Overflow`.

Controls that VB6 accepts: `Const K = 2 ^ 3` is a `Double` 8;
`Optional ByVal x As Double = 2 ^ 3` is 8; `Enum` member `A = 2 ^ 3` is a
`Long` 8. So `^` is allowed in all three declarations.

**UBE must:**

- In a `Const`, an `Optional` default or an `Enum` value: refuse at build
  time, as VB6 does. Section 3.10 changes only the kind of the arithmetic:
  `30000 + 30000` is 60000 there, and the target still sets the limit
  (`As Integer = 30000 + 30000` is refused). Section 3.11 makes
  `7 \ 3000000000#` a 64-bit operation, so it is 0, not an error.
- Everywhere else: build the statement. Raise the error when it runs, with
  VB6's error number. Then follow section 3.4: the statement stores nothing
  and stops; a failed condition is False; a failed `For` line skips the loop.

## E1, R3: a value that does not fit its target, outside a declaration

### VB6

Each case is its own procedure. This is the pattern; the other cases change
only the marked line.

```vb
Private Sub C01()
    Dim i As Integer
    On Error GoTo H
    i = 7
    i = 40000                       ' the case
    Rec "C01 i=40000 no error i=" & i
    Exit Sub
H:
    Rec "C01 i=40000 err=" & Err.Number & " i=" & i
End Sub

Private Sub TakeI(ByVal x As Integer)   ' C04 calls TakeI 40000
Private Sub TakeR(x As Integer)         ' C15 calls TakeR 40000

Private Sub C06()                        ' For with an Integer counter
    Dim i As Integer, n As Long
    On Error GoTo H
    For i = 1 To 40000
        n = n + 1
        If n > 50000 Then Exit For
    Next
    ...
```

Output (`src\rt1.bas`), native and P-code identical:

```
C01 i=40000 err=6 i=7
C02 b=-1 err=6 b=7
C03 i=30000+30000 err=6 i=7
C04 TakeI 40000 err=6
C05 i=1E+300 err=6 i=7
C06 For i=1 To 40000 err=6 n=0 i=0
C07 For by=3 To 0 Step -1 err=6 n=0 by=0
C14 l=30000+30000 err=6 l=7
C15 TakeR 40000 err=6
```

All build. Each is error 6 when it runs. The target keeps its old value. In
the two `For` loops the error comes before the counter is set: the body runs
0 times and the counter is still 0.

### UBE today

All except C14 are refused when the program is built, with `0/11/10`:

- `i = 40000`, `b = -1`, `i = 30000 + 30000`, `i = 1E+300`: at the value.
- `TakeI 40000`, `TakeR 40000`: at the argument.
- `For i = 1 To 40000`: at `40000`. `For by = 3 To 0 Step -1`: at `-1`.

Source: `compiler/src/ExpressionBinder.bas`, `ConvertValue` (about line 658):
any value known at build time that cannot be converted to the target is
refused, wherever it is. `BindFor` (line 2443) uses it for the end and the
step.

C14 `l = 30000 + 30000` gives 60000 in UBE. That is the owner's rule
(section 3.10), not an error.

The documents `lang-doc/error-handling.md` ("Errors found when the program is
built") and `compiler/FLOATING-POINT.md` (line 68) state the refusal as a
general rule. No owner decision supports it outside a declaration.

### UBE must

Build all of them. When the statement runs:

- `i = 40000`, `b = -1`, `i = 1E+300`, `TakeI 40000`, `TakeR 40000`: error 6.
  Nothing is stored; the procedure is not called (section 3.4).
- `i = 30000 + 30000`: 60000 is worked out (sections 3.10 and 3.11). Storing it
  in the `Integer` fails with error 6.
- `For i = 1 To 40000` and `For by = 3 To 0 Step -1`: error 6 while the `For`
  line is worked out. The counter is not set. The loop is skipped (section
  3.4). The order of the `For` line is end, step, start (section 3.13).

**IDs:** E1, R3.

## E2, R3: an operation on constants that fails, outside a declaration

### VB6

Same pattern as E1, with a `Double`, `Long` or `Variant` target.

```
C08 d=0^-1 err=5 d=7
C09 d=(-8)^(1/3) err=5 d=7
C10 d=1E+308*10 err=6 d=1,#INF
C11 l=l\3000000000# err=6 l=7
C12 d=0/0 err=6 d=-1,#IND
C13 l=5\0 err=11 l=7
C16 d=1/0 err=11 d=1,#INF
C17 l=5 Mod 0 err=11 l=7
```

The same with variables instead of constants (`src\fl.bas`):

```vb
x = 1E+308: d = 7: d = x * 10      ' C01
x = 0: d = 7: d = x / x             ' C02
x = 0: d = 7: d = x ^ -1            ' C03
d = 7: d = 1E+308 * 10 + 0          ' C04
v = 7: v = 1E+308 * 10              ' C05, v is a Variant
```

```
C01 d=x*10 err=6 d=1,#INF
C02 d=x/x (0) err=6 d=-1,#IND
C03 d=x^-1 (0) err=5 d=7
C04 d=1E+308*10+0 err=6 d=1,#INF
C05 v=1E+308*10 err=6 v=7 vt=2
```

Native and P-code identical. All build. Errors: `0 ^ -1` and `(-8) ^ (1/3)`
5; `1E+308 * 10` 6; `0 / 0` 6; `l \ 3000000000#` 6; `5 \ 0`, `1 / 0`,
`5 Mod 0` 11.

Note: with a `Double` target, VB6 stores the infinite or undefined result
(`1,#INF`, `-1,#IND`) first and raises the error after. A `Variant` target
and the `^` errors leave the old value.

### UBE today

All refused at build with `0/11/25`. Source: `ExpressionBinder.bas`,
`BindNumericBinary` (lines 1604-1619), which calls `ConstantValues.TryBinary`
and refuses when it fails. Line 1608 refuses a constant zero divisor.

### UBE must

Build them. When the statement runs, raise VB6's error: 5 for `0 ^ -1` and
`(-8) ^ (1/3)`; 6 for `1E+308 * 10` and `0 / 0`; 11 for `5 \ 0`, `1 / 0` and
`5 Mod 0`.

Two owner rules change VB6 here:

- Section 3.4: nothing is stored. A `Double` keeps its old value; VB6's
  `1,#INF` store is not copied.
- Section 3.11: `l \ 3000000000#` works in 64 bits. With `l = 7` it gives 0,
  of kind `Long`, with no error. Error 6 comes only when a value does not fit
  64 bits.

`0 / 0` is error 6 in VB6 (`x / 0` with `x <> 0` is 11). Item N2 covers the
run-time side of that.

**IDs:** E2, R3.

## E6: text in arithmetic beside a call

### VB6

`t` is a `String` holding `"abc"`. The target `l` starts at 7.

```vb
l = t + F(1)            ' C50
l = F(1) + t            ' C51
l = t And F(1)          ' C52
l = t \ F(1)            ' C53
l = t Mod F(1)          ' C54
l = t * F(1)            ' C55
b = t < F(1)            ' C56
l = v + F(1)            ' C57, v is a Variant holding "abc"
l = CLng(t) + F(1)      ' C58
l = t - F(1) - F(2)     ' C59
l = t + 1               ' C60
l = F(1) + t + F(2)     ' C62
```

| Case | VB6 native = P-code | UBE today |
|---|---|---|
| `t + F(1)` | err=13 trace=F1 | err=13 trace= |
| `F(1) + t` | err=13 trace=F1 | err=13 trace=F1 |
| `t And F(1)` | err=13 trace= | err=13 trace= |
| `t \ F(1)` | err=13 trace= | err=13 trace= |
| `t Mod F(1)` | err=13 trace= | err=13 trace= |
| `t * F(1)` | err=13 trace=F1 | err=13 trace= |
| `t < F(1)` | err=13 trace=F1 | err=13 trace= |
| `v + F(1)` | err=13 trace=F1 | err=13 trace=F1 |
| `CLng(t) + F(1)` | err=13 trace= | err=13 trace= |
| `t - F(1) - F(2)` | err=13 trace=F1F2 | err=13 trace= |
| `t + 1` | err=13 trace= | err=13 trace= |
| `F(1) + t + F(2)` | err=13 trace=F2F1 | err=13 trace=F1 |

In every case `l` stays 7.

VB6 does `+`, `-`, `*` and `<` on text as `Double`. There it calls the
functions first (the right one first: `F2F1`) and converts the plain variable
`t` last. For `And`, `\` and `Mod` it converts `t` first and does not call
`F`. This is VB6's floating-point order (item E3), not a separate rule.

### UBE today

UBE works out the operands from left to right. It converts `t` when it reaches
it, so `F` is not called when `t` comes first. Source:
`compiler/src/NativeExpressions.bas`, `EmitBinaryExpression` (starts at line 745).

### UBE must

Section 3.13: left to right, and VB6's floating-point order is not followed.
So UBE today is right if converting an operand counts as part of working it
out. That reading also matches VB6's own order for `And`, `\` and `Mod`.
`t + F(1)` then gives error 13 with no call. `F(1) + t + F(2)` calls F1 only.
**No change is needed**, unless the owner reads 3.13 differently.

**ID:** E6.

## E7: `^` followed by a minus sign

### VB6

```vb
v = 2 ^ -1 ^ 2                          ' C01
x = 2: y = 1: z = 2: v = x ^ -y ^ z     ' C02, Doubles
v = 3 ^ -2 ^ 2                          ' C03
v = 2 ^ -2 * 3                          ' C04
v = -2 ^ 2                              ' C05
x = 2: y = 1: z = 3: v = x ^ -y ^ z ^ x ' C06, Longs
```

| Expression | VB6 native = P-code | UBE today |
|---|---|---|
| `2 ^ -1 ^ 2` | vt=5 0,5 | vt=5 0,25 |
| `x ^ -y ^ z` (2,1,2) | vt=5 0,5 | vt=5 0,25 |
| `3 ^ -2 ^ 2` | vt=5 1,23456790123457E-02 | same as VB6 |
| `2 ^ -2 * 3` | vt=5 0,75 | vt=5 0,75 |
| `-2 ^ 2` | vt=5 -4 | vt=5 -4 |
| `x ^ -y ^ z ^ x` (2,1,3) | vt=5 0,5 | vt=5 0,015625 |

The rule in VB6: a minus sign after `^` takes the whole chain of `^` to its
right. `2 ^ -1 ^ 2` is `2 ^ (-(1 ^ 2))`. `x ^ -y ^ z ^ x` is
`x ^ (-(y ^ z ^ x))`. The minus does not take `*` or `/`: `2 ^ -2 * 3` is
`(2 ^ -2) * 3`.

(`3 ^ -2 ^ 2` gives the same value either way, so it does not tell the two
rules apart.)

### UBE today

`compiler/src/SourceParser.bas`, `ParsePrimary`, lines 900-902: the sign's
operand is parsed at the rank of the `^` it follows ("A signed exponent must
not absorb the next left-associative power"). So the minus takes only `1`, and
UBE works out `(2 ^ -1) ^ 2`. `compiler/RECORDS.md` lines 150-152 state the
same wrong rule ("A signed exponent does not take the next `^` with it").

### UBE must

Do as VB6. After `^`, a sign takes everything that binds at least as tightly
as `^`, which is the rest of the `^` chain. Values: `2 ^ -1 ^ 2` = 0.5;
`x ^ -y ^ z ^ x` with 2, 1, 3 = 0.5; `2 ^ -2 * 3` = 0.75.

**ID:** E7.

## E8: operator words with no space

### VB6

`a` is a `Long` holding 5.

```vb
v = (a)Mod(2)
v = Not(a)
v = (a)And(3)
v = (a)Or(8)
v = a Mod(3)
v = (a)Xor(1)
v = (a)Eqv(a)
v = (a)Imp(0)
v = 7 Mod(a)
v = (a)And 3
If Not(a = 4) Then v = "yes" Else v = "no"
```

| Expression | VB6 native = P-code | UBE today |
|---|---|---|
| `(a)Mod(2)` | vt=3 1 | refused 8/2/2 |
| `Not(a)` | vt=3 -6 | refused 8/2/2 |
| `(a)And(3)` | vt=3 1 | refused 8/2/2 |
| `(a)Or(8)` | vt=3 13 | refused 8/2/2 |
| `a Mod(3)` | vt=3 2 | refused 8/2/2 |
| `(a)Xor(1)` | vt=3 4 | refused 8/2/2 |
| `(a)Eqv(a)` | vt=3 -1 | refused 8/2/2 |
| `(a)Imp(0)` | vt=3 -6 | refused 8/2/2 |
| `7 Mod(a)` | vt=3 2 | refused 8/2/2 |
| `(a)And 3` | vt=3 1 | refused 8/2/2 |
| `If Not(a = 4)` | vt=8 yes | refused 8/2/2 |

The same in `#If` (`src\cc.bas`):

| `#If` line | VB6 native | UBE today |
|---|---|---|
| `#If (1)And(1) Then` | true | refused 8/2/2 |
| `#If Not(0) Then` | true | refused 8/2/2 |
| `#If (5)Mod(2) = 1 Then` | true | refused 8/2/2 |

### UBE today

`SourceParser.bas`: `ParseExpression` lines 974-980 demand a space before and
after `Mod` and every operator ranked at `And` or lower. `ParsePrimary` line
905 demands a space after `Not`. `ConditionalExpressions.bas` line 237 does the
same in `#If`.

### UBE must

Accept these words with no space next to a bracket, a number or a name, as VB6
does. Values as in the table.

**ID:** E8.

## E10: text in a `Const`, an `Optional` default and an `Enum` value

### VB6

Each line is a separate program:
`Private Const K ...` and `Print #1, "value=" & K & " vt=" & VarType(K)`.

| Declaration | VB6 native | UBE today |
|---|---|---|
| `Const K = "5" + 5` | 10, vt=5 | refused 0/11/24 |
| `Const K = 5 + "5"` | 10, vt=5 | refused 0/11/24 |
| `Const K = "5" * "2"` | 10, vt=5 | refused 0/11/24 |
| `Const K = "5" - 2` | 3, vt=5 | refused 0/11/24 |
| `Const K = "&H10" + 0` | 16, vt=5 | refused 0/11/24 |
| `Const K = "1,5" + 1` | 2,5, vt=5 | refused 0/11/24 |
| `Const K = "1.5" + 1` | 16, vt=5 | refused 0/11/24 |
| `Const K As Double = "1,5"` | 1,5, vt=5 | refused 0/11/10 |
| `Const K As Double = "1.5"` | **15**, vt=5 | builds, **1.5** |
| `Const K As Long = "12"` | 12, vt=3 | 12, vt=3 |
| `Const K As Boolean = "True"` | True, vt=11 | True, vt=11 |
| `Const K = "5" + "5"` | 55, vt=8 | 55, vt=8 |
| `Const K = "abc" + 5` | build: Type mismatch | refused 0/11/24 |
| `Const K As Long = "abc"` | build: Type mismatch | refused 0/11/10 |
| `Const K As Integer = "40000"` | build: Overflow | refused 0/11/10 |
| `Optional ByVal x As Double = "1,5"` | 1,5, vt=5 | refused 0/11/10 |
| `Optional ByVal x As Long = "5" + 5` | 10, vt=3 | refused 0/11/24 |
| `Enum` member `A = "5" + 5` | 10, vt=3 | refused 0/11/24 |

VB6 reads the text with the regional settings. On this machine `,` is the
decimal sign and `.` separates thousands, so `"1.5"` is 15.

### UBE today

- Text in arithmetic is not treated as a constant. `ExpressionBinder.bas`
  `EvaluateConstant` line 1478 (`Const`) and `BindDefaultValue` line 2088
  (`Optional`) refuse it as "not constant" (reason 24).
- Text given to a typed `Const` is read by `ConstantValues.TryTextValue`
  (line 42) in a fixed format: `.` is always the decimal sign. So `"1,5"` is
  refused and `"1.5"` becomes 1.5.

### UBE must

Do as VB6: text in a declaration is converted when the program is built, with
VB6's conversion and the regional settings. The results are as in the VB6
column. Text that is not a number stays a build error (Type mismatch), and so
does a value that does not fit (Overflow). Sections 3.6 and 6
("Conversions: regional settings where VB6 uses them") support this.

Not measured: whether VB6 uses the settings of the machine that builds or of
the machine that runs. A `Const` is worked out when the program is built, so
the building machine is the likely answer. Only one machine was tested.

**ID:** E10. The `"1.5"` case (UBE 1.5, VB6 15) is not in the findings list.

## E11: `\` and `Mod` with `Currency`, `Decimal`, `Single` and `Double`

### VB6

`src\cd.bas`. Each line puts the result in a `Variant` that starts `Empty`.

| Expression | VB6 native = P-code | UBE today |
|---|---|---|
| `c \ 3`, `c` a `Currency` 10 | vt=3 3 | `Currency` not built (8/3/4) |
| `c \ 1`, `c` = 3000000000 | vt=0 err=6 | not built |
| `CDec(10) \ 3` | vt=3 3 | `CDec` not built (0/2/10) |
| `CDec(3000000000#) \ 1` | vt=0 err=6 | not built |
| `c Mod 3`, `c` = 10 | vt=3 1 | not built |
| `c Mod 7`, `c` = 3000000000 | vt=0 err=6 | not built |
| `CDec(10) Mod 3` | vt=3 1 | not built |
| `c \ 1`, `c` = 2.5 | vt=3 2 | not built |
| `CDec(2.5) \ 1` | vt=3 2 | not built |
| `l \ c`, `l` = 7, `c` = 2 | vt=3 3 | not built |
| `c \ 0`, `c` = 10 | vt=0 err=11 | not built |
| `10 \ c`, `c` = 0.4 | vt=0 err=11 | not built |
| `d \ 2`, `d` a `Double` 10.5 | vt=3 5 | vt=3 5 |
| `d \ 1`, `d` = 3.5 | vt=3 4 | vt=3 4 |
| `d \ 1`, `d` = 3000000000 | vt=0 err=6 | vt=0 err=6 |
| `d Mod 7`, `d` = 3000000000 | vt=0 err=6 | vt=0 err=6 |
| `g \ 3`, `g` a `Single` 10 | vt=3 3 | vt=3 3 |
| `i \ 3`, `i` an `Integer` 10 | vt=2 3 | vt=3 3 |

VB6 rounds each operand to a whole number, ties to even (2.5 becomes 2, 3.5
becomes 4, 10.5 becomes 10). The result is a `Long`. A value outside the
`Long` range is error 6. A divisor that rounds to 0 is error 11.

(`i \ 3` giving `Long` in UBE is item E9.)

### UBE today

`Currency` and `Decimal` do not exist yet. For `Single` and `Double` UBE does
what VB6 does today, including error 6 above the `Long` range.

`project-docs/Architecture-Decisions.md`, "Integer division with `Currency`
and `Decimal`" (lines 347-377), says the result is always a `LongLong`, for
`Single` and `Double` too. That is neither VB6 nor the owner's rule below.
Register entry B14 records only "use the proposed", with no owner words.

### UBE must

Section 3.11 (owner, 2026-12-05): round as VB6 does (ties to even), work in 64
bits, and raise error 6 only when a value or the result does not fit 64 bits.
The result has VB6's kind (`Long`) when it fits, otherwise `LongLong`. The
same holds for `And`, `Or`, `Xor`, `Eqv`, `Imp` and `Not` on these kinds.

So, against the table:

- Everything that VB6 gives as a `Long` stays the same (same value, vt=3).
- `c \ 1` with 3000000000, `CDec(3000000000#) \ 1`, `d \ 1` with 3000000000:
  3000000000, `LongLong`, no error.
- `c Mod 7` and `d Mod 7` with 3000000000: 3000000000 `Mod` 7 = 3, kind
  `Long`, no error.
- Division by a divisor that rounds to 0 stays error 11.

The `Double` cases are wrong in UBE today (error 6 where 3.11 gives a value).
`Architecture-Decisions.md` must be brought in line with 3.11; that is not
done here.

**ID:** E11.

## E12: chained comparisons and `Not` after a tighter operator

### VB6

```vb
v = 1 = 1 = 1                    ' C30
a = 1: b = 2: c = 3: v = a < b < c
a = 3: b = 2: c = 1: v = a > b > c
v = 1 + Not 0 + 1
a = 1: v = a + Not a * 2
v = 1 - Not 1 = -3
v = 2 ^ Not 1 * 2
v = 1 & Not 0 & 2
v = 3 + Not 0 Or 4
v = -Not 0 + 1
a = 1: b = 1: If a = b = True Then v = "then" Else v = "else"
a = 6: v = a * Not a = 6 And 3
a = 2: v = a = Not a < 1
```

| Expression | VB6 native = P-code | Read as | UBE today |
|---|---|---|---|
| `1 = 1 = 1` | vt=11 False | `(1 = 1) = 1` | refused 8/2/13 |
| `a < b < c` (1,2,3) | vt=11 True | `(a < b) < c` | refused 8/2/13 |
| `a > b > c` (3,2,1) | vt=11 False | `(a > b) > c` | refused 8/2/13 |
| `If a = b = True` (1,1) | then | `(a = b) = True` | refused 8/2/13 |
| `1 + Not 0 + 1` | vt=2 -1 | `1 + Not (0 + 1)` | refused 8/2/12 |
| `a + Not a * 2` (a=1) | vt=3 -2 | `a + Not (a * 2)` | refused 8/2/12 |
| `1 - Not 1 = -3` | vt=2 2 | `1 - Not (1 = -3)` | refused 8/2/12 |
| `2 ^ Not 1 * 2` | vt=5 0,125 | `2 ^ Not (1 * 2)` | refused 8/2/12 |
| `1 & Not 0 & 2` | vt=8 1-3 | `1 & Not (0 & 2)` | refused 8/2/12 |
| `3 + Not 0 Or 4` | vt=2 6 | `(3 + Not 0) Or 4` | refused 8/2/12 |
| `-Not 0 + 1` | vt=2 2 | `-(Not (0 + 1))` | refused 8/2/12 |
| `a * Not a = 6 And 3` (a=6) | vt=3 0 | `(a * Not (a = 6)) And 3` | refused 8/2/12 |
| `a = Not a < 1` (a=2) | vt=11 False | `a = Not (a < 1)` | refused 8/2/12 |

The same in `#If`:

| `#If` line | VB6 native | UBE today |
|---|---|---|
| `#If 1 = 1 = 1 Then` | false | refused 8/2/5 |
| `#If 1 < 2 < 3 Then` | true | refused 8/2/5 |
| `#If 1 + Not 0 + 1 = -1 Then` | false | refused 8/2/4 |

The rules in VB6:

- Comparisons chain from left to right. `True` is -1 in the next comparison.
- `Not` may stand after any operator. Its operand is everything to its right
  that binds more tightly than `Not`: arithmetic, `&` and the comparisons. It
  stops at `And`, `Or`, `Xor`, `Eqv` and `Imp`.

### UBE today

`SourceParser.bas`, `ParseExpression`: line 971 refuses a second comparison
(reason 13); line 962 refuses `Not` where the minimum rank is above `Not`
(reason 12). `ConditionalExpressions.bas` lines 294-295 refuse a chain in
`#If` (reason 5).

### UBE must

Do as VB6, in code and in `#If`. Values as in the tables.

**ID:** E12.

## Found here, not in the findings list

1. **E10:** `Const K As Double = "1.5"` is 1.5 in UBE and 15 in VB6 on a
   machine with a decimal comma. UBE reads `Const` text in a fixed format.
2. **E2:** with a `Double` target, VB6 stores `1,#INF` or `-1,#IND` before it
   raises error 6 or 11. A `Variant` target is not changed. UBE must store
   nothing (section 3.4).
3. **E1:** in VB6 a `For` line that fails does not set its counter; the body
   runs 0 times.
4. **E11:** `Architecture-Decisions.md` (always `LongLong`, for `Single` and
   `Double` too) disagrees with section 3.11 (VB6's `Long` when it fits).
   UBE's `Double` `\` and `Mod` give error 6 above the `Long` range, where 3.11
   gives a value.
5. **Declarations:** `7 \ 3000000000#` in a `Const`, an `Optional` default or
   an `Enum` value gives 0 in UBE; VB6 refuses it (Overflow). Section 3.11
   makes UBE's 0 correct.
6. **E8 and E12 in `#If`:** UBE refuses the same forms in `#If` lines, with
   their own reasons (8/2/2, 8/2/4, 8/2/5).

## Not measured

- Build refusals were checked in native code only, not P-code. They are
  compile errors, raised before code is generated.
- Which machine's regional settings VB6 uses for `Const` text (see E10).
- UBE's side of E11 for `Currency` and `Decimal`, which do not exist yet.
