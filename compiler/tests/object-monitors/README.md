# Class admission, object references and SyncLock

These gates cover class modules as far as an empty class goes: that the
compiler accepts a `.cls` file, that object references work, and that
`SyncLock` takes and releases the lock of an object (its monitor). They do
not cover user lifecycle procedures (`Class_Initialize`, `Class_Terminate`),
forms, controls or `Unload`. Fields, methods and `Me` are in
[`../class-members`](../class-members/README.md).

O0 and O2 below mean a build without and with optimization. Every script
prints the temporary folder that holds its evidence.

| Script | Checks |
|---|---|
| `admission-check.ps1` | The compiler accepts or refuses class sources. It compiles only. |
| `reference-check.ps1` | Object references, in a program that runs. |
| `lock-check.ps1` | `SyncLock`, in a program that runs. It calls `reference-check.ps1 -Locks`. |
| `cleanup-check.ps1` | The exact order and number of lock releases, with an observer added to the LLVM text of the lock program. |
| `retirement-check.ps1` | What the generated code does when the release of a lock fails. |

## Admission

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/admission-check.ps1 -CompilerExe <UBE.exe>
```

The default gate has 13 checks. Each one only emits LLVM; nothing is run, so
the gate says nothing about construction, locking or clean-up.

Must be accepted:

- an empty class, and one with `Option Explicit`;
- the class named with its package (`Probe.Gate`);
- `Class` used as the name of an ordinary variable;
- a class with a field, and a class with an ordinary method.

Must be refused, at the exact place, with the earlier output file unchanged:

- the package written twice (`Probe.Probe.Gate`), and a module that has the
  name of the package: at the declared name, because the parser's node for a
  variable starts at the name. The place is `3:5` in the script today; it was
  `4:5` when the runs below were recorded;
- a class header in a `.bas` file, and a module header in a `.cls` file;
- a class and a module with the same name: `E_LOAD`, operation/code/reason
  `8/3/1`, at the start of the source (`1:1`);
- `Class_Initialize` and `Class_Terminate`, which are not built yet:
  `E_COMPILE`, `0/8/50`.

Two switches:

- `-ReferencedPackages` adds a case with a class from a referenced package.
  It is for use when that is implemented. It is not part of the default gate
  and of no result recorded here.
- `-AdmissionBaseline` runs one check only: the compiler must refuse a `.cls`
  file at `Probe.UBE:5:1` with `E_LOAD` and leave the output unchanged. It
  describes a compiler from before classes were built, and only such a
  compiler passes it.

## References and locks

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/reference-check.ps1 -CompilerExe <UBE.exe>
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/lock-check.ps1 -CompilerExe <UBE.exe>
```

Each gate makes six native runs: at O0 and O2, the unchanged program (exit
0), the program with one expected value changed (exit 1), and the program
with a helper failure that escapes (exit 90). Processes and the wait for
worker threads have time limits. An exit code must be present and standard
error must be empty.

`references.bas` covers: real construction, two references to one object,
`Nothing`, `ByVal` and `ByRef`, results returned through recursion, and
failed assignments.

`locks.bas` covers:

- locks mixed with loops;
- a lock that was left and a lock around it that is still held;
- a thread taking a lock it already holds;
- the lock object worked out once only, and the variable that named it
  assigned again inside the block;
- a collection while worker threads wait;
- leaving a lock through the end of the procedure, `GoTo` and an exit from a
  named loop;
- a `SyncLock` line that fails with no handler;
- handlers inside and outside the lock, and `Err` kept;
- `Err.Raise` directly in the procedure that holds the lock: it does not go
  to that procedure's own handler, and the lock is released before a caller
  handles the error.

How the programs keep a failed test from passing unseen:

- The entry procedure sends an unexpected failure to exit 90.
- A helper result is set to False first and tested in an assertion of its
  own.
- A wait stores a marker value first, also inside a running handler.

This matters because a failed `If` condition simply counts as False and the
program goes on.

A flag set when a worker starts, and a wait with a time of zero, do not prove
that the worker reached the lock before a check. They only add to what the
clean-up observer below establishes.

## Clean-up observer

The lock runs that pass write the LLVM text that this gate needs:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/cleanup-check.ps1 -ProgramIR <locks-positive.ll>
```

`cleanup-oracle.ll` wraps the real functions that allocate an object, take a
lock and release it. It does not change their results. It follows the first
six objects constructed and the main thread. It learns through handshakes
with time limits whether a worker really found a lock busy. It checks how
deep and how often locks are released, and markers that show where the
source went on.

This tells apart: an outer lock that is kept, a lock owned inside a handler,
clean-up after a failed `SyncLock` line, and a caller's lock across recursive
calls. For the recursive case the release depths must be `5,4,4,3,3,2,1`, so
the caller keeps its lock until its own block ends. The control changes the
expected final number of releases.

`locks.bas` and the observer depend on each other. Change them together when
the order of construction changes, or one of the control-flow assertions that
are marked in the source.

## Failed release

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/retirement-check.ps1 -CompilerExe <UBE.exe>
```

`retirement-failure.ll` puts a helper in place of the release. The helper
does the real release first. Then it restores only the slots that record the
clean-up and fails with `Err` 5. So no lock is really left held, and the
compiler's failure path still runs.

Two source paths are tested: an ordinary `End SyncLock`, and `Exit Function`
from inside a held lock. In both:

- the failure does not go to the handler of the procedure that held the lock;
- it goes to the caller, and the value the caller was assigning is unchanged;
- `Err` is 5;
- the final clean-up of roots runs exactly once;
- a release that was taken is never tried again;
- the caller can afterwards take the same real lock.

The gate makes eight runs: two source paths, O0 and O2, the unchanged
expectation (exit 0) and a changed final count (exit 99).

## Record

The compiler was the one in
`ube loop dependencies compiler d6c55de7-ddcd-40f9-9101-019142785421`
unless a row names another. The evidence folders are under `%TEMP%`.

| Gate | Result | Evidence |
|---|---|---|
| `admission-check.ps1 -AdmissionBaseline`, with a compiler from before classes were built | Passed | `ube class admission 39d24e00-0a90-4668-8960-9705a3ed8410` |
| `admission-check.ps1`, with the compiler package `ube loop dependencies compiler 934baae7-b163-4a48-a77c-febfa45bdcb2` | All 13 default checks passed | `%TEMP%/ube class admission 54249d09-6d54-4fb7-a372-d85d41ec5778` |
| `admission-check.ps1` | All 13 default checks passed | `ube class admission b254967b-6c40-4ff5-a8b7-875969033a1b` |
| `reference-check.ps1` | Six native runs passed at O0/O2: exit 0, changed expectation exit 1, escaping helper failure exit 90 | `ube object references 923d86a6-9917-4e9f-8004-4b6750e5eb63` |
| `lock-check.ps1` | The same six runs passed | `ube object references 5741bf8b-836e-45a0-9551-7336a564f9d0` |
| `cleanup-check.ps1` | Passed at O0/O2 with positive exit 0 and negative exit 99 | `ube source monitor oracle a13f3d93-2eca-4919-9131-d1c1be11be85` |
| `retirement-check.ps1` | All eight runs passed | Source: `ube retirement failure cc03b98f-3d4d-4e4d-8131-aff4e58e6f4a`. Native: `ube source monitor oracle f064c90e-34b2-422f-a5b4-57d1122b7241` for `End SyncLock` and `ube source monitor oracle 8a7dd19d-f6c6-405c-8417-ff0ff3f8275d` for `Exit Function` |

The second admission run used this command:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/object-monitors/admission-check.ps1 -CompilerExe "$env:TEMP\ube loop dependencies compiler 934baae7-b163-4a48-a77c-febfa45bdcb2\UBE.exe"
```

For the clean-up observer, the lock LLVM files emitted at O0 and at O2 were
identical byte for byte (SHA-256
`0CA6711AE7430943342EB4988D9D2265C57957F75D60E7490D58E2EB03EA9362`), and the
observer was compiled with that input at both optimization levels.

### Related runs recorded here

The gate for wrong `For Each` and `SyncLock` source belongs to
`../loop-control`:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/loop-control/construct-diagnostics.ps1 -CompilerExe "$env:TEMP\ube loop dependencies compiler d6c55de7-ddcd-40f9-9101-019142785421\UBE.exe"
```

All seven cases passed: a scalar `For Each` counter, a `Next` with the wrong
variable, a `Next` list that crosses a `SyncLock` boundary, a wrong end of a
lock, `Exit Loop` inside a lock with no loop around it, a scalar lock target,
and `Exit Loop` after a finished `For Each` while the `SyncLock` around it is
still held. (A scalar is a plain value such as a number, not an object.) Each case requires: a refusal at the exact place, both when
emitting and when building; unchanged output files; a successful emission
after the fault is corrected, with identical LLVM hashes; and no publication
stage left behind. Evidence:
`%TEMP%/ube construct diagnostics ac95cc72-a9c7-4053-ae67-db1e17972db0`.
Nothing is run by this gate.

This run was made before 2026-12-01, when `Exit Loop` was removed from the
compiler (see `../non-vb6-forms/README.md`). The two `Exit Loop` cases now
use `Exit Do` and `Exit For`.

The module `NativeObjects` is part of the source package for the self-build.
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passed all 340 packaging assertions; evidence
`ube self-host sources 66079ee6-81bb-4a65-a1f2-741324b1e083`. This checks the
package of sources only, not a compiler built from it.
