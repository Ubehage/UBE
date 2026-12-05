# On … GoTo and On … GoSub

`On … GoTo` and `On … GoSub` work as in Visual Basic 6
(`lang-doc/language-spec.md`, section 2). Added to the compiler on 2026-12-01.
The seed does not have them, so the compiler's own source must not use them.

## What is accepted

```vb
Private Function Name(ByVal Index As Long) As String
    On Index GoTo One, Two, 300
    Name = "none"
    Exit Function
One:
    Name = "one"
    Exit Function
Two:
    Name = "two"
    Exit Function
300 Name = "three"
End Function
```

- `On value GoTo` and `On value GoSub`, each with one or more labels of the
  same procedure, named or numbered, separated by commas. A label may be
  listed more than once.
- The value is any expression that can be converted to an `Integer`.
- Anywhere a statement may be, also on one line after `If … Then` and `Else`.
- `On … GoSub` is a `GoSub` in every respect: `Return` goes to the statement
  after it, it is one of the 126 `GoSub`s a call of a procedure can hold, and
  a `For Each` or `SyncLock` around it is kept while the subroutine runs. See
  [`../gosub/README.md`](../gosub/README.md).

## Behaviour, checked against VB6

Observed in VB6 itself (a probe program built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Value | VB6 and UBE |
|---|---|
| 1 to the number of labels | Control goes to that label |
| 0, or more than the number of labels, up to 255 | Control goes on to the next statement |
| -32768 to -1, or 256 to 32767 (also `True`, which is -1) | Error 5 |
| Outside what an `Integer` holds | Error 6 |
| A fraction | Rounded as a conversion to `Integer` rounds: 0.5 is 0, 1.5 is 2, 2.5 is 2, 255.5 is 256 and so error 5 |
| A `Variant` holding text | "2" is 2; text that is no number is error 13 |
| A `Variant` that was never assigned | 0, so the next statement |

Also as in VB6:

- The value is evaluated once.
- The next statement is the next statement, not the next line: in
  `On I GoSub A, B: X = 1` the assignment runs after the subroutine returns.
- A selected label is jumped to whatever number it has in the list; an error
  in the value leaves the list untouched.

VB6 gave error 94 for a `Variant` holding `Null`. The gate does not check
that: it was written before the compiler had `Null` (see
[`../variant-values/README.md`](../variant-values/README.md)).

## How it is built

- `SourceParser.ParseStatement` sends `On` followed by `Error` to
  `ParseOnError` and every other `On` to `ParseComputedBranch`, which makes a
  `ComputedBranchNode`. Its first child is the value. Each label is a child
  that is an ordinary `GoToNode` or `GoSubNode`, so everything that looks for
  those nodes finds the labels of this statement too: the binder finds the
  label, planning gives the procedure room for `GoSub`s, `Return` lists the
  `GoSub`, and a `For Each` or `SyncLock` counts it.
- `ExpressionBinder.CheckRoots` binds the value as an `Integer`.
- `NativeControl.TryEmitComputedBranch` converts the value, raises error 5
  outside 0 to 255, and writes one `switch` over the places in the list whose
  default is the next statement. A `GoTo` in the list goes straight to its
  label. A `GoSub` in the list goes to a block of its own, where
  `NativeControl.TryEmitSubroutine` writes what it writes for a plain `GoSub`.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A label the procedure does not have, at the label | 0/12/10 |
| No value (`On GoTo Part`) | 8/3/11 |
| Neither `GoTo` nor `GoSub` after the value | 8/2/1 |
| No label after `GoTo` or `GoSub` | 8/2/2 |
| A comma with no label after it | 8/2/4 |
| Two labels without a comma | 8/2/3 |
| A value that cannot be a number (`On Nothing GoTo Part`) | 0/8/86 |
| `On … GoTo` outside a procedure | 8/3/37 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/on-goto/check.ps1 -CompilerExe <UBE.exe>
```

It builds two programs, unoptimized and optimized, and requires each to
return 42 (each returns the number of its first failing check otherwise). The
expected values are the ones the VB6 probe gave. It then checks that nine
programs stop the build with the expected reason and location and write no
output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/on-goto/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 44 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 128 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
