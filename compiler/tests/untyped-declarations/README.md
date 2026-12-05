# Declarations without a type

A variable, an array, a parameter, a `Function` and a `Property Get` can be
written without a type and are then a `Variant`, as in Visual Basic 6
(`lang-doc/language-spec.md`, section 2).

## What is accepted

```vb
Private Total                       ' a Variant of the module
Private Function Twice(X)           ' a Variant handed over ByRef; the result is a Variant
    Twice = X + X
End Function

Sub Main()
    Dim A, B As Long, Row(3)        ' A and the elements of Row are Variants; B is a Long
    A = "text"
    A = Twice(21)                   ' 42
    B = 4
    A = Twice(B)                    ' a variable of a declared type for the parameter
End Sub
```

- `Dim`, `Private`, `Public` and a member of a class without a type; an
  array without one (`Dim Row(3)`, `Dim Grown()`).
- A parameter without a type, with `ByVal`, `ByRef` or neither.
- A `Function` and a `Property Get` without a type.
- Only the declaration in question is a `Variant`: in `Dim A, B As Long`
  `B` is a `Long` and `A` is a `Variant`.
- A constant without a type still takes the type of its value
  ([../type-characters/README.md](../type-characters/README.md)).

A parameter without a type is `ByRef`. Two rules about arguments belong to
this feature for that reason:

- A value that is not a variable (a number, a text, a constant, the result
  of an expression or of a `Function`) reaches any `ByRef` parameter as a
  copy, converted to the type of the parameter. It needs no parentheses.
- A variable of a declared type, written by its name, can be handed to a
  `ByRef` parameter that is a `Variant`. What the procedure gives the
  parameter is given to the variable.

## Behaviour, checked against VB6

`Untyped.bas` and `Holder.cls` declare without a type in every position
below and write the kind and the value of each, or the number of the error:
89 answers. The same two files were built by VB6 on 2026-12-04
(`vb6-probe.ps1`; the answers are in `vb6-results.txt`), and the gate
requires the compiler's program to write the same answers, but for the one
difference below.

| Question | VB6 and UBE |
|---|---|
| A variable or an element of an array without a type, before it is given a value | Holds nothing (`VarType` 0). |
| The same, given values one after another | Holds each as it is: the kind changes with the value. |
| A `Function` without a type that gives its name no value | Returns a `Variant` that holds nothing. |
| A `Function` without a type | Returns what it was given: a `Long`, a text, a `Double`, a `Boolean` or Null. |
| A text returned so, given to a `Long` | Error 13 when it is not a number. |
| A `Variant` variable handed to a parameter without a type | The procedure changes the variable itself. |
| A `Long` or `String` variable handed to a parameter without a type | The variable gets what the procedure gave the parameter (`Bumped L, 1` adds to `L`). |
| The same, when the procedure gave the parameter a text that is not a number and the variable is a `Long` | Error 13. |
| A number, an expression or a constant handed to a `ByRef` parameter | A copy; a constant is not changed. `Stepped(2.6)` with a `Long` parameter gets 3. |
| A variable in parentheses handed to a `ByRef` parameter | A copy; the variable is not changed. |
| A public member of a class and a `Property Get` and `Let` without a type | A `Variant`. |
| The variable of a `For Each` when the loop has run to its end | Holds nothing. |
| The same, when the loop was left with `Exit For` or `GoTo` | Holds the element. |

## Different from VB6

- `For Each` over an array without elements runs no times and leaves its
  variable holding nothing. VB6 raises error 92 for an array that was never
  given a size. An array that was never given a size and one with no
  elements are the same thing here.
- A variable of a declared type handed to a `ByRef` parameter that is a
  `Variant` gets its value when the call has returned, not at the statement
  in the procedure that gives it. A value the variable cannot take is
  therefore an error of the call (error 13 in the caller, as in VB6, but the
  rest of the procedure has run), and a call that fails leaves the variable
  as it was.

## Left open

- `For` with a counter that is a `Variant` (`Dim I` and `For I = 1 To 3`) is
  refused (0/3/21).
- An element of an array or a member of a declared type handed to a `ByRef`
  parameter that is a `Variant` is refused (0/10/12) unless it is written in
  parentheses, which passes a copy. An object variable is refused in the
  same way.
- A name that is not declared is refused (0/2/10), also without
  `Option Explicit`: VB6 then makes it a `Variant` of the procedure.
- `DefInt`, `DefLng` and the other statements that give a letter a type are
  refused (8/3/37).
- A field of a `Type` needs a type (8/2/8), as in VB6.
- `Static` and `ParamArray` do not exist yet. `Optional` on a `Variant` and
  `IsMissing` are in [../optional/README.md](../optional/README.md).

## How it is built

- `SourceParser.ReadDeclaredType` reads an `As` clause when there is one. A
  declaration without one keeps no type, and `SourceParser.HasNoWrittenType`
  tells such a variable, parameter or `Function` from the hidden ones the
  parser makes.
- `DeclarationBinder.ResolveSignatures` gives it the type `Variant`.
  `ManagedSupport.NeedsSource` counts it as a use of a `Variant`.
- `ExpressionBinder.BindArgumentValue` binds an argument for a `ByRef`
  parameter as a copy when it is a value that is not a variable
  (`IsPlainValue`), or a variable of a declared type for a `Variant`
  (`CopiedToVariant`).
- `NativeExpressions.GiveBackArguments` gives such a variable, after the
  call, what the `Variant` holds (`ExpressionBinder.GivesBack` tells which
  arguments). The conversion needs one cell of the frame
  (`NativePlanning.ConvertsFromVariant`).
- `NativeControl.EmitEachFinished` makes the variable of a `For Each` hold
  nothing when the loop has run to its end.

## Test

```powershell
powershell -NoProfile -File compiler/tests/untyped-declarations/check.ps1 -CompilerExe <UBE.exe>
```

It builds `Untyped.bas` with `Holder.cls`, unoptimized and optimized, and
compares the 89 answers with VB6's, and requires six programs to be
refused, each with the place of the message. `-Show <number>` prints that
many of the answers that differ. `-Clang <path>` names another `clang.exe`
than `C:\Program Files\LLVM\bin\clang.exe`.

`vb6-probe.ps1` writes `vb6-results.txt` again. It is needed only when
`Untyped.bas` or `Holder.cls` changes, and needs Visual Basic 6
(`../../../VB6.md`).

## Record

Part of the roadmap item "VB6 values". 2026-12-04, Visual Basic 6.00.9782
and Clang 23.1.3.

| Command | Result |
|---|---|
| `compiler/tests/untyped-declarations/vb6-probe.ps1` | VB6 built `Untyped.bas` and `Holder.cls` and wrote 89 rows. |
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `bootstrap/tools/build-compiler.ps1` (the compiler builds its own source, optimized) | 54.9 seconds; 54.4 seconds with the first change of this part. |
| `compiler/tests/untyped-declarations/check.ps1 -CompilerExe <UBE.exe>` | Passed, 209 assertions. |
| `compiler/tests/emission-cancellation/check.ps1` and the four checks of `compiler/tests/scanner-cancellation` | Passed: no procedure is over the frame limit. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | 139 passed, 29 skipped, 6 failed: the three known before this change (`bootstrap/tests/concurrent-compilation`, `compiler/tests/debug-capability`, `runtime/tests/managed-text/support-install-check.ps1`) and three that held a program that had to be refused and is accepted now. |
| `compiler/tests/conditional-compilation/project-check.ps1`, `compiler/tests/ide-context/binding-check.ps1` and `runtime/tests/floating-point/frontend/check.ps1`, each alone after its expectation was changed | Passed. Two expected `Take IS_IN_IDE` to be refused and one `Dim Value`. |
| `compiler/tests/loop-control/foreach-check.ps1`, alone after its fixture was changed | Passed. The fixture expected the variable of a `For Each` to keep the last element. |
