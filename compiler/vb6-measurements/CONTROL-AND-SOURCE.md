# VB6 measurements: control flow, source text and names

> **The earlier compiler is removed.** "UBE today" and "what UBE does today" below describe the earlier compiler, removed in commit 76066fc on 2026-12-06; its paths (`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`, `bootstrap/`, `runtime/`, `std-lib/src/`) name files in the Git tag `old-compiler-final`. The VB6 results stand; they become probes of the VB6 comparison suite (`../../project-docs/Target-Design.md` 9.2, step S1).

This file records what real VB6 does for findings C1, C2 and S1 to S16 of the
invented-behaviour hunt of 2026-12-05. It says what UBE does today and what UBE
must do. The new compiler is to be built and tested against it.

## How it was measured

- Each probe is a small VB6 program with `Sub Main`. It writes its results to
  `results.txt`.
- VB6 builds it twice with `VB6.EXE /make`: native code (`CompilationType=0`)
  and P-code (`CompilationType=-1`). Both executables are run.
- UBE builds the same source with the compiler in
  `%TEMP%\ube fail wording 021419\compiler\UBE.exe` (Optimization 2).
- The machine uses a comma as the decimal sign. This shows in some results
  (`0,5`, `"1,5"`).
- Measured on 2026-12-05. The probe folders are under
  `%TEMP%\verify-cs-items\` (named at each item). Temp folders do not last; the
  important source and results are copied here.
- Line numbers in VB6 build messages count from the line after
  `Attribute VB_Name` and start at 0. So "Line 5" is the 7th line of the file.
- "native = P-code" means both builds gave the same output, character for
  character.

The owner's rules that apply (`lang-doc/language-spec.md`, 2026-12-05):

- 3.4: a run-time error is silent. A failed statement stores nothing. A failed
  condition counts as False. A block whose opening value fails is skipped.
- 3.13: everything is worked out from left to right, each part once. A
  `Select Case` works out its tested value once, and a `Case` line after the
  one that matched is not worked out.
- 3.14: a program's own declaration wins over `CallNew`, `SyncLock`,
  `Intrinsic`, `LongLong`, `Asm`, `IS_IN_IDE` and library names.
- 4: source files may lie outside the project folder.
- Everything else: as VB6 (rule 1 of section 2).

---

## C1. `Select Case` converts each `Case` value

Probe folders: `c1a` (VB6), `c1u` (the same tests for UBE, without `Date` and
`Currency`), `c1b`, `c1c`.

### The probe

Each test is one procedure of this shape. Only the declaration, the value and
the `Case` clause change:

```vb
Sub T01()
    Dim s As String
    s = "10"
    On Error GoTo E
    Select Case s
    Case 9 To 11
        R "T01", "match"
    Case Else
        R "T01", "else"
    End Select
    Exit Sub
E:
    R "T01", "err " & Err.Number
End Sub
```

### The rule VB6 follows

Native code and P-code give the same result for every test in the table.

1. **The tested value has a declared type T (not `Variant`).** Every `Case`
   value is converted to T first, exactly as an assignment to a variable of
   type T converts it. Then the two values are compared as T. This holds for a
   single value, for both ends of `To`, for the value after `Is`, and for a
   `Variant` used as a `Case` value.
   - Text tested: a number becomes text (`CStr`), and the comparison is a text
     comparison. `"10"` is not between `"9"` and `"11"`.
   - Whole numbers tested: a fraction is rounded to even (`Case 2.5` matches
     `2`, `Case 3.5` matches `4`).
   - A value that does not fit T is error 6 (overflow).
   - Text that is not a number is error 13 (type mismatch). Text is read with
     the regional settings: `CInt("3.6")` is `36` on this machine.
   - `Null` as a `Case` value is error 94 (invalid use of Null).
   - `Single` tested: `Case 0.1` becomes the `Single` 0.1 and matches.
   - `Currency` tested: `Case 1.99999` becomes `2` and matches `2`.
2. **The tested value is a `Variant`.** Nothing is converted. The comparison is
   the same as the operators `=`, `>=`, `<=`, `<`, `>` with that `Variant`.
   The probe `c1b` compared each case with the operator form; they agree. A
   number is less than text when both are `Variant`s (`10` is not in
   `"9" To "11"`). Text beside a number of a declared kind is read as a number
   (`"10"` is in `9 To 11`). Text that is not a number is not equal to a number
   and gives no error. `Empty` equals both `0` and `""`. `Null` matches
   nothing, also not `Case Null`, and gives no error.

### The full table

"VB6" is native and P-code (they agree). "UBE" is the compiler today.

| Test | Tested value | Value | Case | VB6 | UBE today |
|---|---|---|---|---|---|
| T01 | `s As String` | `s = "10"` | `Case 9 To 11` | else | match **differs** |
| T02 | `s As String` | `s = "10"` | `Case Is > 9` | else | match **differs** |
| T03 | `s As String` | `s = "10"` | `Case 10` | match | match |
| T04 | `s As String` | `s = "abc"` | `Case 5` | else | err 13 **differs** |
| T05 | `s As String` | `s = "True"` | `Case True` | match | match |
| T06 | `s As String` | `s = "-1"` | `Case True` | else | match **differs** |
| T07 | `s As String` | `s = "1,5"` | `Case 1.5` | match | match |
| T08 | `s As String` | `s = "1.5"` | `Case 1.5` | else | else |
| T09 | `s As String` | `s = "10"` | `Case "9" To "11"` | else | else |
| T10 | `i As Integer` | `i = 2` | `Case 2.4` | match | else **differs** |
| T11 | `i As Integer` | `i = 2` | `Case 2.5` | match | else **differs** |
| T12 | `i As Integer` | `i = 4` | `Case 3.5` | match | else **differs** |
| T13 | `i As Integer` | `i = 3` | `Case "3"` | match | match |
| T14 | `i As Integer` | `i = 4` | `Case "3.6"` | else | else |
| T15 | `i As Integer` | `i = 3` | `Case "x"` | err 13 | err 13 |
| T16 | `i As Integer` | `i = 3` | `Case 40000` | err 6 | else **differs** |
| T17 | `i As Integer` | `i = 3` | `Case 1 To 40000` | err 6 | match **differs** |
| T18 | `i As Integer` | `i = 3` | `Case Is < 40000` | err 6 | match **differs** |
| T19 | `i As Integer` | `i = 2` | `Case Is = 2.4` | match | else **differs** |
| T20 | `i As Integer` | `i = -1` | `Case True` | match | match |
| T21 | `by As Byte` | `by = 200` | `Case 300` | err 6 | else **differs** |
| T22 | `by As Byte` | `by = 200` | `Case 199.6` | match | else **differs** |
| T23 | `by As Byte` | `by = 0` | `Case -1` | err 6 | else **differs** |
| T24 | `by As Byte` | `by = 0` | `Case Is > -1` | err 6 | match **differs** |
| T25 | `l As Long` | `l = 5` | `Case "x"` | err 13 | err 13 |
| T26 | `l As Long` | `l = 5` | `Case "5"` | match | match |
| T27 | `l As Long` | `l = 5` | `Case 3000000000#` | err 6 | else **differs** |
| T28 | `l As Long` | `l = 5` | `Case 1 To 3000000000#` | err 6 | match **differs** |
| T29 | `l As Long` | `l = 5` | `Case 5.4` | match | else **differs** |
| T30 | `l As Long` | `l = 5` | `Case "abc" To 9` | err 13 | err 13 |
| T31 | `d As Double` | `d = 2.5` | `Case 2` | else | else |
| T32 | `d As Double` | `d = 10` | `Case "10"` | match | match |
| T33 | `d As Double` | `d = 10` | `Case "abc"` | err 13 | err 13 |
| T34 | `d As Double` | `d = 10` | `Case "9" To "11"` | match | match |
| T35 | `sg As Single` | `sg = 0.1` | `Case 0.1` | match | else **differs** |
| T36 | `sg As Single` | `sg = 0.1` | `Case Is = 0.1` | match | else **differs** |
| T37 | `b As Boolean` | `b = True` | `Case 1` | match | else **differs** |
| T38 | `b As Boolean` | `b = True` | `Case 5` | match | else **differs** |
| T39 | `b As Boolean` | `b = False` | `Case 0` | match | match |
| T40 | `b As Boolean` | `b = True` | `Case "True"` | match | match |
| T41 | `b As Boolean` | `b = True` | `Case "abc"` | err 13 | err 13 |
| T42 | `b As Boolean` | `b = True` | `Case -1 To 0` | match | match |
| T43 | `b As Boolean` | `b = True` | `Case Is < 0` | match | match |
| T44 | `v As Variant` | `v = "10"` | `Case 9 To 11` | match | else **differs** |
| T45 | `v As Variant` | `v = "10"` | `Case 10` | match | else **differs** |
| T46 | `v As Variant` | `v = "10"` | `Case Is > 9` | match | match |
| T47 | `v As Variant` | `v = "abc"` | `Case 5` | else | else |
| T48 | `v As Variant` | `v = 2` | `Case 2.4` | else | else |
| T49 | `v As Variant` | `v = 2` | `Case "2"` | match | else **differs** |
| T50 | `v As Variant` | `v = Empty` | `Case 0` | match | match |
| T51 | `v As Variant` | `v = Empty` | `Case ""` | match | match |
| T52 | `v As Variant` | `v = Null` | `Case Null` | else | else |
| T53 | `v As Variant` | `v = Null` | `Case 0` | else | else |
| T54 | `v As Variant` | `v = 2.4` | `Case 2` | else | else |
| T55 | `v As Variant` | `v = "10"` | `Case "9" To "11"` | else | else |
| T56 | `v As Variant` | `v = 10` | `Case "9" To "11"` | else | else |
| T57 | `v As Variant` | `v = CByte(200)` | `Case 300` | else | else |
| T58 | `l As Long, cv As Variant` | `l = 5: cv = "x"` | `Case cv` | err 13 | else **differs** |
| T59 | `l As Long, cv As Variant` | `l = 5: cv = "5"` | `Case cv` | match | else **differs** |
| T60 | `s As String, cv As Variant` | `s = "10": cv = 9` | `Case Is > cv` | else | match **differs** |
| T61 | `s As String, cv As Variant` | `s = "10": cv = 10` | `Case cv` | match | else **differs** |
| T62 | `v As Variant, cv As Variant` | `v = "10": cv = 9` | `Case Is > cv` | match | match |
| T63 | `dt As Date` | `dt = #1/1/2000#` | `Case 36526` | match | not built (type refused) |
| T64 | `dt As Date` | `dt = #1/1/2000#` | `Case 36526.5` | else | not built (type refused) |
| T65 | `c As Currency` | `c = 1.5` | `Case 1.5` | match | not built (type refused) |
| T66 | `c As Currency` | `c = 2` | `Case 1.99999` | match | not built (type refused) |
| T67 | `s As String` | `s = "2"` | `Case 1 + 1` | match | match |
| T68 | `i As Integer` | `i = 3` | `Case "3" & ""` | match | match |

Extra tests (probe `c1c`), native = P-code:

| Tested value | Case | VB6 |
|---|---|---|
| `s As String`, `"a"` | `Case Null` | err 94 |
| `i As Integer`, `0` | `Case Null` | err 94 |
| `i As Integer`, `0` | `Case Empty` | match |

UBE today gives "else" for both `Case Null` tests.

### Order of evaluation: VB6 builds disagree

Probe `c1b` and `c1c`. `TI(tag, value)` and `TS(tag, value)` add the tag to a
trace and return the value (`Integer` and `String`).

```vb
Select Case TI("t", 5)
Case TI("a", 1), TI("b", 2) To TI("c", 3), Is > TI("d", 9)
    W "order1 first"
Case TI("e", 5) To TI("f", 7)
    W "order1 second"
Case TI("g", 5)
    W "order1 third"
End Select
```

| Test | Native | P-code | UBE today |
|---|---|---|---|
| order1 (above) | `tacbdfe` | `tabcdef` | `tabcdef` |
| order2: tested `0`, `Case b To c`, `Case d To e`, `Case Else` | `tcbde` | `tbcde` | `tbcde` |
| order3: `String` tested `"m"`, `Case a To b`, `Case c, d, e` | `tbacd` | `tabcd` | `tabcd` |
| a1: tested `5`, `Case TI("a",5), TI("b",9)` | `ta` | `ta` | `ta` |
| a2: `Integer` 3, `Case 3, TS("b","x")` | err 13, trace `b` | match, trace empty | match |
| a3: `Integer` 3, `Case 3, 40000` | err 6 | match | match |
| a4: `Integer` 3, `Case 1` then `Case 3, "x"` | err 13 | match | match |
| a5: `Integer` 3, `Case "x", 3` | err 13 | err 13 | err 13 |
| a6: `Integer` 3, `Case 3, cv` with `cv = "x"` | err 13 | match | match |
| a10: `Integer` 3, `Case 3 To TS("b","x")` | err 13, trace `b` | err 13, trace `b` | err 13, trace `b` |
| a11: `Integer` 3, `Case 3, 4 To TS("b","x")` | err 13, trace `b` | match, trace empty | match |
| lazy1: `Integer` 3, `Case 3` then `Case "x"` | match | match | match |
| lazy3: `Integer` 0, `Case 1 To "x"` | err 13 | err 13 | err 13 |

What the builds do:

- Both: the tested value is worked out once, first. The `Case` lines after the
  one that matched are not worked out.
- P-code: the items of a `Case` line are worked out from left to right. It
  stops at the first item that matches. A `To` range always works out both
  ends, the lower one first, even when the value is already below the lower
  end.
- Native code: a `To` range works out the upper end first. An item that needs
  a conversion to the tested type is worked out and converted before the
  comparisons of its `Case` line, even when an earlier item matches.

### `On Error Resume Next` and `Select Case` (probe `c1b`)

```vb
i = 3
On Error Resume Next
Select Case i
Case "x"
    W "resume1 body1"
Case 3
    W "resume1 body2"
Case Else
    W "resume1 else"
End Select
W "resume1 after err=" & Err.Number
```

| Test | VB6 (native = P-code) | UBE today |
|---|---|---|
| resume1 (above) | `resume1 body1`, `resume1 after err=13` | `resume1 body2`, `resume1 after err=13` |
| resume2: `Select Case CInt("x")` | only `resume2 after err=13` | same |
| resume3: `Case 1`, `Case "x"`, `Case 3` | `resume3 bodyx`, `resume3 after err=13` | `resume3 body3`, `resume3 after err=13` |

VB6 runs the body of the `Case` whose value failed. UBE treats the failed
`Case` as not matching and tries the next one.

### UBE today

- `compiler/src/SourceParser.bas`, `CompareSelectValue` (line 2253) and
  `ParseCaseItem` (line 2266). Each `Case` item becomes an ordinary `=`, `>=`
  or `<=` operator between the tested value and the `Case` value. Nothing is
  converted to the tested type.
- `compiler/tests/select-case/README.md` lines 29-30 state the wrong rule
  ("compared ... by the rules of the ordinary comparison operators").

### What UBE must do

- Convert each `Case` value to the declared type of the tested value, as an
  assignment converts. Raise error 6, 13 or 94 as VB6 does (see the table).
  Then compare in that type. For a `Variant` tested value, use the `Variant`
  comparison (the same as the operators).
- Order (owner's choice, the P-code order; section 3.13): the tested value
  once, first. The items of a `Case` line from left to right, stopping at the
  first match. Each item is converted when it is reached, so `Case 3, "x"`
  matches `3` with no error. Both ends of a `To` range are worked out, lower
  then upper. `Case` lines after the match are not worked out. UBE already
  works out in this order.
- A failed `Case` value: section 3.4 applies (a failed condition counts as
  False). UBE's behaviour in the `On Error Resume Next` test stays. A failed
  tested value skips the block (3.4), which is also what VB6 does.

---

## C2. `For Each` locks its array

Probe folder: `c2a`.

### The probe

```vb
Sub R1()
    Dim a() As Long, x As Variant, n As Long
    Fill a                      ' ReDim a(2): a(0..2) = 1, 2, 3
    On Error Resume Next
    For Each x In a
        n = n + 1
        Err.Clear
        ReDim a(5)
        W "r1 iter " & n & " x=" & x & " redim err=" & Err.Number & " ub=" & UBound(a) & " a0=" & a(0)
    Next
    Err.Clear
    ReDim a(5)
    W "r1 after loop redim err=" & Err.Number & " ub=" & UBound(a)
End Sub
```

R2 to R9 use the same loop with another statement inside:

- R2: `ReDim Preserve a(5)`.
- R3: `Erase a`.
- R4: `Grow a`, where `Sub Grow(ByRef b() As Long)` does `ReDim b(9)`.
- R5: `GoSub Shrink`, where `Shrink:` does `ReDim a(1)`.
- R6: a fixed array `f(2)` holding 7, 8, 9, with `Erase f`.
- R7: `a = b`, where `b` was made with `ReDim b(7)`.
- R8: `ReDim a(5)` under `On Error GoTo E`.
- R9: `a(1) = 50` (a single element).

### Results

VB6, native = P-code:

```text
r1 iter 1 x=1 redim err=10 ub=2 a0=1
r1 iter 2 x=2 redim err=10 ub=2 a0=1
r1 iter 3 x=3 redim err=10 ub=2 a0=1
r1 after loop redim err=0 ub=5
r2 iter 1 x=1 preserve err=10 ub=2
r2 iter 2 x=2 preserve err=10 ub=2
r2 iter 3 x=3 preserve err=10 ub=2
r3 iter 1 x=1 erase err=10 ub=2 a1=2
r3 iter 2 x=2 erase err=10 ub=2 a1=2
r3 iter 3 x=3 erase err=10 ub=2 a1=2
r4 iter 1 x=1 byref redim err=10 ub=2
r4 iter 2 x=2 byref redim err=10 ub=2
r4 iter 3 x=3 byref redim err=10 ub=2
r5 iter 1 x=1 gosub redim err=10 ub=2
r5 iter 2 x=2 gosub redim err=10 ub=2
r5 iter 3 x=3 gosub redim err=10 ub=2
r6 iter 1 x=7 erase fixed err=10 f1=8
r6 iter 2 x=8 erase fixed err=10 f1=8
r6 iter 3 x=9 erase fixed err=10 f1=8
r7 iter 1 x=1 assign err=10 ub=2
r7 iter 2 x=2 assign err=10 ub=2
r7 iter 3 x=3 assign err=10 ub=2
r8 handler err=10 ub=2
r9 iter 1 x=1
r9 iter 2 x=50
r9 iter 3 x=3
```

UBE today:

```text
r1 iter 1 x=1 redim err=0 ub=5 a0=0
r1 iter 2 x=2 redim err=0 ub=5 a0=0
r1 iter 3 x=3 redim err=0 ub=5 a0=0
r1 after loop redim err=0 ub=5
r2 iter 1 x=1 preserve err=0 ub=5
r2 iter 2 x=2 preserve err=0 ub=5
r2 iter 3 x=3 preserve err=0 ub=5
r4 iter 1 x=1 byref redim err=0 ub=9
r4 iter 2 x=2 byref redim err=0 ub=9
r4 iter 3 x=3 byref redim err=0 ub=9
r5 iter 1 x=1 gosub redim err=0 ub=1
r5 iter 2 x=2 gosub redim err=0 ub=1
r5 iter 3 x=3 gosub redim err=0 ub=1
r6 iter 1 x=7 erase fixed err=0 f1=0
r6 iter 2 x=0 erase fixed err=0 f1=0
r6 iter 3 x=0 erase fixed err=0 f1=0
r7 iter 1 x=1 assign err=0 ub=7
r7 iter 2 x=2 assign err=0 ub=7
r7 iter 3 x=3 assign err=0 ub=7
r8 iter 1
r8 iter 2
r8 iter 3
r9 iter 1 x=1
r9 iter 2 x=50
r9 iter 3 x=3
```

The r3 lines are missing in UBE. After `Erase`, `UBound(a)` fails, so the whole
`W` statement is abandoned (section 3.4).

### What VB6 does

While a `For Each` runs over an array, that array is locked. Each of these is
error 10 ("This array is fixed or temporarily locked") and leaves the array
unchanged:

- `ReDim` and `ReDim Preserve` of the array;
- `Erase` of the array, also of a fixed array (its elements stay);
- assigning a whole array to it (`a = b`);
- the same statements reached through a `ByRef` parameter or through `GoSub`.

Changing one element is allowed, and the loop sees the new value. After the
loop the lock is gone.

### UBE today

`compiler/src/NativeControl.bas`: `TryEmitEach` (line 156) keeps the old
storage alive for the loop ("Retains the evaluated array storage", line 155),
but nothing locks the array. `TryEmitResize` (line 534) and `TryEmitErase`
(line 619) change it. The loop then goes on over the old elements, or over the
zeroed fixed array. Nothing crashes.

### What UBE must do

As VB6. Lock the array for the time of the `For Each`. `ReDim`,
`ReDim Preserve`, `Erase` and whole-array assignment of a locked array fail
with error 10 and change nothing, also through `ByRef` and `GoSub`. With
section 3.4, the failed statement is abandoned and execution goes on with the
next statement. With `On Error GoTo`, the handler is reached with 10.

---

## S1. `Dim` does nothing when it is passed again

Probe folders: `s1a` (values, arrays, records, `GoTo`), `s1b` (objects), `s1c`
(`As New`, fixed-length text), `s1d`, `s1e`, `s1f` (use before `Dim`).

### The probe (`s1a`, one part)

```vb
Sub LoopScalar()
    Dim k As Long
    For k = 1 To 3
        Dim x As Long
        Dim s As String
        Dim v As Variant
        Dim fa(2) As Long
        Dim r As Rec             ' Type Rec: A As Long, S As String
        Dim bo As Boolean
        Dim d As Double
        W "for pass " & k & " x=" & x & " s=" & s & " v=" & VarType(v) & ":" & v & " fa1=" & fa(1) & " r=" & r.A & "/" & r.S & " bo=" & bo & " d=" & d
        x = x + 1
        s = s & "a"
        v = k * 10
        fa(1) = fa(1) + 5
        r.A = r.A + 7
        r.S = r.S & "z"
        bo = True
        d = d + 0.5
    Next
End Sub
```

Other parts:

- `LoopDo`: the same in a `Do While` loop.
- `LoopDyn`: `Dim da() As Long` in the loop, then `UBound(da)`, then
  `ReDim Preserve da(k)`.
- `GoToBack`: `GoTo Again` to a label above the `Dim` lines.
- `SkippedDim`: a `Dim` inside an `If` that never runs, used after it.
- `s1b`: `Dim o As Class1` and `Dim ob As Object` in a loop and with `GoTo`.
  The first pass does `Set o = New Class1`.
- `s1c`: `Dim o As New Class1` in a loop and with `GoTo`; `Class_Initialize`
  counts in `Inits`. `GoToNew` does `Set o = Nothing` before it jumps back.
  `Dim fs As String * 3` in a loop.

### Results

VB6, native = P-code (`s1a`):

```text
for pass 1 x=0 s= v=0: fa1=0 r=0/ bo=False d=0
for pass 2 x=1 s=a v=3:10 fa1=5 r=7/z bo=True d=0,5
for pass 3 x=2 s=aa v=3:20 fa1=10 r=14/zz bo=True d=1
do pass 1 x=0 s=
do pass 2 x=1 s=c
do pass 3 x=2 s=cc
dyn pass 1 ub=-99 err=9
dyn pass 2 ub=1 err=0
dyn pass 3 ub=2 err=0
goto pass 1 x=0 s= v=0: fa1=0 r=0/
goto pass 2 x=1 s=b v=8:t1 fa1=5 r=7/y
goto pass 3 x=2 s=bb v=8:t2 fa1=10 r=14/yy
skipped dim z=5 zs=ok
```

UBE today (`s1a`):

```text
for pass 1 x=0 s= v=0: fa1=0 r=0/ bo=False d=0
for pass 2 x=0 s= v=0: fa1=0 r=0/ bo=False d=0
for pass 3 x=0 s= v=0: fa1=0 r=0/ bo=False d=0
do pass 1 x=0 s=
do pass 2 x=0 s=
do pass 3 x=0 s=
dyn pass 1 ub=-99 err=9
dyn pass 2 ub=-99 err=9
dyn pass 3 ub=-99 err=9
goto pass 1 x=0 s= v=0: fa1=0 r=0/
goto pass 2 x=0 s= v=0: fa1=0 r=0/
goto pass 3 x=0 s= v=0: fa1=0 r=0/
skipped dim z=5 zs=ok
```

Objects (`s1b`), VB6, native = P-code:

```text
obj pass 1 o nothing=True ob nothing=True
  n=1 inits=1
obj pass 2 o nothing=False ob nothing=False
  n=2 inits=1
obj pass 3 o nothing=False ob nothing=False
  n=3 inits=1
gotoobj pass 1 o nothing=True
gotoobj pass 2 o nothing=False
gotoobj pass 3 o nothing=False
```

UBE today (`s1b`, built without `Class_Initialize`, so `inits` stays 0):

```text
obj pass 1 o nothing=True ob nothing=True
  n=1 inits=0
obj pass 2 o nothing=True ob nothing=True
  n=1 inits=0
obj pass 3 o nothing=True ob nothing=True
  n=1 inits=0
gotoobj pass 1 o nothing=True
gotoobj pass 2 o nothing=True
gotoobj pass 3 o nothing=True
```

`As New` and fixed-length text (`s1c`), VB6, native = P-code:

```text
new pass 1 before use inits=0
  n=1 inits=1
new pass 2 before use inits=1
  n=2 inits=1
new pass 3 before use inits=1
  n=3 inits=1
gotonew pass 1 inits=0
  n=1 inits=1
  after Set Nothing inits=1
gotonew pass 2 inits=1
  n=1 inits=2
  after Set Nothing inits=2
gotonew pass 3 inits=2
  n=1 inits=3
  after Set Nothing inits=3
fixed pass 1 fs=[   ] asc1=0
fixed pass 2 fs=[q1 ] asc1=113
```

UBE refuses `s1c`: `As New` is not built (8/3/4 at `Dim o As New Class1`).

### Use before the `Dim` line

| Probe | Source | VB6 (native = P-code) | UBE today |
|---|---|---|---|
| `s1d` | `Option Explicit`, then in `Main`: `x = 5` then `Dim x As Long` | refused: "Variable not defined" at `x = 5` | builds, prints `x=0` |
| `s1e` | the same without `Option Explicit` | refused: "Duplicate declaration in current scope" at the `Dim` | builds, prints `x=0` |
| `s1f` | module has `Public x As Long`; `Main` does `x = 5` then `Dim x As Long` | refused: "Duplicate declaration in current scope" at the `Dim` | builds, prints `x=0 probe.x=0` |

In `s1f`, UBE stores the 5 nowhere that remains: the local is reset by the
`Dim`, and the module variable stays 0.

### What VB6 does

- A local variable is created empty once, when the procedure starts. A `Dim`
  line does nothing at run time.
- Passing a `Dim` again keeps the value, for every kind: whole numbers,
  `Boolean`, `Double`, `String`, `String * n`, `Variant` (value and kind), a
  fixed array, a dynamic array (its bounds and elements), a record, an object
  variable, `As Object`.
- `Dim o As New Class1` does not create or reset an object either. The object
  is made on first use. After `Set o = Nothing`, the next use makes a new one.
  That comes from `As New`, not from the `Dim`.
- A `Dim` inside a block that never runs still declares the variable for the
  whole procedure.
- A name may not be used before its `Dim` line. Under `Option Explicit` (always
  on in UBE, section 3.6) this is "Variable not defined".

### UBE today

- `compiler/src/NativeControl.bas`, `TryEmitAssignment` lines 429-440: a
  declaration statement calls `NativeStorage.NeutralStorage` (line 514 of
  `NativeStorage.bas`) or `NativeOwnership.TryResetFixedArray` (line 131 of
  `NativeOwnership.bas`). This empties the variable every time the `Dim` is
  passed.
- `bootstrap/DYNAMIC-STORAGE.md` lines 93-94 ("released ... when their
  declaration runs again") and the gate `runtime/tests/array-declaration`
  (a dynamic `Dim` run twice, with a worker thread) are built on the reset.
- A use before the `Dim` line is accepted.

### What UBE must do

As VB6. A local starts empty once, at procedure entry. Its `Dim` line does
nothing at run time. A use of a local before its `Dim` line is refused, as
"Variable not defined". The array-declaration gate and `DYNAMIC-STORAGE.md`
must change with it.

---

## S2. A comment that ends in ` _` continues

Probe folder: `s2a`.

```vb
x = 1 ' comment ends in continuation _
x = 2
y = 1
Rem rem comment ends in continuation _
y = 2
z = 1 ' comment ends without space_
z = 2
Print #F, "x=" & x & " y=" & y & " z=" & z
```

| Build | Result |
|---|---|
| VB6 native = P-code | `x=1 y=1 z=2` |
| UBE today | `x=2 y=2 z=2` |

- VB6: a comment (`'` or `Rem`) that ends in a space and `_` takes in the next
  line. `x = 2` and `y = 2` are part of the comments. Without the space
  (`space_`) the line does not continue.
- UBE today: `compiler/src/SourceScanner.bas`, `SkipComment` (line 249) stops
  at the end of the line.
- UBE must: continue a comment line that ends in a space and `_`, as VB6.

## S3. A comment after the continuation `_`

Probe folders: `s3a`, `s3b`.

```vb
x = 1 + _ ' comment after continuation
    2
```

| Build | `s3a` (comment after `_`) | `s3b` (only spaces after `_`) |
|---|---|---|
| VB6 native | refused: "Syntax error" | builds, `x=3` |
| VB6 P-code | refused: "Syntax error" | builds, `x=3` |
| UBE today | builds, `x=3` | builds, `x=3` |

- UBE today: `compiler/src/SourceScanner.bas`, `ContinuedLine` (line 266),
  skips a comment after `_` (lines 281-284).
  `lang-doc/language-details.md` section 1 states this as a rule. It is not
  the owner's.
- UBE must: refuse a comment after `_`, as VB6. Spaces and tabs after `_` stay
  allowed.

---

## S4. Words VB6 lets a program use as names

Probe folder: `s4` (`words.ps1`, results in `single-<context>-vb6.txt` and
`single-<context>-ube.txt`).

### The probe

The words are every keyword that `compiler/src/SyntaxTokens.bas` knows (the
`WordCode` table, 142 words). Each word is built alone, once per context. `W`
stands for the word:

| Context | Source |
|---|---|
| var | `Sub V_W()` / `Dim W As Long` / `W = 5` / `Print #F, W` / `End Sub` |
| vardecl | `Sub V_W()` / `Dim W As Long` / `End Sub` |
| modvar | `Private W As Long` at module level |
| sub | `Sub W()` / `End Sub` and `Sub C_W()` / `Call W` / `End Sub` |
| subdecl | `Sub W()` / `End Sub` |
| func | `Function W() As Long` / `W = 1` / `End Function` and `Sub C_W()` / `Print #F, W()` / `End Sub` |
| funcdecl | `Function W() As Long` / `End Function` |
| member | `Private Type T_W` / `W As Long` / `End Type` and `Sub U_W()` / `Dim r As T_W` / `r.W = 5` / `Print #F, r.W` / `End Sub` |
| memberdecl | the `Type` only |

VB6 was measured with native builds. Names are checked before any code is
made, so P-code was not built for this item.

### Variables, procedures and functions

VB6 accepts exactly these 32 words as a local variable, a `Sub` name and a
`Function` name (contexts var, vardecl, sub, subdecl, func, funcdecl all give
the same list):

`Alias`, `AndAlso`, `Asm`, `Bytecode`, `CallNew`, `ChDir`, `ChDrive`, `Error`,
`Explicit`, `Export`, `FileCopy`, `IntPtr`, `Interface`, `Intrinsic`, `Kill`,
`Lib`, `Line`, `Load`, `LongLong`, `MkDir`, `Name`, `Object`, `OrElse`,
`Property`, `Randomize`, `RmDir`, `Step`, `SyncLock`, `UIntPtr`, `Unload`,
`Width`, `ube_primitive`.

As a module-level variable (`Private W As Long`) the list is the same without
`Property` (31 words).

VB6 refuses the other 110 words in these contexts, all with "Syntax error" in
the var context:

`If In As On Or Is Me To Do End Sub Dim Let Set And Not Xor Eqv Imp Mod New
Any For Get Put Rem Then Else GoTo Next Exit Call LSet RSet True Like Null Byte
Long Date Each Loop Wend With Case Stop Type Enum Open Seek Lock Const ByVal
ByRef GoSub False Empty While Until Print Event ReDim Erase Close Input Write
ElseIf Public Friend Global Static Option Resume TypeOf Single Double String
Select Return Unlock DefCur DefDbl DefInt DefLng DefObj DefSng DefStr DefVar
LBound UBound Private Nothing Boolean Integer Decimal Variant Declare DefBool
DefByte DefDate Function Optional Currency Preserve Attribute AddressOf
ParamArray Implements RaiseEvent WithEvents`

### Type members

VB6 accepts 139 of the 142 words as a `Type` member, and the member can be
assigned and read (`r.If = 1`). It refuses only three:

| Word | VB6 message |
|---|---|
| `Me` | Expected: = |
| `Rem` | User-defined type without members not allowed |
| `Print` | Syntax error |

Check program `s4check`, native = P-code, prints `1e3456`:

```vb
Private Type TK
    If As Long
    End As String
    Dim As Long
    Type As Integer
    Next As Long
    Integer As Long
End Type
' ...
r.If = 1
r.End = "e"
r.Dim = 3
r.Type = 4
r.Next = 5
r.Integer = 6
Print #F, r.If & r.End & r.Dim & r.Type & r.Next & r.Integer
```

### UBE today

UBE accepts only `Preserve` and `ube_primitive`, in every context, Type
members included. It refuses all 31 or 32 words VB6 accepts as variables and
procedures, and 137 of the 139 words VB6 accepts as Type members. It accepts
`Preserve` as a variable and a procedure name, which VB6 refuses (see S16).
The check is `SyntaxTokens.IsIdentifierToken` (line 511): a keyword is a name
only when `AllowReserved` is set (after a dot) or its code is 1000 or more.

### What UBE must do

- Accept as variable, `Sub` and `Function` names the 32 words in the list
  above (31 for a module-level variable: not `Property`). For `CallNew`,
  `SyncLock`, `Intrinsic`, `LongLong` and `Asm` the program's own declaration
  wins (section 3.14).
- Accept as a `Type` member every keyword except `Me`, `Rem` and `Print`.
- Refuse `Preserve` as a variable or procedure name, as VB6 does.

---

## S5. `Global`

Probe folders: `cases\s5-*`.

| Source in a standard module | VB6 native | UBE today |
|---|---|---|
| `Global Const GK As Long = 7` | builds, `GK=7` | refused 0/3/1 |
| `Global Sub GS()` | builds, `ok` | refused 0/3/1 |
| `Global Function GF() As Long` | builds, `GF=3` | refused 0/3/1 |
| `Global Type GT` | builds, `t.A=4` | refused 0/3/1 |
| `Global Enum GE` | builds, `GeOne=1` | refused 8/2/1 |
| `Global Declare Function GetTickCount Lib "kernel32" () As Long` | builds, `tick ok True` | refused 0/3/1 |
| `Global GV As Long` | builds, `GV=2` | builds, `GV=2` |

- UBE today: `compiler/src/DeclarationBinder.bas` line 400 allows `Global` only
  on a variable. `SourceParser.ParseEnum` line 2981 refuses `Global Enum`.
- UBE must: accept `Global` in a standard module everywhere `Public` is
  accepted, with the meaning of `Public`. Not checked: `Global` in a class
  module.
- `Global Function` and `Global Declare` were not in the finding.

## S6. Name length

Probe folders: `cases\s6-*`, `s6proj`.

| Name | Length 128 | 129 | 255 | 256 |
|---|---|---|---|---|
| Local variable, VB6 native | builds | builds | builds | refused ("Syntax error") |
| `Sub` name, VB6 native | builds | builds | builds | refused ("Identifier too long") |
| `#Const` name, VB6 native | builds | builds | builds | refused (the `#Const` line fails, then "An # ElseIf, # Else, or # EndIf must be preceded by an # If clause") |
| All three, UBE today | builds | refused 8/4/4 | refused 8/4/4 | refused 8/4/4 |

The project name in a `.vbp` (`Name="P…"`) built with `/make` at 37, 38, 128,
129 and 255 characters. This is a fact about `.vbp`; the `.UBE` format is
UBE's own.

- UBE today: `compiler/src/SourceScanner.bas` lines 126, 655, 658;
  `compiler/src/ConditionalSource.bas` line 250; project name in
  `compiler/src/ProjectManifest.bas` line 321. `lang-doc/language-details.md`
  section 1 describes 128 as what the compiler does, not as an owner rule.
- UBE must: allow names of 1 to 255 characters, refuse 256 and more. The same
  for `#Const` names.

## S7. Letters outside ASCII in names

Probe folders: `cases\s7-names`, `cases\s7-ae`. The VB6 copy was saved in
Windows code page 1252, the UBE copy in UTF-8.

```vb
Dim æble As Long
Dim café As Long
Dim Straße As Long
' ...
Print #F, "sum=" & (æble + café + Straße)
```

| Build | Result |
|---|---|
| VB6 native | `sum=6` |
| UBE today | refused 8/3/2 at `æble` |

- UBE must: accept letters of the source code page in names, as VB6. For a
  UTF-8 file the same letters must be accepted. Which other letters are
  accepted in UTF-8 is not measured here.

## S8. `#If` with a constant that was never defined

Probe folder: `cases\s8-if`.

```vb
#If UNDEFINED_CONST Then
    Print #F, "if-true"
#Else
    Print #F, "if-false"
#End If
#If Not UNDEFINED_CONST Then
    Print #F, "not-true"
#End If
#If UNDEFINED_CONST = 0 Then
    Print #F, "eq0-true"
#End If
#If UNDEFINED_CONST = "" Then
    Print #F, "eqempty-true"
#End If
```

| Build | Result |
|---|---|
| VB6 native | `if-false`, `not-true`, `eq0-true` |
| UBE today | refused 8/3/1 at the first `#If` |

- VB6: an undefined name in `#If` is not an error. It counts as False, `Not`
  of it is True, and it equals `0`. It does not equal `""`.
- UBE must: do the same. Why it does not equal `""` is in "Conditional
  compilation" below: the name is the `Integer` 0 held as in a `Variant`.

## Conditional compilation (2026-12-07)

Probe `probes\directives`: 113 small programs (`cases.txt`), each built with
`VB6.EXE /make` (native code) on the VB6 machine and run; record `vb6-build.txt`
("built: <what the program chose>" or "refused: <VB6's message>"). The gate
`compiler\tests\scanner-and-if` builds the same programs with UBE; UBE's
deliberate differences are in `ube-differences.txt`.

- **Values.** Numbers, text and dates written in a `#` line act as constants:
  `"5" = 5` is True, `"abc" = 5`, `0 = ""` and `"abc" > 5` are "Type
  mismatch", `32767 + 1` is "Overflow". A name (a `#Const`, a CondComp
  constant, `Win32`, or a name nobody defined) acts as a value held in a
  `Variant`: `UNDEF = "0"` is True, `UNDEF = "a"` False, `UNDEF < "a"` True,
  `UNDEF = ""` False, `UNDEF & "x"` is `"0x"`, `UNDEF + 32767 + 1 = 32768` is
  True (no overflow), `UNDEF = Empty` True. So an undefined name is the
  `Integer` 0 in a `Variant`, not `Empty`.
- **Names VB6 supplies:** `Win32` is 1 (`Win32 = 1` True, `= -1` and `= True`
  False, `Win32 & ""` is `"1"`), `Win16` is 0; `Win64` and `VBA7` are not
  defined.
- **CondComp** (`P = 5 : Q = -1`, spaces optional, names in any case) accepts
  only whole numbers from -32768 to 32767; `70000`, `3000000000`, `&H10`,
  `True`, `1.5`, `"a"` and another name are refused when the project is read
  ("Invalid syntax for constant declarations"). A `#Const` of the same name
  hides it.
- **`#Const`** is known from its line on (`#If A = 0` before `#Const A = 1` is
  True); it takes effect even in a part `#If` leaves out; a second `#Const` of a
  name is "Duplicate definition", at the second; it may use another `#Const`,
  text (`"1" + 1` is 2) and `True`; `#Const X = Len("a")` gives 1; a variable's
  name is an undefined name. `#Const` works inside a procedure too.
- **Conditions** may use `^`, `Like`, dates, fractions, `&H` numbers, `Empty`,
  E8 (`(1)And(1)`, `Not(0)`, `(5)Mod(2) = 1`) and E12 (`1 = 1 = 1` is False,
  `1 < 2 < 3` True, `1 + Not 0 + 1 = -1` False); `"True"` and `0.5` choose
  their part; `"abc"` is "Type mismatch", `Nothing` "Invalid use of object",
  `Null` "Invalid use of Null", `1 / 0` "Division by zero". They follow the
  module's `Option Compare Text` (`"a" = "A"` True). Every condition is worked
  out, also in a left-out part and in an `#ElseIf` after the chosen part.
- **Forms.** `# If 1 Then` (a space after `#`), `#EndIf`, a comment after the
  line and a line continuation are accepted. A `#` line that is not exactly a
  directive is no directive: `#Else Foo`, `#Else If 1 Then`, `#End If Foo`,
  `#If 1 Then Foo`, `#If 1` without `Then`, `#If Then`, `#If (1 Then`, `#Foo`
  and `#Const X` are left out in a left-out part and are ordinary (wrong) lines
  in a chosen part, so VB6 reports only what follows from them ("An # ElseIf,
  # Else, or # EndIf must be preceded by an # If clause", "Syntax error").
- **Messages:** "You must terminate the # If block with an # EndIf" (at the end
  of the file), "An # Else clause must be preceded by an # If" (also for a
  second `#Else`), "An # ElseIf, # Else, or # EndIf must be preceded by an # If
  clause", "An # ElseIf must be preceded by an # If or # ElseIf and followed by
  an # Else or # EndIf".
- VB6's line numbers in its build log are two below the file's: the
  `Attribute` line is not counted and the count starts at 0.
- `#If` around a member of a `Type` works.

## S9. Where `Option Explicit` may stand

Probe folders: `cases\s9-*`.

| Source | VB6 native | UBE today |
|---|---|---|
| `Public F As Integer` then `Option Explicit` | builds, `ok` | refused 8/2/34 |
| the same, plus `zz = 1` with `zz` not declared | refused: "Variable not defined" (so the late `Option Explicit` works) | refused 8/2/34 |
| `Option Explicit On` | refused: "Expected: end of statement" | builds, `ok` |

- UBE today: `compiler/src/SourceParser.bas` line 3141 (`MisplacedOption`).
- UBE must: accept `Option Explicit` after module declarations, and refuse
  `Option Explicit On`.

## S10. No space before `As`

Probe folders: `cases\s10-*`.

| Source | VB6 native | UBE today |
|---|---|---|
| `Function G()As Long` | builds, `G=3` | refused 8/2/2 |
| `Dim a(3)As Long` | builds, `a3=9` | refused 8/2/2 |
| `Function K(ByVal y As Long)As String` | builds, `x=4`, `k5` | refused 8/2/2 |

- UBE today: `SourceParser.RequireSpace` (line 317).
- UBE must: accept `)As` without a space, as VB6.

## S11. `D` as the exponent letter

Probe folder: `cases\s11-d`.

```vb
v = 1D5:     Print #F, "1D5=" & v & " vt=" & VarType(v)
v = 2.5D-1:  Print #F, "2.5D-1=" & v & " vt=" & VarType(v)
v = 1d2:     Print #F, "1d2=" & v & " vt=" & VarType(v)
v = 1E5:     Print #F, "1E5=" & v & " vt=" & VarType(v)
```

(In the probe each statement is on its own line.)

| Build | Result |
|---|---|
| VB6 native | `1D5=100000 vt=5`, `2.5D-1=0,25 vt=5`, `1d2=100 vt=5`, `1E5=100000 vt=5` |
| UBE today | refused 8/2/2 at `1D5` |

- UBE today: `SourceScanner.ScanNumber` (line 166) does not know `D`. The
  `source-scanning` gate asserts the refusal.
- UBE must: read `D` or `d` as the exponent letter. The number is a `Double`.

## S12. `IS_IN_IDE` as a program's own name

Probe folders: `cases\s12-*`.

| Source | VB6 native | UBE today |
|---|---|---|
| `Dim IS_IN_IDE As Long` / `IS_IN_IDE = 5` | builds, `IS_IN_IDE=5` | refused 0/1/2 |
| `Sub IS_IN_IDE()`, called | builds, `sub ran` | refused 0/1/2 |

- UBE today: `DeclarationBinder.bas` line 391 (`IsIDEContextName`, reason
  `ReservedContextName`); `compiler/IDE-CONTEXT.md` says it cannot be declared
  again or shadowed.
- Owner's decision (section 3.14): `IS_IN_IDE` stays. A program's own
  declaration hides it.
- UBE must: accept both sources above. Inside the scope of the program's own
  declaration, `IS_IN_IDE` means that declaration.

## S13. `Module_Initialize` and `Module_Terminate` as names

Probe folder: `cases\s13-init`.

```vb
Sub Module_Initialize()
    Print #F, "init called explicitly"
End Sub
Sub Module_Terminate()
    Print #F, "term called explicitly"
End Sub
' Main:
    Print #F, "main start"
    Module_Initialize
    Module_Terminate
```

| Build | Result |
|---|---|
| VB6 native | `main start`, `init called explicitly`, `term called explicitly` |
| UBE today | refused 0/8/50 |

- VB6: these are ordinary procedure names. Nothing calls them by itself.
- UBE today: `compiler/src/NativePlanning.bas` line 261 (`IsLifecycleName`,
  `LifecycleProcedure`).
- UBE must: treat them as ordinary names.

## S14. A module name used as a qualifier

Probe folders: `cases\s14-qual`, `cases\s14-qual-b`, `cases\s14-qual-c`,
`s14ctl`.

```vb
' Module2.bas
Public Function Module2() As Long
    Module2 = 42
End Function
Public Function Other() As Long
    Other = 7
End Function
```

| Call in another module | VB6 native | UBE today |
|---|---|---|
| `Module2.Module2()` | `42` | refused 0/3/11 |
| `Module2.Other()` | `7` | refused 0/3/11 |
| `Module2()` (no qualifier) | refused: "Expected variable or procedure, not module" | (build stopped earlier) |
| `Module2.Other()` when Module2 has no function `Module2` | `7` | `7` |

- VB6: in another module, the name `Module2` means the module. This holds
  even when the module holds a public member of the same name.
- UBE today: the public function `Module2` hides the module name, so every
  `Module2.X` fails.
- UBE must: read `Module2.X` as module `Module2`, member `X`. A bare
  `Module2()` in another module is refused as in VB6.

## S15. Source files outside the project folder

Probe folder: `s15`.

| Project | Source path | Result |
|---|---|---|
| VB6 `.vbp` | `Module=Other; ..\shared\Other.bas` | builds, runs, `other=11` |
| UBE `.UBE` | `Source = "../shared/Other.bas"` | refused 5/1/0 at that line |

- UBE today: `std-lib/src/win-lib/WindowsPaths.bas`, `TryResolveSource`
  (line 278) checks that the file lies inside the project folder.
  `lang-doc/project-files.md` lines 92-100 state this as the rule;
  `lang-doc/language-details.md` lists it as a fault to fix.
- Owner's decision (section 4): a project may list source files in any folder,
  also outside its own (`..\Shared\Common.bas`).
- UBE must: accept relative `Source` paths that lead outside the project
  folder. The `compiler/Compiler.UBE` copy step (`../std-lib/` sources) then
  is no longer needed for this reason.

## S16. Things UBE accepts and VB6 refuses

Probe folders: `cases\s16-*`, `s16br`. VB6 measured with native builds.

| Source | VB6 native | UBE today |
|---|---|---|
| `Dim _x As Long` | refused: "Syntax error" | builds |
| `Dim [abc] As Long` | refused: "Syntax error" | builds |
| `Dim [For] As Long` | refused: "Syntax error" | builds |
| `Const [KK] As Long = 5` | refused: "Expected: identifier" | builds |
| `Sub [MySub]()` | refused: "Expected: identifier" | builds |
| `Sub P1(ByVal [q] As Long)` | refused: "Expected: identifier" | builds |
| `Type TB` / `[Next] As Long` | refused: "Expected: expression or end of statement" | builds |
| `Enum EE` / `[_Hidden] = 1` / `[Two Words] = 2` / `[For] = 3`, used as `EE.[_Hidden]`, `[Two Words]`, `EE.[For]` | builds, `enum 1 2 3` | builds, `enum 1 2 3` |
| `[abc] = 3`, `[MySub]` as uses of normal names | builds | builds |
| one statement over 24 continuations (25 lines) | builds, `v=25` | builds, `v=25` |
| one statement over 25 continuations | refused: "Too many line continuations" | builds, `v=26` |
| `Friend Sub FS()` in a `.bas` | refused: "Only valid in object module" | builds |
| `Function G() As Long` / `Dim G As Long` inside it | refused: "Duplicate declaration in current scope" | builds; `G()` returns `0` |
| `Dim Len`, `Dim CInt`, `Dim Preserve`, `Dim Debug` | refused: "Syntax error" | builds |
| `Sub Len()`, `Sub CInt()`, `Sub Preserve()`, `Sub Debug()` | refused: "Expected: identifier" | builds |
| `Dim Mid As Long` | builds | builds |
| `Sub Mid()`, called as the statement `Mid` | refused at the call: "Syntax error" | builds |
| `Dim` or `Sub` named `Left`, `Str`, `Chr`, `Asc`, `Val` | builds | builds |
| `Dim` or `Sub` named `UBound` | refused | refused |

What UBE must do, as VB6:

- Refuse a name that starts with `_`.
- Refuse `[name]` in the declaration of a variable, constant, procedure,
  parameter or `Type` member. Accept it for `Enum` members and in uses.
- Refuse a statement with more than 24 line continuations.
- Refuse `Friend` in a standard module.
- Refuse a local with the same name as its own `Function`.
- Refuse `Len`, `CInt`, `Preserve` and `Debug` as variable and procedure
  names. Only these four were measured. Other VB6 library names may behave
  the same and need their own check.

---

## Found on the way, not in `findings.md`

- UBE refuses `Class_Initialize` in a class with 0/8/50
  (`DeclarationBinder.bas` lines 411-412). VB6 runs it when an object is made
  (measured in `s1c`: `inits` counts). `language-spec.md` section 6 lists
  `Class_Initialize` as part of UBE.
- `Global Function` and `Global Declare` are refused by UBE too (S5).
- VB6 accepts almost every keyword as a `Type` member (S4). The finding listed
  only words for variables and procedures.
- VB6 converts a `Variant` `Case` value to the tested type as well (C1, T58 to
  T61).
- `Case Null` is error 94 in VB6 for a declared tested value; UBE takes the
  `Case Else` (C1).
- The `select-case` README row "In `Case a, b`, is `b` evaluated when `a`
  matches? No" holds for P-code. Native VB6 evaluates `b` when it needs a
  conversion (C1 order table). With the owner's choice of the P-code order,
  the row stays right for UBE.
- In UBE, a `For Each` over an array that was resized goes on over the old
  elements (C2). It does not crash, because the old storage is kept.
- In VB6, `Module2()` with no qualifier, in another module, names the module,
  not the function `Module2` (S14).
- `language-spec.md` section 8 item 4 says that in VB6 `[Name]` is "the name
  itself, written so that it may be a reserved word". Measured: VB6 accepts
  `[Name]` in uses and for `Enum` members, but refuses it in other
  declarations (S16).

## Not measured

- `Date` and `Currency` tested values in UBE (UBE refuses both types).
- `As New` and `String * n` in UBE (not built).
- P-code builds for S4 to S16 (names and source form are checked before code
  is made).
- `Global` in a class module.
- The VB6 IDE's own project-name limit (only `/make` was used).
- The gen2 compiler in `%TEMP%\ube for order\gen2\UBE.exe`.
