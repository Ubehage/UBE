# Loops, `For Each` and the clean-up of locks

This is the record of the loop work finished on 2026-11-27: `Exit Loop`,
`While … Wend`, counted `For … Next`, `For Each` over an array, and the
automatic clean-up of `For Each` and `SyncLock` state when control leaves
them. Class references and `SyncLock` were built with it because `For Each`
and the clean-up need them; their own record is
[tests/object-monitors/README.md](tests/object-monitors/README.md).

The language rules are in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md): `Exit Loop` is
section 3.12, other loops are as in VB6 (sections 2 and 6), `SyncLock` is
section 3.2, and a failed loop condition or a failed opening line is section
3.4.

**Removed:** `Exit While` was built with this work. It is not VB6 and not
part of UBE. It was removed from the compiler and the seed; the record is
[tests/non-vb6-forms/README.md](tests/non-vb6-forms/README.md).

Words used here: the *seed* is the VB6-built bootstrap compiler. A *frame* is
the storage of one call of a procedure. *O0* and *O2* are the unoptimized and
the optimized build.

## `Exit Loop`

`Exit Loop` is not in the compiler today. It was built and verified as
recorded here, then removed on 2026-12-01 in commit `9792834` because the
language definition wrongly listed it as not part of UBE. It is to be put
back (`lang-doc/language-spec.md` section 3.12).

The implementation that was verified is in commit `966b7a9`. Since the
removal the compiler reports `Exit Loop` as 8/2/19, and the tests named in
this file leave loops with `Exit Do`, `Exit For` and `GoTo`
([tests/non-vb6-forms/README.md](tests/non-vb6-forms/README.md)).

### What was built

The seed and the compiler parsed, bound and emitted `Exit Loop` inside `Do`,
`While` and counted `For` loops. The compiler also did so inside `For Each`.

- `Exit Loop` leaves the outermost loop that encloses it in the text of the
  procedure, across all four kinds of loop and through blocks that are not
  loops (`If`, `SyncLock`).
- It acts on the current call only. A loop in the calling procedure keeps
  running, also when the procedure calls itself.
- `Exit Do` and `Exit For` are unchanged: each leaves the nearest loop of
  its kind.
- `Exit Loop` outside every loop is refused when the program is built. The
  compiler's parser reported it as 8/2/18, the same number as `Exit Do`
  without a `Do` and `Exit For` without a `For`
  (`If S.DoDepth + S.WhileDepth + S.ForDepth = 0 Then Reject T, S, D, 2, 18`
  in `SourceParser.bas` before commit `9792834`). The seed's message was
  "Loop exit requires an enclosing loop".
- The exit runs nothing more of any loop body, no increment of a counted
  `For`, and no loop condition.
- Every `For Each` and every `SyncLock` that the exit leaves is closed, as
  described under "State that belongs to a construct" below. A `SyncLock`
  around the outermost loop stays held.
- Variables of the procedure keep their values. A resource the program
  opened itself (a file) stays open.
- `Err` is not changed by the exit.

How the target was found: the emitter chose the continuation of the
outermost loop by the depth of nesting while it emitted, apart from the
loop's label. Label zero is a valid target: it is the return from the
procedure, for a loop that is the last statement. All of this state belonged
to the emission request. Nothing searched the callers at run time and there
was no global loop state.

### What verified it

The commands, results and evidence are under "Verification" below; they ran
on the compiler that had `Exit Loop`. Requirement by requirement:

| Requirement | Evidence on compiler 68e264aa |
|---|---|
| Outermost loop across `For`, `For Each`, `Do` and `While` | Fixtures with all four kinds, and `For Each` over numbers, `String`, `Variant`, records and objects, pass at O0/O2 with changed-expectation and escaping-failure controls. |
| Blocks between the loops that are not loops | `do-control` keeps the continuation of its enclosing `If`. `locks.MixedExit` keeps the outer `SyncLock` while it closes the inner one; an observer checks the exact busy results and the number of releases. |
| The current call only, also with recursion | `RecursiveExit(4)`, `NestedCall(4)` and a recursive `For Each` return 5. The `RecursiveLocks` observer checks depths 5,4,4,3,3,2,1 and exactly seven releases; the caller keeps its lock and `Err` 75. |
| Wrong placement, and exits by name | The diagnostic gates keep the output file that was there and build again after a correction. Nested `Exit Do`, `Exit For` and (then) `Exit While` require the outer loop to go on. The lease and lock gates show the clean-up for exits by name. |
| Increments and conditions are skipped | Values of whole-number and floating counters, the number of calls of `Do` and `While` conditions, and the values of loop variables in mixed loops show that the exit runs no more of the body, no increment and no test. |
| Managed values stay correct | `Retained(3)` keeps the procedure's strings and arrays usable through a collection and a resize. The lease check requires 1→2→1→0 kept arrays and, before the real release, bounds 0/-1, no storage, no owner and index 0. |
| Locks are released | `MixedExit` sees inner worker phase 1 and kept outer worker phase 2. `ReentrantExit` checks depths 2 then 1. The failure and return tests show one final clean-up, no second try of a release, and a later lock that succeeds. |
| The program's own resources are kept | `resource-control` keeps its file open, writes after `Exit Loop` and closes the file itself. The harness requires the file bytes 41,42. |
| Ordinary flow and failures | `Err` 17 survives `Exit Loop`. A failed header, conversion, allocation or release leaves the unfinished destination unchanged, and the failed value is not used. |
| Nothing else broke | The rebuild comparison, 518 common assertions on each self-build, the concurrency gate and 340 package assertions pass ("Regression gates" below). |
| The manual | All 32 example runs, the structure check and 13 navigation groups pass ("The manual" below). |

The programs that had to be refused, with the line and column the test
required (in the test's generated source file):

| Case | Gate | Source | Place |
|---|---|---|---|
| `outside-loop` | `loop-control/check.ps1` | `Exit Loop` in a `Function` with no loop | 3:6 |
| `caller-loop` | `loop-control/check.ps1` | `Exit Loop` in a `Sub` with no loop; the `Sub` is called from inside a `Do` loop of `Main` | 3:6 |
| `after-loop` | `loop-control/check.ps1` | `Exit Loop` after a finished `Do … Loop` | 6:6 |
| `exit-without-loop` | `loop-control/construct-diagnostics.ps1` | `Exit Loop` inside a `SyncLock` with no loop around it | 5:6 |
| `exit-after-each` | `loop-control/construct-diagnostics.ps1` | `Exit Loop` after a finished `For Each`, while the `SyncLock` around both is still held | 9:6 |

The gates that named `Exit Loop` directly:

- `loop-control/construct-diagnostics.ps1` refused the two cases above at
  their exact place in the source, kept the output file that was there,
  accepted the program after one correction and built again without leftover
  staged files. Since commit `9792834` these two cases use `Exit Do` and
  `Exit For` in place of `Exit Loop`.
- `loop-control/foreach-lease-check.ps1` checked the ledger of kept arrays
  at these places: nested `For Each`, the nearest `Exit For`, `Exit Loop`, a
  failed boxing without a handler, handlers outside and inside a `For Each`,
  and `String` arrays with a negative lower bound.
- `loop-control/foreach-check.ps1` included a recursive `Exit Loop`.
- `object-monitors/cleanup-check.ps1` checked where locks are released
  across `Exit Loop`, with enclosing locks, inside handlers, after a failed
  header and at the return of a recursive call.

## What the compiler does

### Loop kinds

| Loop | Seed | Compiler |
|---|---|---|
| `Do … Loop`, with every form of condition | yes | yes |
| `While … Wend` | yes | yes |
| `For … Next` with a whole-number counter | yes | yes |
| `For … Next` with a `Single` or `Double` counter | no | yes |
| `For Each` over an array with one dimension | no | yes |

`Exit Do` and `Exit For` leave the nearest loop of that kind. The seed and the
compiler share one parsing routine and one emission routine for `Do` and
`While`; the two keep different syntax kinds.

### Counted `For`

- The start value, the end value and the step are each worked out once, in
  the order they are written, before the counter gets its start value.
- The end value and the step are kept in the frame, so they survive calls
  and recursion in the body.
- The increment is checked. When it overflows, the counter keeps its value.
- `Exit For` skips the increment. `Exit Loop` did too.
- A field of a record may be the counter. One `Next` may close several loops
  (`Next inner, outer`).
- An element of an array as the counter is refused. So is a counter that an
  enclosing `For` already uses.

A difference from VB6: VB6 works out the end value and the step before the
start value (`tests/loop-control/vb6-order-probe.ps1` shows it). The compiler
works them out in the order written.
`../lang-doc/language-spec.md` does not list this difference.

### `For Each`

- The array is evaluated once. The loop keeps the array's storage itself,
  not a copy of the elements, until the loop is left.
- The elements may be numbers, `String`, `Variant`, records or objects. An
  element is boxed into the loop variable. When boxing fails, `Err` is 7, the
  loop variable keeps its earlier value and the body does not run for that
  element.
- At the end of each round the index is compared with the upper bound first
  (`icmp sge i64`, signed) and advanced only when it is below it. So the
  index cannot wrap at the largest value (`NativeControl.TryEmitEach`).
- When the loop has run to its end, its variable holds nothing, as in VB6.
  When the loop is left with `Exit For`, the variable keeps the element
  (`NativeControl.EmitEachFinished`; record:
  [tests/untyped-declarations/README.md](tests/untyped-declarations/README.md)).

### State that belongs to a construct

A `For Each` owns the storage it keeps and a `SyncLock` owns the lock it
took. This state lies in the frame of the call.

- When control arrives at a statement outside such a construct, the
  constructs that were left are closed in reverse order of nesting. The
  enclosing ones stay open.
- Each `SyncLock` keeps the object it evaluated and a separate flag that says
  the lock was taken. A lock that was not taken is never released.
- A jump into the body of a `SyncLock` runs source statements only when the
  lock is held.
- A failure inside the clean-up itself becomes one controlled failure of the
  procedure. It does not enter the source's error handlers again, and a
  release that failed is not tried again when the procedure ends.
- Releasing a lock that is held allocates nothing and cannot fail.
- All of this belongs to one emission request. Nothing searches the callers
  at run time and there is no global loop state.

A variable declared with `Dim` inside a loop belongs to the procedure. Leaving
the loop does not clear it. A resource the program opened itself, such as a
file, is not closed by leaving a loop.

### Class references

- A class type is known by its name. A variable of a class holds one managed
  reference, not a copied record.
- When an `Object` is boxed into a `Variant`, the box keeps the real class.
- An `Empty` `Variant` converts to a reference to nothing. `Null`, or a boxed
  value of another kind, is a controlled failure and the destination is not
  changed.
- `DeclarationBinder.TryBuildIndex` registers class files as containers
  beside modules, and `NativeLowering` emits the start-up wrapper of each
  class file.

Class members are recorded in [CLASS-MEMBERS.md](CLASS-MEMBERS.md).

## Decisions

- **Order of evaluation in a counted `For`:** as written, start, end, step.
  Reason given at the time: the earlier specification had a left-to-right
  rule. See the difference from VB6 above.
- **Clean-up belongs to the construct, not to the loop statement.** Any way
  out of a `For Each` or a `SyncLock` (an exit statement, `GoTo`, a failure,
  the end of the procedure) closes it once.
- **No stack probe.** Four procedures of the compiler had frames above one
  page (4 KB) in an O0 build, which needs the helper `__chkstk` that the
  runtime does not have: `BindCall` 5928 bytes, `BindAssignment` 5752,
  `NativePlanning.PlanNodes` 4104 and `NativeFrames.EmitFrame` 4704. They
  were split into smaller procedures (2072, 920, 1656 and 2160 bytes; the new
  helpers are 1224 to 3856 bytes). The checks and the order of evaluation are
  unchanged. No probe was switched off and no shim was added. Evidence:
  `ube compiler frame verification 21b68fb7-4a5b-4d03-b7dc-4ffd10d01091/corrected-o0.s`.
- **The seed stays small.** The seed keeps its scalar profile. The compiler's
  own source uses only what the seed accepts.

## Verification

All of this was run on 2026-11-27, on the compiler that had `Exit Loop` and
`Exit While`. The fixtures left loops with `Exit Loop`. After the removal the
fixtures were rewritten and every gate was run again on 2026-12-01; that run
is recorded in
[tests/non-vb6-forms/README.md](tests/non-vb6-forms/README.md).

Evidence directories are under `%TEMP%`. Commands are run from the repository
root.

### The compiler that was checked

`bootstrap/tests/self-hosting/rebuild-check.ps1` passed in
`ube compiler rebuild 68e264aa-a894-4b53-83cc-6ebf408cd931`. The two fresh
builds took 34524 and 34268 ms. Source and assets match, the LLVM of both is
byte-identical (SHA256
`2F55A135405F0E23696CC95822EED065EE562DB9D4F406D6ECCF1817254E9B65`), and the
executables differ only in the COFF time stamp. Its `generation-2/UBE.exe`
has SHA256
`B552033397CAAEA7A86FAF2F541A47F11318F0C1CC04C85F4905D998809A65DC`. The gates
below used that executable as `<UBE>`.

### Loop gates

Each script is run with `rtk proxy powershell -NoProfile -File` and
`-CompilerExe <UBE>`.

| Script under `compiler/tests/` | Result | Evidence directory |
|---|---|---|
| `loop-control/check.ps1 -Counted -Floating -Managed -Resources` | 24 native executions and 15 rejections | `ube loop control 92d5640f-421c-4a30-91fd-83b004305a80` |
| `loop-control/counted-boundaries.ps1` | 4 native and 6 diagnostic/recovery cases | `ube counted boundaries 371acfc0-173c-4cfe-96b8-77b8f8a91b83` |
| `loop-control/helper-failure-check.ps1` | 10 injected helper failures | `ube loop helper failure bfd6f88e-f80f-43f4-98ea-82daa2698a6e` |
| `loop-control/foreach-check.ps1` | 10 native controls | `ube foreach control 39fd1376-dc9d-469d-acab-7108cf0f5881` |
| `loop-control/foreach-lease-check.ps1` | 14 ownership/root controls | `ube foreach lease check 3dc30e7c-b0a5-45c2-b667-9d05f98953b1` |
| `loop-control/foreach-failure-check.ps1` | 8 failed-value controls | `ube foreach failed values dd67b90f-1204-46de-95a3-99cff1261ba3` |
| `loop-control/foreach-syntax-check.ps1` | 6 diagnostic/recovery cases | `ube foreach syntax fca74f75-22c5-4585-b9a4-ef88b55dac72` |
| `object-monitors/admission-check.ps1` | 13 admission cases | `ube class admission 272859cc-813e-46af-8c1c-c44e5639918c` |
| `loop-control/construct-diagnostics.ps1` | 7 diagnostic/recovery cases | `ube construct diagnostics bc55725e-e667-4124-9b74-03ca6460a100` |

After a test of `Exit While` was added (two nested `While` loops with a `Do`
between them: the exit must leave the inner `While` and the outer body must
run twice):

- `rtk proxy powershell -NoProfile -File compiler/tests/loop-control/check.ps1 -CompilerExe <UBE>`: seven rejections and eight O0/O2 positive/negative executions pass, evidence `ube loop control 6884158a-640b-41c8-87a4-cf5be1fce47a`.
- `rtk proxy powershell -NoProfile -File compiler/tests/loop-control/helper-failure-check.ps1 -CompilerExe <UBE>`: all ten injected escaping-failure controls pass, evidence `ube loop helper failure b6efe30d-f2bf-4f28-b997-bddedf25b9f2`.

What each requirement was checked with is in the table under "`Exit Loop`"
above. Further points:

- A fixture cannot pass by being skipped: `helper-failure-check.ps1` injects
  `Err.Raise 47` into a helper and requires the fixture's own non-zero result
  at O0 and O2.
- `foreach-lease-check.ps1` wraps the real snapshot and drop calls that the
  compiler emitted and keeps their behaviour. It has controls with a wrong
  balance and a wrong root, which must fail.
- `foreach-failure-check.ps1` injects a failed boxing in the first and in
  the second round, without a handler and with one, at O0 and O2. It checks
  `Err` 7, the number of times the body ran, that the loop variable kept its
  earlier value, and that nothing was written to standard error. A real
  refusal of memory is tested by the runtime's `Variant` storage gate.
- `construct-diagnostics.ps1` had seven cases in the recorded run: a
  `For Each` variable that is a plain number, a `Next` that does not match,
  a `Next` that crosses a `SyncLock`, a wrong end of a `SyncLock`,
  `Exit Loop` inside a `SyncLock` with no loop around it, a `SyncLock` on a
  value that is not an object, and `Exit Loop` after a finished `For Each`
  while the `SyncLock` around it is still held. Today the two `Exit Loop`
  cases are written with `Exit Do` and `Exit For`
  (`tests/object-monitors/README.md`).

Limits of this evidence: the lock observer checks six chosen objects and real
contention. The managed-value checks show that values stay usable, not when
storage is released.

### Locks and class references

| Script under `compiler/tests/object-monitors/` | Result | Evidence directory under `%TEMP%` |
|---|---|---|
| `reference-check.ps1 -CompilerExe <UBE>` | 6 O0/O2 runs | `ube object references 47e66ae3-d4e9-4df7-a7b3-08182d6ba72d` |
| `lock-check.ps1 -CompilerExe <UBE>` | 6 O0/O2 runs | `ube object references a6c0bff0-6f37-4b0a-8658-4d7f5e9479f5` |
| `cleanup-check.ps1 -ProgramIR <locks evidence>/locks-O0-positive.ll` | 4 O0/O2 runs | `ube source monitor oracle 90000466-1440-4013-a042-6f204b6025a9` |
| `retirement-check.ps1 -CompilerExe <UBE>` | 8 O0/O2 runs | `ube retirement failure 4c1224dc-b5cc-45ec-a979-ed0a1dfc340b` |

The statement and return oracles of the retirement check are
`ube source monitor oracle f2176b11-3b2e-4b0a-8fa6-efe490583524` and
`ube source monitor oracle 06b296f6-fc5b-4bea-b809-8fb649aca200`. Paths,
source hashes and what is not covered are in
[tests/object-monitors/README.md](tests/object-monitors/README.md).

The runtime's own gate for objects and locks, without the compiler:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/object-monitors/check.ps1
```

Evidence: `%TEMP%/ube object monitors f38a2a03-a3c1-43c2-a6d4-b1fde4e59fcf`.
At O0 and O2, three runs each check object allocation, the failure for
`Nothing`, re-entrant ownership, the roots of owner and waiter, the meeting
with the collector, release and acquire, and that `Err` is kept. Clearing the
depth on the inner release makes the check fail, as it must. The collector
callback in this test does nothing, so the gate does not show reclamation.

### The seed

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/loop-control/check.ps1 -CompilerExe <bootstrap> -Counted
rtk proxy powershell -NoProfile -File compiler/tests/loop-control/counted-boundaries.ps1 -CompilerExe <bootstrap>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1
```

Passed in `ube loop control 30ce4b80-7914-4835-8d45-27983d18e2b8` and
`ube counted boundaries 68ef56de-9538-4e7c-9c07-ed3ca9e552c2`, with the seed
`%TEMP%/ube source scanning d79863ff-efbd-40d4-ab9e-6f6637d33bd4/build/UBE-Bootstrap.exe`.
The seed built from the final sources passed all 90 source-scanning groups in
`ube source scanning 0c4aedea-2c28-449d-8870-179595af913a`.

`compiler/tests/loop-control/vb6-order-probe.ps1` passed its VB6 trace oracle
293919 in `ube vb6 loop order 0d379df1-9366-4ab8-b999-471fdec86006`.

### Regression gates

- Common conformance: the second self-build passed all 518 compiler-only
  assertions in `ube compiler conformance c2db950e-ea62-431e-bdcc-d3e8ab45835b`
  (`bootstrap/tests/self-hosting/check.ps1 -CompilerExe <68e264aa generation-2/UBE.exe> -CompilerOnly`),
  and the first self-build in
  `ube compiler conformance d3734aab-c932-423a-a23b-4ab9237472bd`. The seed's
  assertions were not run again with these two: they come from the full
  1004-assertion run `ube compiler conformance 2564cada-70ed-459e-819a-596ab0fe4f90`
  on the compiler before the frame split, with the same seed.
- Concurrent compilation:
  `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <0c4aedea seed>`,
  evidence `ube concurrent compilation 5ad82366-ee4e-466c-a814-c8cff1c72129`.
  It includes a real 30.824-second backend time-out followed by recovery.
- Package sources:
  `rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
  passes all 340 assertions, evidence
  `ube self-host sources d5597e89-91f3-48ea-b1bb-ff9f29c8e5ad`.

### The manual

- `rtk proxy powershell -NoProfile -File docs/assets/tools/check-loop-examples.ps1 -CompilerExe <UBE>`
  passes all 32 extracted example runs. Evidence:
  `ube loop examples c4a66fcb-edea-43ba-a84b-1b9c9c534e85/report.json`, with
  O0/O2 positive 6/negative 7 results for For, Next, Step, While, Wend, Each,
  New and SyncLock.
- `rtk proxy powershell -NoProfile -File docs/assets/tools/validate-docs.ps1`
  passes 278 HTML files, 4793 local links/assets/anchors and 191 word pages.
  13 navigation-logic groups pass.
- Not verified: how the pages look in a browser. The browser tool was not
  available.

## Not covered

- Collection objects in `For Each`.
- A complete `Variant` library.
- Forms and controls.
