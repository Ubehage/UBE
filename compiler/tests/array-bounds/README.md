# LBound and UBound

`LBound` and `UBound` give the lowest and the highest index of an array, as in
Visual Basic 6 (`lang-doc/language-spec.md`, section 2). Added to the compiler
on 2026-12-04 as the first part of the sixth step of the roadmap item "VB6
values". The seed does not have them, so the compiler's own source and
UBECore must not use them.

## What is accepted

```vb
Dim Values(3 To 7) As Long
Dim Names() As String
For Index = LBound(Values) To UBound(Values)
    Total = Total + Values(Index)
Next
ReDim Names(0)
ReDim Preserve Names(UBound(Names) + 1)
Last = UBound(Values, 1)
```

- An array of any type of element: a local variable, a variable of the
  module, an array parameter, and an array of another module written with
  or without the name of that module (`Store.Items`).
- The number of the dimension as a second value. It is an ordinary value and
  is worked out when the statement runs.
- The result is a `Long`.

## Behaviour, checked against VB6

VB6 was given the program of the gate itself on 2026-12-04 (built with
`VB6.EXE /make`); its two checking functions returned 42 there, as they do
when the compiler builds it.

| Question | VB6 and UBE |
|---|---|
| `Dim A(5)` | `LBound` 0, `UBound` 5 |
| `Dim B(3 To 7)`, `Dim C(-2 To 2)` | The bounds written |
| After `ReDim` and `ReDim Preserve` | The new bounds |
| An array without a size that was never resized, or after `Erase` | Error 9 |
| A dimension the array does not have (0, 2, -1) | Error 9 |
| The kind of the result | `Long` |
| Something that is not an array | Refused when the program is built |
| `LBound` or `UBound` as the name of a variable or a procedure | Refused |

## Different from VB6, and left open

- An array has one dimension (8/3/14 for more), so the only dimension that
  is not error 9 is 1.
- An array cannot be a member of a class or of a `Type` yet (0/8/11), and a
  `Function` cannot return one, so the array is always a name.
- VB6 keeps the size of an array declared with a size through `Erase`; the
  compiler does too, except for one handed to a procedure (listed under "VB6
  values" in `../../Roadmap.md`). `UBound` reports what the array holds.
- `Option Base` does not exist; the lower bound of `Dim A(5)` is always 0.

## How it is built

- `LBound` and `UBound` are reserved words (`SyntaxTokens.KwLbound`,
  `KwUbound`), as in VB6. No declaration could stand for them: a parameter
  cannot be an array of any type.
- `SourceParser.ParseArrayBound` makes an `ArrayBoundNode` whose `Value` is
  the word; its children are the array and, when written, the dimension.
- `ExpressionBinder.BindArrayBound` requires a name or a member that is an
  array (0/3/26 otherwise) and gives the node the type `Long`. In a `Const`
  it is refused as every value that is found when the program runs
  (0/11/27).
- `NativeExpressions.EmitArrayBound` reads the two bounds the array holds
  (template `ArrayBounds`, which lets go of the array's storage at once) and
  raises error 9 when the upper bound is below the lower one or the
  dimension is not 1.
- `ManagedLayouts.NeedsTextSlot` admits the node, so that its result can be
  given to a `Variant`.

## Test

```powershell
powershell -NoProfile -File compiler/tests/array-bounds/check.ps1 -CompilerExe <UBE.exe>
```

It builds one program, unoptimized and optimized, that checks 26 groups of
bounds and error numbers, a program of two modules that reads the bounds of
the arrays of the other module, and nine programs that must not be built,
each with the place of the message.

## Record

2026-12-04, Visual Basic 6.00.9782 and Clang 23.1.3.

| Command | Result |
|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `compiler/tests/array-bounds/check.ps1 -CompilerExe <UBE.exe>` | Passed, 42 assertions. |
| `compiler/tests/emission-cancellation/check.ps1` and `compiler/tests/scanner-cancellation/inner-check.ps1` | Passed: no procedure is over the frame limit. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | 139 passed, 26 skipped, 3 failed. The three are the failures known before this work: `bootstrap/tests/concurrent-compilation`, `compiler/tests/debug-capability` and `runtime/tests/managed-text/support-install-check`. The run was made with 40 assertions in this gate; the program of two modules was added afterwards and this gate was run again alone. |
