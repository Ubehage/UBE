# Collector algorithm gate

This gate tests the collector algorithm in `ManagedMemory.bas` by itself. The
collector finds the managed allocations that the program can still reach and
releases the others.

## How to run

```powershell
powershell -NoProfile -File runtime/tests/managed-text/collector-check.ps1 -CompilerExe <qualified UBE.exe>
```

The script also takes `-Clang <path>`; the default is
`C:\Program Files\LLVM\bin\clang.exe`.

## How it works

The gate compiles the production `ManagedMemory.bas`. In place of the native
`ManagedPrimitives` it uses a snapshot adapter written in ordinary UBE, which
exists only for this test. So the gate checks how the algorithm walks the
graph and what it decides on an error, without the native runtime. The adapter
and its graph storage are never installed as program support.

## What it checks

Unoptimized (O0) and optimized (O2), the gate asserts the exact allocations
that survive and the exact numbers of releases for:

- a cycle of 100 nodes that has a root, duplicate roots, and a cycle of 28
  nodes that nothing refers to;
- removal of a root, and a second pass that has nothing to do;
- a failure of the workspace, of reading an edge, or of a late enumeration of
  allocations: nothing is swept;
- recovery after marks were set in part;
- storage is kept when the simulated native release fails;
- the status of a round that was joined, without a second `EndCollection`.

It also checks:

- how an error is published by an explicit collection and by an opportunistic
  one, including an opportunistic failure that the pass owns;
- an edge that is not zero and not valid is rejected before sealing;
- the adapter rejects the release of a snapshot while the workspace is still
  leased;
- an owned pass, successful or failed, retires its workspace before
  `EndCollection`. A joined pass does not own a workspace and does not release
  one.

Negative controls, both required at both levels:

- A changed expected number of releases must make the gate fail.
- With the production retirement call removed, the program must exit 1.

## What it does not cover

This gate gives evidence for the algorithm only. Real precise roots, native
release, allocation pressure and retry, stopping the threads, barriers and
`String` storage need the native integration acceptance gates in
`compiler/TEXT-SUPPORT.md`.

## Record

- The command passed with the second self-build compiler from rebuild
  `30c8f236`. Evidence:
  `%TEMP%\ube collector algorithm 23f188b9-40f6-4e17-beea-8c041ac38600`.
  This run was made before workspace retirement and its negative control
  existed.
- With workspace retirement, the same command passed at O0/O2 in
  `%TEMP%\ube collector algorithm 80fbfd8d-4336-4e4d-9c25-13201e10ec4d`.
