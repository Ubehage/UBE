# GoSub and Return

`GoSub` and `Return` work as in Visual Basic 6 (`lang-doc/language-spec.md`,
section 2). Added to the compiler on 2026-12-01. The seed does not have them,
so the compiler's own source must not use them.

## What is accepted

```vb
Private Function Total() As Long
    Dim Sum As Long
    Dim Part As Long
    Part = 3: GoSub Add
    Part = 4: GoSub Add
    Total = Sum
    Exit Function
Add:
    Sum = Sum + Part
    Return
End Function
```

- `GoSub` to a label of the same procedure, named or numbered (`GoSub 100`).
- `Return` goes to the statement after the last `GoSub` that has not returned.
  That is the next statement, not the next line: in
  `GoSub Add: Sum = Sum * 2` the multiplication runs after the subroutine.
- A subroutine may call another, and itself.
- `GoSub` and `Return` anywhere a statement may be: in a `Sub`, a `Function`
  or a `Property` procedure, in a module or a class, on one line after
  `If … Then` and `Else`, inside loops, `Select Case`, `With`, `For Each` and
  `SyncLock`.
- Each call of a procedure has its own `GoSub`s. A procedure may end while some
  have not returned.

## Behaviour, checked against VB6

Observed in VB6 itself (a probe program built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| `Return` without a `GoSub` | Error 3 |
| Control runs into a subroutine from above and meets its `Return` | Error 3 at that `Return` |
| An error handler runs `Return` after an error inside a subroutine | Control goes to the statement after the `GoSub`; `Err.Number` keeps its value |
| `If C Then GoSub A Else GoSub B: X = 1` | `X = 1` belongs to the `Else` part and runs after `B` returns |
| A subroutine written inside a `For` loop is called from before the loop | It runs and returns; the loop then starts as usual |
| A procedure ends with `GoSub`s that have not returned | Nothing happens; they are forgotten |
| A procedure that calls itself from a subroutine | Each call returns to its own `GoSub` |
| A subroutine uses the control variable of the `For` loop that called it | It is the same variable; the loop goes on from its new value |

## Where the compiler differs from VB6

- One call of a procedure holds at most 126 `GoSub`s that have not returned.
  The next one is error 28 ("Out of stack space") and changes nothing, so the
  126 can still return. VB6 held 100,000 in the probe without an error. A
  subroutine that calls itself more than 126 deep therefore needs to be
  written as a procedure. Listed under "VB6 values" in `compiler/Roadmap.md`.
- `GoSub` and `Return` are reserved words here, as in VB6.

## `For Each` and `SyncLock`

A `For Each` loop holds on to its array and a `SyncLock` holds its lock until
control leaves them. A `GoSub` inside one of them usually calls a subroutine
that lies outside it and returns into it, so leaving by `GoSub` does not let
go: each of these two constructs that has a `GoSub` inside it counts the
`GoSub`s from inside it that have not returned, and is let go at a statement
outside it only when that count is zero. It is always let go when the
procedure ends, and when the construct itself starts again.

```vb
For Each Item In Items
    GoSub Show          ' Show lies after the loop; the loop goes on afterwards
Next
```

If the subroutine never returns (it jumps elsewhere with `GoTo` and the
procedure goes on), the array or lock is held until the procedure ends.

## How it is built

- `SourceParser.ParseStatement` makes a `GoSubNode` (the label is its name, as
  for `GoTo`) or a `ReturnNode`. `ExpressionBinder.BindBranch` finds the label.
- A procedure that has `GoSub` or `Return` gets 64 cells in its frame
  (`NativePlanning.ReturnSiteFrameCells`): one counts the `GoSub`s that have
  not returned, the others hold two of them each, as the number of the
  `GoSub`'s node. Nothing is allocated, so nothing can fail but the count.
- `NativeControl.TryEmitSubroutine` writes both statements. `GoSub` adds its
  number and jumps to the label. After it comes a block of its own that jumps
  to the next statement. `Return` takes the last number and selects that block
  with a `switch` over the `GoSub`s of the procedure.
- The count of a `For Each` or `SyncLock` is one more frame cell
  (`NativeFrames.HoldsSubroutineCall` tells which constructs have one).
  `NativeControl.TryCountSubroutineCall` adds one at the `GoSub` and takes one
  off in the block after it; `NativeFrames.TryLeaveConstructs` tests it.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `GoSub` to a label the procedure does not have (also a label of another procedure, or the name of a procedure) | 0/12/10 |
| `GoSub` without a label | 8/2/2 |
| `GoSub` with anything after the label, `Return` with anything after it | 8/2/3 |
| `GoSub` or `Return` as the name of a variable | 8/3/4 |
| `GoSub` or `Return` outside a procedure | 8/3/37 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/gosub/check.ps1 -CompilerExe <UBE.exe>
```

It builds five programs of a class and a module, unoptimized and optimized,
and requires each to return 42 (each returns the number of its first failing
check otherwise). The expected values of the checks that VB6 can run are the
ones the VB6 probe gave. It then checks that ten programs stop the build with
the expected reason and location and write no output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/gosub/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 60 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 127 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
