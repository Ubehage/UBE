# Select Case

`Select Case` works as in Visual Basic 6 (`lang-doc/UBE-language.md`, section 2).
Added to the compiler on 2026-12-01. The seed does not have it, so the
compiler's own source must not use it.

## What is accepted

```vb
Select Case Value
Case 1
Case 2, 3
Case 4 To 6
Case Is >= 100
Case > 50            ' VB6 also reads a comparison without Is
Case 8, 10 To 12, Is < 0
Case Else
End Select
```

- The tested value may be a number of any numeric type, a `Boolean` or a
  `String`. `Select Case True` with a condition in each `Case` works. A
  `Variant` value is let through to the comparison operators but is not tested
  here; `Variant` in full is a later roadmap item.
- Statements may follow `Case …:` on the same line. A `Select Case` may be
  empty, may have only `Case Else`, and may be nested.
- `Exit For`, `Exit Do`, `Exit Function` and `GoTo` inside a `Case` behave as
  anywhere else.
- Each `Case` value is compared with the tested value by the rules of the
  ordinary comparison operators, so the two may have different numeric types.

## Behaviour, checked against VB6

These were observed in VB6 itself (a probe program built with `VB6.EXE /make`
on 2026-12-01) and the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| How often is the tested value evaluated? | Once |
| Are the `Case` clauses after the first match evaluated? | No |
| In `Case a, b`, is `b` evaluated when `a` matches? | No |
| In `Case a To b`, is `b` evaluated when the value is below `a`? | Yes, both ends always |
| The tested value fails under `On Error Resume Next` | No `Case` runs, not even `Case Else` |
| `Case > 5` without `Is` | Accepted |

One deliberate difference: when a `Case` value fails under
`On Error Resume Next`, VB6 runs the statements of that `Case`. UBE treats it
as a `Case` that does not match and tries the next one. This is the rule UBE
already has for a failed `If` condition (`../if-errors/README.md`).

## Not yet accepted

- A tested value that is an object, an array or a `Type` value: reported as
  0/8/87. VB6 would use the object's default property; default properties are a
  later roadmap item.
- `Select Case` on one line after `If … Then`: refused as every block statement is.

## How it is built

The parser turns `Select Case` into statements the compiler already had, so the
emitter needed no new construct:

1. A hidden local variable. It has no name of its own, takes the type of the
   tested value, and lives in its own symbol region
   (`DeclarationBinder.SelectValueRegion`) so that it can never be found by
   name or clash with another.
2. An assignment of the tested value to that variable. The value is evaluated
   here and nowhere else.
3. One `If` for each `Case`, each nested in the `Else` of the one before, and
   `Case Else` as the last `Else`. An `If` made this way has one condition for
   each item of the `Case` list; they are tested in order and the first that
   holds selects the branch.

Three small general changes carry this:

- An `If` node may have several conditions before its `Then` branch
  (`NativeControl.TryEmitIf`, `ExpressionBinder.CheckRoots`).
- A statement has a failure target that may differ from its normal next
  statement (`NativeControl.TryEmitStatement`, parameter `FailureNext`). The
  assignment of the tested value uses it to skip the `Case` clauses.
- `ExpressionBinder.ApplyConstantValueTypes` is now `ApplyValueTypes`: it also
  gives the hidden variable its type where declarations and expressions are
  bound separately.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| Tested value is an object, an array or a `Type` value | 0/8/87 |
| `Case` or `End Select` outside a `Select Case`, a statement before the first `Case`, a `Case` after `Case Else`, a missing `End Select`, `Is` without a comparison, an empty `Case` list | a located syntax error |

## Test

```powershell
powershell -NoProfile -File compiler/tests/select-case/check.ps1 -CompilerExe <UBE.exe>
```

It builds ten programs unoptimized and optimized and requires each to return
42 (each returns the number of its first failing check otherwise), and checks
that thirteen programs stop the build with a located message and write no
output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/select-case/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 82 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 120 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
