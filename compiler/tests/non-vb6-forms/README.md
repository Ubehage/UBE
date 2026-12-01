# Forms that are not Visual Basic 6

UBE accepts what Visual Basic 6 accepts (`lang-doc/UBE-language.md`, section 2).
Section 6 of that document lists forms the compiler used to accept that VB6 does
not have. This record covers the ones removed on 2026-12-01.

## What was removed, and what to write instead

| Removed | Write instead |
|---|---|
| `Dim Count As Long = 42`, also at module level and with `Private`/`Public` | `Dim Count As Long` and `Count = 42`. They may share a line: `Dim Count As Long: Count = 42` |
| `If A IsNot B Then` | `If Not (A Is B) Then` |
| `Exit Loop` (left the outermost loop) | `Exit Do` or `Exit For` for the nearest loop of that kind; `GoTo` a label after the loops to leave several |
| `Exit While` | `GoTo` a label after `Wend`. As in VB6, `While … Wend` has no exit statement |

A `Const` still has its value in the declaration, as in VB6.

`IsNot` is no longer a reserved word, so it can be used as an ordinary name.

`Exit Do` leaves the nearest `Do … Loop`, also from inside a `While … Wend` that
the `Do` contains. `Exit Do` inside a `While … Wend` with no `Do` around it is an
error, as in VB6.

## Yes/no library results are Boolean

These results were `Long` 1 or 0 and are now `Boolean`
(`UBE-language.md`, section 3.2):

| Procedure | Library module | `True` means |
|---|---|---|
| `Wait(Id, Timeout)` | `ThreadPrimitives` | the thread finished |
| `RequestStop(Id)` | `ThreadPrimitives` | the thread was running and was asked to stop |
| `CollectGarbage()` | `Memory` | storage was released |
| `TryEnter(Identity)` | `ObjectPrimitives` (used by `SyncLock`) | the lock was taken |

The native runtime still answers 1 or 0. The procedure that the compiler writes
for each of these declarations turns that into `True` or `False`
(`compiler/llvm/templates.json`: `IntrinsicThreadWait`,
`IntrinsicThreadRequestStop`, `IntrinsicMemoryCollect`,
`IntrinsicMonitorTryEnter`; in the seed, `SourceEmitter.EmitThreadIntrinsic`'s
handling of `thread.wait` and `thread.requeststop`).

`ManagedMemory.Collect`, the collector the runtime calls, keeps its `Long`
result. It is support code that a program does not call: the runtime calls it
and passes its work value on, and several tests carry their own copy of its
declaration. `CollectGarbage` turns that value into the `Boolean` a program sees.

## Found and fixed on the way

- A statement after a local declaration on the same line
  (`Dim Count As Long: Count = 42`) was rejected. VB6 accepts it, and so do the
  compiler and the seed now (`ParseBody` in both `SourceParser` modules).

## Removed with the forms

Code that existed only for them:

- `NativePlanning.InitializerDependencies`, which looked for modules whose
  declaration values depended on each other, with its reasons 52
  (`DeclarationBinder.Unsupported`), 52 and 53 (`DeclarationBinder.LimitExceeded`),
  and the `Dependencies` table that was passed through `NativeLowering` and
  `NativeCompilation`. Those reason numbers are no longer reported.
- `ExpressionBinder.InitializerNode` and the places that asked whether a
  declaration had a value.
- `ManagedSupport` reason 83 (a support module with a declaration value).
- The keyword `IsNot` (`SyntaxTokens.KwIsnot`, number 145, now unused).
- The emitter's record of the outermost loop and of the nearest `While`
  (`NativeEmission.EmissionState`), and the same in the seed.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A variable declaration with a value | 8/2/46 |
| `Exit Loop`, `Exit While` | 8/2/19, the existing "Exit does not name the procedure kind" |
| `Exit Do` with no `Do` around it, `Exit For` with no `For` around it | 8/2/18, unchanged |
| `A IsNot B` | a syntax error at `B`: `IsNot` is read as a name |
| `Wait`, `RequestStop`, `CollectGarbage` or `TryEnter` declared with a result that is not `Boolean` | 0/3/5, the existing "declaration does not match its role" |

## Test

```powershell
powershell -NoProfile -File compiler/tests/non-vb6-forms/check.ps1 -CompilerExe <UBE.exe>
```

It builds and runs seven programs that use the VB6 forms and the Boolean
results and requires each to return 42, and checks that ten programs using the
removed forms stop the build with a located message and write no output file.

The loop tests in `../loop-control/` and `../object-monitors/` were rewritten to
leave loops with `Exit Do`, `Exit For` and `GoTo`. They still check what they
checked before: locks, `For Each` leases and managed locals are released on the
way out, and loop variables keep their values.

## Record (2026-12-01)

All four steps were run on one unchanged source tree, in this order.

1. Build from VB6, with the rebuild comparison:

   ```powershell
   powershell -NoProfile -File bootstrap/tools/build-from-vb6.ps1 -Destination "$env:TEMP\ube-nonvb6-d" -Verify
   ```

   Passed. The compiler built by the seed and the compiler it then built of
   itself produce byte-identical LLVM (SHA256 `7608EB5B…FFD13B33`), and their
   executables differ only in the COFF time stamp.

2. This folder's gate, against that compiler: passed, 50 assertions.

3. `bootstrap/tests/self-hosting/check.ps1`: passed, 1012 assertions.

4. Every gate:

   ```powershell
   powershell -NoProfile -File bootstrap/tools/run-gates.ps1 -CompilerExe "$env:TEMP\ube-nonvb6-d\compiler\UBE.exe" -BootstrapExe "$env:TEMP\ube-nonvb6-d\seed\UBE-Bootstrap.exe" -Output "$env:TEMP\ube-nonvb6-gates-final"
   ```

   119 gates passed. Three failed, the same three that failed before this work
   and that `../../Roadmap.md` names:
   `bootstrap/tests/concurrent-compilation/check.ps1`,
   `compiler/tests/debug-capability/check.ps1` and
   `runtime/tests/managed-text/support-install-check.ps1`. The remaining 26
   scripts are helpers or need input from another gate and are not run.

Not checked: the public manual in `docs/` still shows the removed forms. It is
rewritten under the roadmap item "Update the documentation website".

Seen on the way, not caused by this work:

- A program whose only use of the library is a declaration of
  `Memory.CollectGarbage`, with no `String`, array or object anywhere, fails to
  build with 0/9/62 at 1:1. The compiler before this work does the same.
- `compiler/tests/ide-context/loading-check.ps1` failed once
  (`loading-o2-control0` returned 4) and passed on the next run and in the
  final run above. Cause not found.
- `std-lib/tests/floating-point/power.ps1` line 90 replaces the text
  `Dim FractionBytes As Long = 8`, which was already absent from the library,
  so that replacement does nothing.
