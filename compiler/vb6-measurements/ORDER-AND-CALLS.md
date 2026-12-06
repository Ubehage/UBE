# VB6 measurements: order of evaluation, calls on objects, parameter passing

> **The earlier compiler is removed.** "UBE today" and "what UBE does today" below describe the earlier compiler, removed in commit 76066fc on 2026-12-06; its paths (`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`, `bootstrap/`, `runtime/`, `std-lib/src/`) name files in the Git tag `old-compiler-final`. The VB6 results stand; they become probes of the VB6 comparison suite (`../../project-docs/Target-Design.md` 9.2, step S1).

Measured on 2026-12-05 with the local VB6 (`VB6.EXE /make`). Every order
question was built as P-code and as native code. The native code was built
several ways, with the `.vbp` keys below:

| Name | `.vbp` keys |
|---|---|
| fast | `OptimizationType=0` ("Optimize for fast code"), `FavorPentiumPro(tm)=0` |
| fast + Pentium Pro | `OptimizationType=0`, `FavorPentiumPro(tm)=-1` |
| small | `OptimizationType=1` ("Optimize for small code") |
| none | `OptimizationType=2` ("No optimization"), Pentium Pro off and on |
| fast + all advanced | `NoAliasing`, `BoundsCheck`, `OverflowCheck`, `FlPointCheck`, `FDIVCheck`, `UnroundedFP` all `-1` |
| one advanced key | each of the six keys alone set to `-1` |

The executables of all native builds differ, so every key took effect.
"Native" below means all native builds, unless a row says otherwise.

UBE was measured with `%TEMP%\ube fail wording 021419\compiler\UBE.exe` at
`Optimization = "2"`.

Finding IDs (E3, E4, E5, E14, P2, P3, P4) are those of the hunt of 2026-12-05.

The rule that decides what UBE must do is `../../lang-doc/language-spec.md`
section 3.13 (order of evaluation). In short: left to right, each part once.
UBE follows VB6 only where all VB6 builds agree, and for calls this rule is
one of them: the arguments of a method or property call come first; then the
object is read and checked for `Nothing`. Rule 1 (VB6 behaviour) decides P2,
P3 and P4. Section 3.4 (silent errors) still applies everywhere.

Probe folders (temporary; everything needed is copied into this file):
`%TEMP%\verify-order-params\` with `order\`, `objs\`, `objs2\`, `objs2u\` and
`ref\<case>\`. The build scripts are `vb6build.ps1` and `ubebuild.ps1` in the
same folder.

## How the probes work

Each test calls small functions that add their number to a text `Trace` and
return the number. The line printed shows the trace, then the result, then
`Err.Number`. `On Error Resume Next` is active. Results use the regional
decimal comma of the test machine (`0,5`).

```vb
Function F(ByVal N As Long) As Long        ' FD: Double, FG: Single,
    Trace = Trace & CStr(N)                ' FC: Currency, FS: String,
    F = N                                  ' FV: Variant holding CDbl(N),
End Function                               ' FVL: Variant holding a Long

Function FO(ByVal N As Long) As Class1     ' returns the object in O
    Trace = Trace & CStr(N)
    Set FO = O
End Function
                                           ' FN: the same, returns Nothing
Function Swap(ByVal N As Long) As Long     ' replaces the object in O
    Trace = Trace & CStr(N)
    Set O = O2
    Swap = N
End Function

Function BumpD(ByVal N As Long) As Double  ' BumpG, BumpL, BumpC, BumpV alike
    Trace = Trace & CStr(N)
    gD = 100                               ' gD was 1 before the statement
    BumpD = N
End Function

Sub Rec(ByVal Label As String, ByVal Value As String)
    Print #1, Label & ": " & Trace & " =" & Value & " err=" & CStr(Err.Number)
    Trace = ""
    Err.Clear
End Sub
```

A test line looks like this:

```vb
d = FD(1) + FD(2) + FD(3): Rec "d+d+d", CStr(d)
```

Its output `d+d+d: 231 =6 err=0` means: FD(2) ran first, then FD(3), then
FD(1). The result is 6, and there is no error.

`Class1` has `Public Id`, `Fld`, `Store`, `Store2` and these members:

```vb
Public Property Let P(ByVal I As Long, ByVal V As Long)   ' Store = I * 10 + V
Public Property Let P2(ByVal I As Long, ByVal J As Long, ByVal V As Long)
Public Property Set PS(ByVal I As Long, ByVal V As Class1)
Public Property Let Q(ByVal V As Long)                    ' Store2 = V
Public Function M(ByVal X As Long, ByVal Y As Long) As Long   ' Id*100+X*10+Y
Public Function M3(ByVal X As Long, ByVal Y As Long, ByVal Z As Long) As Long
Public Function M0() As Long                              ' returns Id
Public Function Who(ByVal X As Long) As Long              ' returns Id
Public Sub S(ByVal X As Long)                             ' Store2 = Id*10+X
```

`O1.Id = 1`, `O2.Id = 2`, and `O` holds `O1` at the start of each test.
`ONil` is a `Class1` variable that is `Nothing`. `LO` and `LNil` are
`As Object`.

## E3: operators on floating-point values

### What VB6 does

All native builds give the same traces, and P-code gives the same traces too,
except for Currency and for a plain `Long` variable (marked).

| Test | Native | P-code |
|---|---|---|
| `FD(1) + FD(2)` | `21 =3` | same |
| `FD(1) - FD(2)` | `21 =-1` | same |
| `FD(1) * FD(2)` | `21 =2` | same |
| `FD(1) / FD(2)` | `21 =0,5` | same |
| `FD(1) ^ FD(2)` | `21 =1` | same |
| `FD(1) + FD(2) + FD(3)` | `231 =6` | same |
| `FD(1) - FD(2) - FD(3)` | `231 =-4` | same |
| `FD(1) * FD(2) * FD(3)` | `231 =6` | same |
| `FD(1) / FD(2) / FD(3)` | `231 =0,166666666666667` | same |
| `FD(1) + FD(2) * FD(3)` | `231 =7` | same |
| `FD(1) * FD(2) + FD(3)` | `231 =5` | same |
| `FD(1) * FD(2) + FD(3) * FD(4)` | `2341 =14` | same |
| `(FD(1) + FD(2)) * (FD(3) + FD(4))` | `2341 =21` | same |
| `FD(1) + FD(2) + FD(3) + FD(4)` | `2341 =10` | same |
| `-FD(1) + FD(2)` | `21 =1` | same |
| `FD(1) + (FD(2))` | `21 =3` | same |
| `Sqr(FD(1)) + FD(2)` | `21 =3` | same |
| `FD(1) + FD(2) + 5` | `21 =8` | same |
| `5 + FD(1) + FD(2)` | `12 =8` | same |
| `FD(1) * 2 + FD(2)` | `21 =4` | same |
| `FG(1) + FG(2)` (Single) | `21 =3` | same |
| `FG(1) - FG(2)`, `*`, `/` | `21` | same |
| `FG(1) + FG(2) + FG(3)` | `231 =6` | same |
| `FG(1) * FG(2) * FG(3)` | `231 =6` | same |
| `FG(1) * FG(2) + FG(3) * FG(4)` | `2341 =14` | same |
| `FG(1) + FD(2)`, `FD(1) + FG(2)` | `21 =3` | same |
| `FD(1) + F(2)`, `F(1) + FD(2)` | `21 =3` | same |
| `F(1) + F(2) + FD(3)` | `312 =6` | same |
| `FD(1) + F(2) + F(3)` | `231 =6` | same |
| `F(1) + FD(2) + F(3)` | `231 =6` | same |
| `F(1) * FD(2)`, `FD(1) * F(2)` | `21 =2` | same |
| `F(1) / F(2)` (Long `/` gives Double) | `21 =0,5` | same |
| `F(1) / F(2) / F(3)` | `231 =0,166666666666667` | same |
| `F(1) + F(2) / F(3)` | `231 =1,66666666666667` | same |
| `F(1) ^ F(2)` | `21 =1` | same |
| `F(1) + F(2) + F(3)` (Long, control) | `123 =6` | same |
| `F(1) * F(2) - F(3)` (Long, control) | `123 =-1` | same |
| `FC(1) + FC(2)` (Currency) | `21 =3`; with `OverflowCheck=-1`: `12 =3` | `12 =3` |
| `FC(1) * FC(2)` | `21 =2` (also with `OverflowCheck=-1`) | `12 =2` |
| `FC(1) + FC(2) + FC(3)` | `321 =6`; with `OverflowCheck=-1`: `123 =6` | `123 =6` |
| `FV(1) + FV(2)` (Variant holding Double) | `12 =3` | same |
| `FV(1) + FV(2) + FV(3)` | `123 =6` | same |
| `FV(1) * FV(2)` | `12 =2` | same |
| `FV(1) + FD(2)`, `FD(1) + FV(2)` | `12 =3` | same |
| `d = FV(1) + FV(2)` | `12 =3` | same |
| `FVL(1) + FVL(2)` (Variant holding Long) | `12 =3` | same |

Comparisons:

| Test | Native | P-code |
|---|---|---|
| `FD(1) < FD(2)` | `21 =True` | same |
| `FD(1) = FD(2)` | `21 =False` | same |
| `FD(1) <> FD(2)` | `21 =True` | same |
| `FD(1) >= FD(2)` | `21 =False` | same |
| `FG(1) < FG(2)` | `21 =True` | same |
| `F(1) < FD(2)`, `FD(1) < F(2)` | `21 =True` | same |
| `F(1) < F(2)` (control) | `12 =True` | same |
| `FV(1) < FV(2)` | `12 =True` | same |
| `FC(1) < FC(2)` | `12 =True` | same |
| `FD(1) + FD(2) < FD(3) + FD(4)` | `2341 =True` | same |
| `If FD(1) < FD(2) Then` | `21` | same |
| `FD(1) < FD(2) And FD(3) < FD(4)` | `2413 =True` | same |

A plain variable on the left. The variable is 1 before the statement, and the
call on the right sets it to 100. A result built from 100 means the variable
was read after the call.

| Test | Native | P-code |
|---|---|---|
| `gD + BumpD(2)` (Double) | `2 =102` | same |
| `gD - BumpD(2)` | `2 =98` | same |
| `gD * BumpD(2)` | `2 =200` | same |
| `gD + BumpD(2) + FD(3)` | `23 =105` | same |
| `gD + FD(2) + BumpD(3)` | `23 =105` | same |
| `gD < BumpD(2)` | `2 =False` | same |
| `gD = BumpD(1)` | `1 =False` | same |
| `gG + BumpG(2)` (Single) | `2 =102` | same |
| `gG < BumpG(2)` | `2 =False` | same |
| `gL + BumpL(2)` (Long) | `2 =102` | `2 =3` |
| `gL < BumpL(2)` (Long) | `2 =False` | `2 =True` |
| `gL + BumpD(2)` (Long variable, Double call) | `2 =3` | same |
| `gD + BumpL(2)` (Double variable, Long call) | `2 =3` | same |
| `gC + BumpC(2)` (Currency) | `2 =102` | `2 =3` |
| `gV + BumpV(2)` (Variant holding Double) | `2 =102` | same |
| `BumpD(2) + gD` (control) | `2 =102` | same |

What the traces show:

- In Single and Double arithmetic and comparisons, VB6 works out the leftmost
  operand last. The other operands go from left to right. A constant as the
  leftmost operand changes nothing (`5 + FD(1) + FD(2)` gives `12`).
- A Long part inside a Double expression is worked out as one unit
  (`F(1) + F(2) + FD(3)` gives `312`).
- In Variant arithmetic, VB6 goes from left to right, even when the Variant
  holds a Double.
- In Currency arithmetic, P-code goes left to right. Native goes right to left
  (`321`), unless `OverflowCheck=-1` ("Remove integer overflow checks"). Then
  `+` goes left to right, but `*` still gives `21`.
- Native code reads a plain `Long` or `Currency` variable on the left after a
  call on the right. P-code reads it before.
- The leftmost variable is read early when its kind differs from the call's
  (`gL + BumpD`, `gD + BumpL`: both 3).

### What UBE does today

Left to right, every time. The UBE outputs:
`d+d: 12 =3`, `d+d+d: 123 =6`, `d*d+d*d: 1234 =14`, `l+l+d: 123 =6`,
`d<d: 12 =True`, `d<d And d<d: 1234 =True`, `vd+vd+vd: 123 =6`,
`gD+BumpD: 2 =3`, `gG+BumpG: 2 =3`, `gL+BumpL (control): 2 =3`,
`gV+BumpV: 2 =3`, `BumpD+gD: 2 =102`. Source:
`NativeExpressions.EmitBinaryExpression` (`../src/NativeExpressions.bas`
line 745). UBE has no `Currency` yet (refused, 8/3/4).

### What UBE must do

Keep left to right (section 3.13). VB6's floating-point, Currency and
plain-variable orders are not followed, because VB6 builds disagree with each
other. No change is needed. When `Currency` is built, it goes left to right
too.

## E4: calling a method of an object

### What VB6 does

| Test | Native | P-code |
|---|---|---|
| `l = FO(1).M(F(2), F(3))` | `231 =123` | same |
| `l = FO(1).M(F(2), 3)` | `21 =123` | same |
| `l = FO(1).M(2, F(3))` | `31 =123` | same |
| `l = FO(1).M3(F(2), F(3), F(4))` | `2341 =1234` | same |
| `l = FO(1).M3(2, 3, F(4))` | `41 =1234` | same |
| `l = FO(1).M3(F(2), 3, 4)` | `21 =1234` | same |
| `l = FO(1).M0()` | `1 =1` | same |
| `l = FO(1).Who(7)` | `1 =1` | same |
| `l = FO(1).Who(F(2))` (one argument) | `12 =1` | `21 =1` |
| `l = FO(1).P(F(2))` (Property Get, one argument) | `12 =12` | `21 =12` |
| `FO(1).S F(2)` | `12 =12` | `21 =12` |
| `Call FO(1).S(F(2))` | `12 =12` | `21 =12` |
| `Call FO(1).M(F(2), F(3))` | `231` | same |
| `FO(1).M F(2), F(3)` | `231` | same |
| `l = O.Who(Swap(5))`: Id of the object called | `5 =2` | same |
| `O.S Swap(5)`: O1.Store2, O2.Store2 | `5 =0,25` | same |
| `Call O.S(Swap(5))`: O1.Store, O2.Store | `5 =0,25` | same |
| `l = O.M(Swap(5), 1)` | `5 =251` | same |
| `l = O.P(Swap(5))` | `5 =25` | same |
| `l = O.Who(1) + Swap(5)` | `5 =6` | same |
| `l = Swap(5) + O.Who(1)` | `5 =6` (O read before Swap) | `5 =7` (O read after Swap) |
| `l = FO(1).M(F(2), F(3)) + F(4)` | `2314 =127` | same |
| `l = F(4) + FO(1).M(F(2), F(3))` | `2314 =127` | `2341 =127` |
| `l = F(4) + FO(1).Who(F(2))` | `124 =5` | `421 =5` |
| `l = FO(1).Who(F(2)) + F(4)` | `124 =5` | `214 =5` |
| `l = F(4) + FO(1).Who(7)` | `14 =5` | `41 =5` |
| `l = F(4) + FO(1).M0()` | `14 =5` | `41 =5` |
| `l = F(4) + O.Who(F(2))` | `24 =5` | `42 =5` |
| `l = F(4) + O.M(F(2), F(3))` | `234 =127` | same |
| `l = F(4) * FO(1).M(F(2), F(3))` | `2314 =492` | `2341 =492` |
| `l = Two(F(4), FO(1).M(F(2), F(3)))` | `4231 =163` | same |
| `l = FLO(1).M(F(2), F(3))` (late bound, `As Object`) | `231 =123` | same |

On `Nothing`. `l` keeps its old value, so the `=` column shows the value
from before.

| Test | Native | P-code |
|---|---|---|
| `l = FN(1).M(F(2), F(3))` | `231 =2 err=91` | same |
| `l = FN(1).Who(F(2))` | `12 err=91` | `21 err=91` |
| `FN(1).S F(2)` | `12 err=91` | `21 err=91` |
| `l = FN(1).M0()` | `1 err=91` | same |
| `l = ONil.M(F(2), F(3))` | `23 =2 err=91` | same |
| `ONil.S F(2)` | `2 err=91` | same |
| `l = N.Who(F(2))` (local `Nothing`) | `2 err=91` | same |
| `l = F(4) + N.Who(F(2))` (local `Nothing`) | `2 err=91` | `42 err=91` |
| `l = LNil.M(F(2), F(3))` (late bound) | `23 =123 err=91` | same |

Assigning to a property or field without arguments:

| Test | Native | P-code |
|---|---|---|
| `O.Q = Swap(5)`: O1.Store2, O2.Store2 | `5 =0,5` | same |
| `O.Fld = Swap(5)`: O1.Fld, O2.Fld | `5 =0,5` | same |
| `FO(1).Q = F(2)` | `12 =2` | `21 =2` |
| `FO(1).Fld = F(2)` | `12 =2` | `21 =2` |
| `ONil.Q = F(1)` | `1 err=91` | same |
| `ONil.Fld = F(1)` | `1 err=91` | same |
| `FN(1).Q = F(2)` | `12 err=91` | `21 err=91` |
| `FN(1).Fld = F(2)` | `12 err=91` | `21 err=91` |
| `LNil.Q = F(1)` (late bound) | `1 err=91` | same |

What the traces show:

- All builds agree on these points. With two or more arguments, the arguments
  come first and the object comes after them. An object held in a variable is
  read after the arguments and after the assigned value, so `Swap` changes
  which object is called. A `Nothing` object raises error 91 only after all
  arguments (and the assigned value) have run.
- The builds disagree when the object comes from a function call (`FO(1)`)
  and there is exactly one argument or one assigned value. Native calls the
  function first; P-code calls it last.
- The builds also disagree about where a method call sits among the other
  operands of an expression (`F(4) + FO(1).Who(F(2))`).

### What UBE does today

The object is worked out and kept first. `Nothing` is refused before any
argument is worked out. Source: `NativeObjects.CaptureReceiver`
(`../src/NativeObjects.bas` line 63), called from
`NativeExpressions.CallReceiver` (line 500) and `NativeStorage` (line 282).
`../CLASS-MEMBERS.md`, section "Calls", states this as the rule. UBE outputs:

```
FO(1).M(F(2),F(3)): 123 =123 err=0
O.Who(Swap(5)) id: 5 =1 err=0
O.S Swap(5) O1.Store2,O2.Store2: 5 =15,0 err=0
FN(1).M(F(2),F(3)): 1 =1 err=91
ONil.M(F(2),F(3)):  =1 err=91
ONil.S F(2):  = err=91
O.Q = Swap(5) O1.Store2,O2.Store2: 5 =5,0 err=0
O.Fld = Swap(5) O1.Fld,O2.Fld: 5 =5,0 err=0
FO(1).Q = F(2): 12 =2 err=0
ONil.Q = F(1):  = err=91
FN(1).Q = F(2): 1 = err=91
FO(1).Who(F(2)): 12 =1 err=0
F(4) + FO(1).Who(F(2)): 412 =5 err=0
F(4) * FO(1).M(F(2),F(3)): 4123 =492 err=0
FN(1).Who(F(2)): 1 = err=91
F(4) + N.Who(F(2)) local Nothing: 4 = err=91
```

UBE also refuses forms that VB6 accepts: `Call FO(1).S(F(2))` (8/2/3),
`FN(1).S F(2)` (8/2/2) and late binding through `Object` (0/3/11).

### What UBE must do

Section 3.13: in a call of a method or property, work out the arguments first,
from left to right. Then work out the object expression and check it for
`Nothing`. For an assignment to a property or field (`O.Q = value`), the
assigned value counts as the last argument. The expected traces:

| Test | UBE must give |
|---|---|
| `l = FO(1).M(F(2), F(3))` | `231 =123` |
| `l = FO(1).Who(F(2))` | `21 =1` (as P-code) |
| `l = O.Who(Swap(5))` | `5 =2` |
| `O.S Swap(5)` | `5 =0,25` |
| `O.Q = Swap(5)`, `O.Fld = Swap(5)` | `5 =0,5` |
| `FO(1).Q = F(2)` | `21 =2` (as P-code) |
| `l = F(4) + FO(1).Who(F(2))` | `421 =5` (left to right; the call's own order inside) |
| `l = F(4) * FO(1).M(F(2), F(3))` | `4231 =492` |
| `l = FN(1).M(F(2), F(3))` | `231`, then error 91 |
| `l = ONil.M(F(2), F(3))` | `23`, then error 91 |
| `ONil.Q = F(1)` | `1`, then error 91 |

Error 91 then follows section 3.4: the statement is abandoned, nothing is
stored, and `l` keeps its value. The work done before the error stays done:
the arguments have run.

The rule in section 3.13 says all VB6 builds agree. That is true for an
object in a variable and for two or more arguments. For a function-result
object with one argument, native VB6 calls the function first (table above).
The rule in 3.13 still decides: arguments first.

`../CLASS-MEMBERS.md` ("The check of the receiver's address refuses `Nothing`
before anything else of the call is done") and the class-members gate state
the old order and must change with the compiler.

## E5: `Property Let` and `Property Set` with arguments

### What VB6 does

O1.Store is `I * 10 + V` after `P`, and `I * 100 + J * 10 + V` after `P2`.

| Test | Native | P-code |
|---|---|---|
| `O.P(F(1)) = F(2)` | `21 =12` | same |
| `O.P(F(1)) = F(2) + F(3)` | `231 =15` | same |
| `O.P(F(1) + F(2)) = F(3)` | `312 =33` | same |
| `O.P2(F(1), F(2)) = F(3)` | `123 =123` | same |
| `O.P(F(1)) = FD(2)` (Double into a Long property) | `12 =12` | same |
| `Set O.PS(F(1)) = FO(2)` | `21 =11` | same |
| `LO.P(F(1)) = F(2)` (late bound) | `12 =12` | same |
| `O.P(Swap(1)) = 7`: O1.Store, O2.Store | `1 =0,17` | same |
| `O.P(1) = Swap(7)`: O1.Store, O2.Store | `7 =0,17` | same |
| `FO(1).P(F(2)) = F(3)` | `132 =23` | `321 =23` |
| `ONil.P(F(1)) = F(2)` | `21 err=91` | same |
| `FN(1).P(F(2)) = F(3)` | `132 err=91` | `321 err=91` |

What the traces show:

- With one index and a Long value, the value comes before the index. With two
  indices, a Double value or late binding, the index comes first. So VB6 has
  no single order between index and value.
- All builds agree that an object in a variable is read after the index and
  the value (`Swap` sends the store to O2), and that `Nothing` raises error 91
  after the index and the value have run.

### What UBE does today

Index, then value; the object is worked out first, as in E4 (same source).
UBE outputs:

```
O.P(F(1)) = F(2): 12 =12 err=0
FO(1).P(F(2)) = F(3): 123 =23 err=0
O.P2(F(1),F(2)) = F(3): 123 =123 err=0
O.P(F(1)) = F(2)+F(3): 123 =15 err=0
O.P(F(1)+F(2)) = F(3): 123 =33 err=0
O.P(F(1)) = FD(2): 12 =12 err=0
Set O.PS(F(1)) = FO(2): 12 =11 err=0
O.P(Swap(1)) = 7 O1,O2: 1 =17,0 err=0
O.P(1) = Swap(7) O1,O2: 7 =17,0 err=0
ONil.P(F(1)) = F(2):  = err=91
FN(1).P(F(2)) = F(3): 1 = err=91
```

### What UBE must do

Section 3.13: the indices, then the value, from left to right (VB6's
value-before-index order is not followed). Then the object, then the
`Nothing` check, as in E4. Expected traces:

| Test | UBE must give |
|---|---|
| `O.P(F(1)) = F(2)` | `12 =12` (unchanged) |
| `FO(1).P(F(2)) = F(3)` | `231 =23` |
| `O.P(Swap(1)) = 7` | `1 =0,17` |
| `O.P(1) = Swap(7)` | `7 =0,17` |
| `ONil.P(F(1)) = F(2)` | `12`, then error 91 |
| `FN(1).P(F(2)) = F(3)` | `231`, then error 91 |

## E14: assigning to an array element

### What VB6 does

Module arrays `A(20) As Long`, `AD(20) As Double`, `AG(20) As Single`,
`AC(20) As Currency`, `AStr(20) As String`, `AV(20) As Variant`,
`A2(5, 5) As Long`, `ADyn() As Long` (`ReDim ADyn(20)`), `AT(5) As TRec`
(`X As Long`, `D As Double`). `A(2)` is 9 before the `A(F(2))` tests.

| Test | Native fast | Native small / none | Native, `BoundsCheck=-1` | P-code |
|---|---|---|---|---|
| `A(F(1)) = F(2)` | `12` | `12` | `21` | `21` |
| `A(F(1)) = FD(2)` | `12` | `12` | `21` | `21` |
| `AD(F(1)) = FD(2)` | `12` | `12` | `12` | `12` |
| `AD(F(1)) = F(2)` | `12` | `12` | `12` | `12` |
| `AG(F(1)) = FG(2)` | `12` | `12` | `12` | `12` |
| `AC(F(1)) = FC(2)` | `12` | `12` | `21` | `21` |
| `AStr(F(1)) = FS(2)` | `12` | `12` | `21` | `21` |
| `AV(F(1)) = FV(2)` | `21` | `21` | `21` | `21` |
| `A2(F(1), F(2)) = F(3)` | `123` | `123` | `312` | `312` |
| `ADyn(F(1)) = F(2)` | `12` | `21` | `21` | `21` |
| `A(F(1)) = F(2) + F(3)` | `123` | `123` | `231` | `231` |
| `A(F(1) + F(2)) = F(3) + F(4)` | `1234` | `1234` | `3412` | `3412` |
| `A(F(1)) = A(F(2))` | `21 =9` | `21 =9` | `21 =9` | `21 =9` |
| `A(F(1)) = A(F(2)) + F(3)` | `213 =12` | `213 =12` | `231 =12` | `231 =12` |
| `AT(F(1)).X = F(2)` | `12` | `12` | `21` | `21` |
| `AT(F(1)).D = FD(2)` | `12` | `12` | `12` | `12` |
| `A(F(30)) = F(2)` (out of range) | `30 err=9` | `30 err=9` | `230 err=0` | `230 err=9` |
| local `LA(F(1)) = F(2)` | `12` | `12` | `21` | `21` |
| local `LD(F(1)) = FD(2)` (Double) | `12` | `12` | `12` | `12` |

"Native fast" covers fast, fast + Pentium Pro, and each advanced key except
`BoundsCheck`. "Small / none" covers small, and none with Pentium Pro off and
on. `BoundsCheck=-1` is "Remove array bounds checks": with it the
out-of-range store writes outside the array and raises no error.

What the traces show:

- Native code with bounds checks puts the index first, except for a Variant
  element and for an array element read on the right.
- P-code, and native code without bounds checks, put the value first. The
  exception is a Single or Double element: then the index comes first.
- A dynamic array depends on the optimisation setting.
- Out of range: native code with checks raises error 9 before it works out the
  value (`F(2)` never runs). P-code works out the value, then raises error 9.

### What UBE does today

Index first, then value, everywhere. Out of range: error 9 before the value.
Source: `NativeControl.TryEmitAssignment` (`../src/NativeControl.bas`
line 419). UBE outputs:

```
A(F(1)) = F(2): 12 =2 err=0
AD(F(1)) = FD(2): 12 =2 err=0
AV(F(1)) = FV(2): 12 =2 err=0
ADyn(F(1)) = F(2): 12 =2 err=0
A(F(1)) = F(2)+F(3): 123 =5 err=0
A(F(1)+F(2)) = F(3)+F(4): 1234 =7 err=0
A(F(1)) = A(F(2)): 12 =9 err=0
A(F(1)) = A(F(2))+F(3): 123 =12 err=0
AT(F(1)).X = F(2): 12 =2 err=0
A(F(30)) = F(2) out of range: 30 = err=9
local LA(F(1)) = F(2): 12 =2 err=0
```

UBE has no `Currency` and no arrays of more than one dimension yet (refused,
8/3/4 and 8/3/14).

### What UBE must do

Section 3.13: the index, then the value, from left to right. This is what UBE
does today, so no change is needed. Out of range: error 9 when the index is
checked, before the value is worked out. This is what UBE does today and what
native VB6 with bounds checks does. Section 3.13 does not say more about this
case. By section 3.4 the statement is then abandoned and nothing is stored.

## P2: `Me` passed to a `ByRef` parameter

### What VB6 does

```vb
' Cls.cls
Public Function MeToClass() As String
    Dim Before As Long
    Before = ObjPtr(Me)
    TakeClass Me
    MeToClass = "same=" & CStr(ObjPtr(Me) = Before) & " MeId=" & CStr(Me.Id) _
        & " err=" & CStr(Err.Number)
End Function
' MeToObject, MeToVariant and MeToOwn are the same, with TakeObject,
' TakeVariant and the class's own Private Sub Own(X As Cls).

' Tests.bas
Sub TakeClass(X As Cls)        ' TakeObject(X As Object), TakeVariant(X As Variant)
    X.Id = X.Id + 1000
    Set X = Nothing
End Sub
```

Each is called on a new object with `Id = 7`. Native and P-code agree:

```
Me to ByRef As Cls: same=True MeId=1007 err=0
Me to ByRef As Object: same=True MeId=1007 err=0
Me to ByRef As Variant: same=True MeId=1007 err=0
Me to own Private ByRef As Cls: same=True MeId=1007 err=0
```

VB6 builds all four forms. The callee works on the same object (Id becomes
1007). `Set X = Nothing` in the callee does not change `Me`. VB6 passes a copy
of the reference.

### What UBE does today

All four forms are refused when built: 0/10/12 for `As Cls`, `As Object` and
the class's own procedure; 0/8/86 for `As Variant`. `../CLASS-MEMBERS.md`
("Passed directly to a `ByRef` parameter that could change it, it is
refused.") and the class-members gate case `byref-me`
(`../tests/class-members/check.ps1` line 101) state the refusal.

### What UBE must do

VB6 (rule 1, and `language-spec.md` section 6: "passing an expression to a
`ByRef` parameter passes a temporary"). Pass a temporary copy of the
reference to `Me`. Changes to the object's members are seen; a new object or
`Nothing` stored in the parameter is lost. The expected output is the VB6
output above.

## P3: a class variable passed to `ByRef ... As Object`

### What VB6 does

```vb
Sub SetObjectNothing(X As Object)
    Set X = Nothing
End Sub
Sub SetObjectOther(X As Object)
    Set X = O2
End Sub
Sub SetObjectCollection(X As Object)
    Set X = New Collection
End Sub

Dim c As Cls
Set c = O1
SetObjectNothing c       ' then print what c holds
```

Native and P-code agree:

```
Set X = Nothing -> c:  =Nothing err=0
Set X = O2 -> c:  =Id 2 err=0
Set X = New Collection -> c:  =Id 1 err=13
TakeObject (Id+1000, Nothing) -> c:  =Nothing O1.Id 1001 err=0
module Cls variable, Set X = Nothing -> MC:  =Nothing err=0
```

VB6 passes the class variable by reference. Storing an object of another
class in the parameter raises error 13 at that `Set`, and the variable keeps
its object.

Two more forms, each built and run on its own; native and P-code agree:

| Form | VB6 output |
|---|---|
| `Dim c As Object`: `TakeClass c` with `Sub TakeClass(X As Cls)`: `Set X = Nothing` | `c Nothing` |
| `Dim c As Cls`: `TakeVariant c` with `Sub TakeVariant(X As Variant)`: `Set X = Nothing` | `c Nothing` |
| control: `Dim c As Object`: `TakeObject c` | `c Nothing` |

Aside: `SetObjectNothing (k)` in parentheses gives error 438 in VB6, because
the parentheses ask for the default member of `k`, and `Cls` has none.

### What UBE does today

`TakeObject c` with `c As Cls` is refused, 0/10/12. So are the
`Object`-to-`ByRef As Cls` and `Cls`-to-`ByRef As Variant` forms. The control
(an `Object` variable to `ByRef As Object`) builds and prints `c Nothing`.
Source: `ExpressionBinder.BindReferenceArgument`
(`../src/ExpressionBinder.bas` line 933). A `ByRef` object argument must be
writable and of exactly the same type.

### What UBE must do

VB6 (rule 1). Pass the variable by reference, and write back what the callee
stores. When the callee stores an object that the variable's class cannot
hold, that `Set` fails with error 13 and stores nothing (section 3.4); the
variable keeps its object. The case "Object variable to `ByRef As Cls`, and
the callee stores an object of another class" was not measured.

## P4: forms VB6 refuses when it builds

### What VB6 does

Each form was built on its own. Native and P-code give the same message.

| Form | VB6 build message |
|---|---|
| `Sub S(ByVal A() As Long)` | `Array argument must be ByRef` |
| `Sub S(ByVal T As TRec)` | `User-defined type may not be passed ByVal` |
| `V = R` (`R As TRec`, `V As Variant`) | `Only user-defined types defined in public object modules can be coerced to or from a variant or passed to late-bound functions` |
| `S R` with `Sub S(ByVal V As Variant)` | the same message (not in the findings list) |
| `Friend Sub S()` in a `.bas` module | `Only valid in object module` |
| `If R = Q Then` (two `TRec`) | `Type mismatch` |
| `If R <> Q Then` | `Type mismatch` |

### What UBE does today

All of these build and run. Outputs: `ok`; `in 3` then `ok`; `ok`; `in` then
`ok`; `ok`; `equal`; `equal`. A record passed to a `Variant` parameter is
converted on purpose (`ExpressionBinder.BindArgumentValue`,
`../src/ExpressionBinder.bas` line 951).

### What UBE must do

VB6 (rule 1): refuse each form when the program is built, with a message that
says what VB6's message says. `language-spec.md` section 6 already lists
"comparing whole `Type` values with `=`" as not UBE.

## Not in the findings list

### Arguments of an ordinary procedure

VB6 does not work out the arguments of an ordinary module procedure strictly
from left to right. `Two`, `Three` and `One` are plain functions with two,
three and one `ByVal Long` parameters. Native and P-code agree:

| Test | VB6 | UBE today |
|---|---|---|
| `F(4) + Two(F(2), F(3))` | `243 =27` | `423 =27` |
| `F(4) + Three(F(1), F(2), F(3))` | `1243 =127` | `4123 =127` |
| `F(5) + Two(F(1), F(2)) + Two(F(3), F(4))` | `13524 =51` | `51234 =51` |
| `Two(F(2), F(3)) + F(4)` | `234 =27` | `234 =27` |
| `F(4) + One(F(2))` | `42 =6` | `42 =6` |

The traces fit this rule: in a call with two or more arguments, every argument
except the last is worked out before the rest of the statement. This
also explains part of the E4 and E5 traces. Section 3.13 decides left to
right, so UBE is already right here. Nothing to change.

### A build failure at `Optimization = "0"`

The large E3/E4/E5/E14 probe does not link at `Optimization = "0"`:
`lld-link: error: undefined symbol: __chkstk`, referenced by one procedure
(`ube.proc.95`, later `ube.proc.103`), reported as E_BACKEND 0/102/1. The
same source builds at `Optimization = "2"`. Splitting the large procedure did
not help. A procedure whose frame is larger than one page needs `__chkstk` on
Windows, and the O0 link does not supply it.

### Forms UBE refuses that the probes used

`Currency` (8/3/4), `Dim A2(5, 5)` (8/3/14), `Sqr` (0/2/10), late binding
through `Object` (0/3/11), `Call FO(1).S(F(2))` (8/2/3), `FN(1).S F(2)`
(8/2/2).
