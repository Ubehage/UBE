# Property procedures

`Property Get`, `Property Let` and `Property Set` work as in Visual Basic 6
(`lang-doc/language-spec.md`, section 2), in a class and in a standard module.
Added to the compiler on 2026-12-01. The seed does not have them, so the
compiler's own source must not use them.

## What is accepted

```vb
Private mCount As Long

Public Property Get Count() As Long
    Count = mCount
End Property

Public Property Let Count(ByVal Value As Long)
    If Value < 0 Then Exit Property
    mCount = Value
End Property

Public Property Get Item(ByVal Index As Long) As Long ...
Public Property Let Item(ByVal Index As Long, ByVal Value As Long) ...
Public Property Set Child(Value As Thing) ...
```

```vb
T.Count = T.Count + 1        ' calls the Get, then the Let
T.Item(2) = 9                ' the arguments, then the assigned value
Set T.Child = New Thing      ' Set calls the Property Set
T.Child.Count = 4            ' a property that returns an object is used as the object
```

- `Public`, `Private` and `Friend`, separately for each of the three.
- A property with only a `Get`, only a `Let` or only a `Set`.
- Parameters before the value, also `Optional` ones. The assigned value is
  always the last parameter.
- Properties of a standard module, used with or without the module's name.
- `Exit Property` and `End Property`.
- A `Function` is read without parentheses in the same way (`X = T.Plain`),
  when it needs no argument.
- `Property Get P()` without a type returns a `Variant`, as in VB6, and so
  does a `Function`. The record is
  [../untyped-declarations/README.md](../untyped-declarations/README.md).

## Behaviour, checked against VB6

Observed in VB6 itself (probe programs built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| `T.P = V` | Calls `Property Let P` |
| `Set T.P = V` | Calls `Property Set P` |
| `T.P = V` where the parameter of the `Let` is `ByRef` and the `Let` changes it | `V` is not changed: the assigned value is passed as a value of its own |
| A property passed to a `ByRef` parameter | The procedure gets a value; the property keeps what it had |
| `T.Item(A) = B` | `A` is evaluated before `B` |
| `T.Opt = 8` where `Opt` has an `Optional` parameter before the value | The `Optional` parameter is left out |
| The name of a `Property Get` inside it | The value it returns, as in a `Function` |
| The name of a property inside its `Property Let` | The property: reading calls the `Get`, assigning calls the `Let` again |
| A property of the class used inside the class without an object | The property of the same object |
| A `Property Let` whose value is an object (`T.P = U` without `Set`) | Accepted; the object is passed |
| The `Let` of a property has other parameters than its `Get`: another type, `ByVal` or `ByRef`, name or number of parameters | Refused |
| The value of a `Let` is not of the type the `Get` returns | Refused |
| A `Get` that has an `Optional` parameter where the `Let` has a required one | Accepted |
| The value of a `Property Set` is not an object or a `Variant` | Refused |
| A `Property Set` whose object is of another type than the `Get` returns | Accepted |
| A `Let` or `Set` without a parameter, or whose last parameter is `Optional` | Refused |
| Assignment to a property with only a `Get` | Refused ("Can't assign to read-only property") |
| `Set` of a property with only a `Let`, or the reverse | Refused ("Invalid use of property") |
| A `Let` that is `Private`, assigned from another module | Refused |
| `T.P 5` and `T.P` as statements | Refused ("Invalid use of property") |
| A property and a `Sub`, `Function` or variable of the same name; two `Get`s | Refused ("Ambiguous name detected") |
| `Exit Sub` in a property, `Exit Property` in a `Sub`, `End Sub` for a property | Refused |
| `Property P()` without `Get`, `Let` or `Set` | Refused |
| A `Function` read without parentheses that needs an argument | Refused ("Argument not optional") |

## Where the compiler differs from VB6

- Reading a property that has only a `Let` is reported as a member that is not
  found (0/2/11); VB6 says "Invalid use of property".
- A property named `Name` is refused (8/3/4), because `Name` is a reserved
  word in the compiler. This is an older limit. It is listed in
  `compiler/Roadmap.md` under "VB6 values".
- A property cannot return an array or a value of a `Type` (0/8/11), as a
  `Function` cannot yet.
- `Static` before `Property` is not accepted, as it is not before `Sub`.
- Default properties (`T(1)` for `T.Item(1)`) do not work yet. They belong to
  the same roadmap item.

## How it is built

- `SourceParser.ParseProcedure` keeps a `Property Get` as a `FunctionNode` and
  a `Property Let` or `Property Set` as a `SubNode`; the node's value tells
  which of the three it is (`PropertyGet`, `PropertyLet`, `PropertySet`).
  Everything a `Function` or `Sub` can do therefore works in a property.
- `DeclarationBinder` declares a `Get` where a `Function` is declared and a
  `Let` or `Set` in a region of its own (`PropertyLetRegion`,
  `PropertySetRegion`), so that the three can share a name.
  `CheckPropertyNames` refuses any other declaration of that name.
- `ExpressionBinder.CheckPropertyProcedure` makes VB6's checks of the
  parameters.
- A name or member that resolves to a `Function` or `Property Get` is bound as
  a call without arguments (`ExpressionBinder.ReadsByCall`).
- An assignment whose target resolves to a property is bound as a call of the
  `Let` or `Set` (`ExpressionBinder.BindPropertyStore`). The assignment node
  carries the call: its arguments are the ones written at the target followed
  by the assigned value (`FirstArgument`, `NextCallPlace`), and the value is
  passed as an argument written in parentheses is.
- `NativeExpressions.EmitCall` emits all three as it emits any call.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A `Let` or `Set` without a value parameter, or with an `Optional` one | 0/3/29 |
| A `Let` or `Set` that does not agree with its `Get`; a `Set` whose value is not an object or `Variant` | 0/3/30 |
| `Set` where only a `Let` exists or the reverse; a property used as a statement | 0/3/31 |
| Assignment to a property with only a `Get` | 0/3/21 |
| A `Let` or `Set` that is not visible from here | 0/2/12 |
| Reading a property with only a `Let` | 0/2/11 |
| Too few or too many arguments at a property or a `Function` | 0/10/11 |
| A name declared twice | 0/1/1 |
| `Exit Sub` in a property, `Exit Property` elsewhere | 8/2/19 |
| `Property` without `Get`, `Let` or `Set` | 8/2/51 |
| A required parameter after an `Optional` one that is not the value of a `Let` or `Set` | 8/2/49 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/property/check.ps1 -CompilerExe <UBE.exe>
```

It builds three programs of a class and two modules, unoptimized and
optimized, and requires each to return 42 (each returns the number of its
first failing check otherwise), and checks that 32 programs stop the build
with the expected reason and location and write no output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/property/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 140 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 125 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

Two faults were found and corrected before the run recorded above:

- A call that left out two arguments in a row (`Sum(1, , , (4))`) gave the
  last argument to the wrong parameter.
- The seed's source-parsing gate tested a limit of 262,144 tokens for a
  project. The limit is 524,288.
