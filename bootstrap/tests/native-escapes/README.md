# native-escapes gate: which storage must outlive its procedure

A procedure started on a new thread with `CallNew` can still use storage of
the procedure that started it after that procedure has returned. Escape
analysis finds such storage, so that the emitter can keep it alive on the
heap. There are two analyzers: `bootstrap/src/NativeEscapes.bas` in the
bootstrap and `compiler/src/NativeEscapes.bas` in the UBE-written compiler.
No gate compares the two. The compiler's analyzer also has owner kind 5 (an
instance) and the diagnostic reasons 55 and 92, which the bootstrap analyzer
does not have.

## What the analysis gives

The result is one array of `EscapeFact` records, one for each syntax node.

| Node | Field | Meaning |
|---|---|---|
| Declaration | `StorageEscapes` | The storage is moved to the heap, or it is a parameter that arrives with an owner. |
| Argument | `NeedsOwner`, `OwnerKind`, `OwnerIdentity` | The argument needs an owner, and which one. |

`OwnerKind` is 1 for program storage, 2 for a storage symbol, 3 for a
temporary of the call and 4 for a snapshot of the payload of an indexed
element.

- When an element of a local array escapes, the whole array is moved to the
  heap. A payload stored in place inside a frame never escapes.
- The analysis emits no pointers and starts no threads.
- The bootstrap analyzer works on the node arrays the parser kept. It has no
  node limit of its own. The node and binding counts must agree and must fit
  the actual one-based arrays.
- The symbol limit and the work limit of the graph search apply.
- Malformed input sets the count of facts to zero and leaves the earlier fact
  array unchanged.

## Capacity gate

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/native-escapes/capacity-check.ps1
```

The script does the analysis in three separate VB6 probe programs,
`capacity0.exe`, `capacity1.exe` and `capacity2.exe`. Each is built with VB6
from copies of six bootstrap modules (`HostFiles`, `ProjectLoader`,
`SourceLexer`, `SourceParser`, `SourceSemantics`, `NativeEscapes`) plus
`CapacityProbe.bas` from this folder.

- `capacity0` analyzes synthetic node graphs of 131,072, 131,073 and 180,025
  nodes. The last node is an alias used by a new thread, and it must move its
  local storage owner to the heap. The probe also checks rejection of a
  malformed count and of malformed arrays, every field of the kept facts, and
  a successful second try. It must exit with 0.
- `capacity1` is the same probe with the old node limit put back into the
  copy of `NativeEscapes.bas`. It must fail with exit code 1.
- `capacity2` is the same probe with the expected owner changed. It must fail
  with exit code 1.

Last, the script builds a new seed with VB6, from a copy of the bootstrap
project and sources and the three runtime modules its project file names. The
script only requires that this build succeeds, and prints the SHA256 of the
seed. The seed is not used for the analysis above.

Recorded result: the 2026-11-27 gate passed all three runs in `ube escape capacity
e0874b0b-5f73-44cd-8072-0af838a0162f`. The new seed it built emitted the
full compiler concurrency package, which the old node limit had rejected
(`retained-emit.stdout` and `retained-compiler.ll` in that directory).

## Allocation failures

The fault runner of the expression-binding gate accepts `-Analysis Escape`:

`rtk proxy powershell -NoProfile -File bootstrap/tests/expression-binding/allocation-check.ps1 -Analysis Escape -BootstrapExe <host>`.

It uses `AllocationProbe.bas` from this folder. Six allocation sites were
measured. Each was made to fail and was tried again at O0 and O2, with a
check of every field of the kept output and of zero live allocations after
disposal. Together with the call-depth probes, 30 checks passed. Evidence:
`ube escape allocation d27a313a-b4b2-411b-ae3d-495f2094e6b2`.
The default expression-analysis mode of the same runner passed its 48 checks
(`ube expression allocation f13a2c5c-25a2-454c-8f15-4fabcbe2b58a`).

## Records of removed scripts

Two scripts that verified the analysis have been removed. Their last recorded
runs are kept here.

- `expression-binding/check.ps1` ran assertions derived from UBE source:
  `rtk proxy powershell -NoProfile -File bootstrap/tests/expression-binding/check.ps1 -BootstrapExe <host>`.
  The 2026-11-13 run passed 70 cases and 26,561 assertions at O0/O2, including its
  mutation control. Evidence: `ube expression binding
  792736cc-6fcf-44ac-9ec9-901f089729d9`.
- `check-host.ps1` in this folder, with `HostProbe.bas`, ran the bootstrap
  analyzer against the fixture that gate kept
  (`-FixtureProject <artifacts>/escapes.UBE`). It checked the expected heap
  declarations, each owner kind, an unchanged result after a bounded
  rejection and a successful second try. Its last run passed with evidence
  `ube host escapes 0d0f0ffb-8482-43d6-ab5c-b0fbed26ed96`.

Starting real threads from source is tested by `runtime/tests/callnew/check.ps1`.
