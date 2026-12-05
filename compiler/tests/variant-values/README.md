# Empty and Null as values

`Empty` and `Null` can be written wherever a value stands, as in Visual
Basic 6 (`lang-doc/language-spec.md`, section 2).

## What is accepted

```vb
Dim Price As Variant, Shown As String
Price = Null                         ' not known yet
If IsNull(Price) Then Shown = "?"
If Price > 100 Then Shown = "dear"   ' not taken: the comparison is Null
Price = Empty                        ' as if never given a value
Total = Price + 1                    ' 1
```

- `Empty` is a `Variant` that holds nothing: 0 as a number, the empty text
  as a text, `False` as a `Boolean`.
- `Null` is a `Variant` that holds Null. It can be given to a `Variant`,
  handed to a `Variant` parameter and returned from a `Function` of that
  type.
- `IsNull`, `IsEmpty` and `VarType` ask what a `Variant` holds (the UBECore
  module `VariantValues`).

## Behaviour, checked against VB6

`Values.bas` uses Null, a `Variant` that holds nothing, 1 and 0 in every
position below and writes each answer or the number of the error: 186
answers. The same file was built by VB6 on 2026-12-04 (`vb6-probe.ps1`; the
answers are in `vb6-results.txt`), and the gate requires the compiler's
program to write the same answers, but for the two differences below. The
operators with Null are in the table of
[../variant-operators/README.md](../variant-operators/README.md).

| Question | VB6 and UBE |
|---|---|
| Null given to a variable of a declared type, or handed to a parameter of one | Error 94. |
| Null handed to `CBool`, `CByte`, `CInt`, `CLng`, `CSng`, `CDbl`, `CStr` | Error 94. |
| Null handed to `CVar`, `Int`, `Fix` | Null. |
| Null as the condition of `If`, `ElseIf`, `Do While`, `Loop While`, `While` | Not true: the `Else` branch runs and the loop ends. No error. |
| Null as the condition of `Do Until`, `Loop Until` | Not true: the loop goes on. |
| `Select Case` on Null | No `Case` with a value matches; `Case Else` runs. |
| `If V = V Then` with Null in `V` | Not taken: Null is not equal to itself. |
| `Print #` of Null | The word `Null`. |
| `Write #` of Null | `#NULL#`. |
| `Empty` given to a variable of a declared type | 0, `False` or the empty text. |
| `Select Case` on `Empty` | `Case 0` matches. |
| `Print #` and `Write #` of `Empty` | Nothing. |

## Different from VB6

- `Hex`, `Oct` and `Str` give a `String` here, so Null handed to them is
  error 94, as VB6's `Hex$`, `Oct$` and `Str$` answer. VB6's `Hex`, `Oct`
  and `Str` give a `Variant` and answer Null.
- `Empty + 1` is a `Long`, where VB6 gives an `Integer` (section 3.11 of
  `lang-doc/language-spec.md`).

## Left open

- `Const Unknown = Null` and `Const Unset = Empty` are refused (0/11/27).
  What VB6 does there is not probed.
- `VarType` gives a `Long`; VB6 gives an `Integer`.
- `TypeName`, and `IsNumeric`, `IsObject` and the other functions that ask
  about a `Variant`, do not exist.

## How it is built

- `SourceParser` reads either word as a `ValuelessNode`, whose value is the
  word. `ExpressionBinder.BindValueless` gives it the type `Variant`.
- `NativeText.ValuelessValue` emits it: a `Variant` that holds nothing is
  the identity zero, and Null is made by the runtime with the tag 1.
- `NativeText.FromVariant` takes what a `Variant` holds out as a value of a
  declared type. It raises error 94 for Null. For a condition
  (`NativeExpressions.EmitCondition`, used by `If` and the loops) Null is
  `False` instead.
- The UBECore module `VariantOperators` never makes a Null: a result that
  is Null is the Null that was handed in. The module is built by the seed
  too, which does not know the word.

## Test

```powershell
powershell -NoProfile -File compiler/tests/variant-values/check.ps1 -CompilerExe <UBE.exe>
```

It builds `Values.bas`, unoptimized and optimized, and compares its 186
answers with VB6's, and requires two programs with `Null` or `Empty` in a
constant to be refused, each with the place of the message.
`-Show <number>` prints that many of the answers that differ.
`-Clang <path>` names another `clang.exe` than
`C:\Program Files\LLVM\bin\clang.exe`.

`vb6-probe.ps1` writes `vb6-results.txt` again. It is needed only when
`Values.bas` changes, and needs Visual Basic 6 (`../../../VB6.md`).

## Record

Part of the roadmap item "VB6 values". 2026-12-04, Visual Basic 6.00.9782
and Clang 23.1.3.

| Command | Result |
|---|---|
| `compiler/tests/variant-values/vb6-probe.ps1` | VB6 built `Values.bas` and wrote 186 rows. |
| `compiler/tests/variant-operators/vb6-probe.ps1` | VB6 built `Operators.bas` with Null in the table and wrote 3766 rows. |
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the comparison of the two self-builds. |
| `compiler/tests/variant-values/check.ps1 -CompilerExe <UBE.exe>` | Passed, 389 assertions. |
| `compiler/tests/variant-operators/check.ps1 -CompilerExe <UBE.exe>` | Passed, 7558 assertions. |
| `compiler/tests/emission-cancellation/check.ps1` and the four checks of `compiler/tests/scanner-cancellation` | Passed: no procedure is over the frame limit. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | 141 passed, 28 skipped, 3 failed. The three are the failures known before this change: `bootstrap/tests/concurrent-compilation`, `compiler/tests/debug-capability` and `runtime/tests/managed-text/support-install-check.ps1`. |
