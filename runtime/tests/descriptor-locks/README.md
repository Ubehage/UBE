# Descriptor locks that belong to a program

An array descriptor is the small record that holds the bounds of an array and
the address of its elements. The runtime protects descriptors with a table of
64 locks, called stripes. The address of a descriptor is hashed to choose its
stripe. Each program has its own table. This gate checks that table.

## How to run

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/descriptor-locks/check.ps1
```

The script takes no parameters. It builds the production runtime unoptimized
(O0) and optimized (O2) and uses real native threads.

## What it checks

- A snapshot of a descriptor that maps to another stripe completes while one
  stripe is held.
- The same descriptor address used through another program is independent.
- A different descriptor that maps to the held stripe waits until the stripe
  is released. It then returns a snapshot whose parts belong together.
- Initializing a context resets the stripe storage and reports the expected,
  larger context size.

The test finds real addresses that collide and addresses that do not, using
the production hash. It observes that the worker has started, the results of
native waits, the snapshot values, the joins and the closing of native
handles.

Negative control: the test restores the earlier snapshot lock, which used only
the heap lock. The program must then fail at the collision assertion with
exit 4. The unchanged programs must exit 0.

## Layout

- Program field 13 contains `[65 x [8 x i64]]`. The first 64 bytes are
  padding. The 64 lock words are 64 bytes apart. So a lock never shares a
  cache line with the pending-retirement state, even when the program is
  aligned to only 8 bytes.
- The context contains `861 + 2*moduleCount + globalCellCount` words
  (`compiler/src/NativeContext.bas`).
- Array descriptors and the five-cell header of a heap block
  (`%ube.block` in `compiler/llvm/windows-runtime.ll`) are unchanged.

## Locking rules

- A snapshot takes only the stripe of the descriptor. It retains the backing
  block (the block that holds the elements) before it releases the stripe.
- A writer of a descriptor takes the heap lock first and then the stripe. The
  final cleanup of a boxed array uses the same path.
- A thread that holds a stripe never takes the heap lock, never runs source
  code and never calls the operating system.
- Other readers that take only the heap lock still see a consistent
  descriptor, because every change to a published descriptor is made under the
  heap lock.
- The locks belong to one program and are reset with its context. There is no
  lock table shared by the whole process.

## Record

`check.ps1` passed at both optimization levels with evidence
`%TEMP%\ube descriptor locks 4751e057-0af6-427b-84ce-a83531c3855d`.

Other gates that passed with the same change, using the newly built seed
`%TEMP%\ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe`:

- `bootstrap/tests/native-context/check.ps1`: eight native executions, four actual UBE emissions and exact order negative control.
- `bootstrap/tests/shared-storage/check.ps1 -BootstrapExe <bootstrap>`: 26 assertions including same-descriptor contention, retained backing pins, boxed lifetime, injected failures, recovery and zero live allocations. Evidence `ube shared storage e15d6b32-94c3-4ff1-b1f1-382a833554a3`.
- `runtime/tests/threads/check.ps1`: 42 lifecycle/cleanup executions. Evidence `ube native threads 16016277-72e9-4dab-b568-6a28609e2172`.
- `runtime/tests/pending-retirement/check.ps1`: both optimization levels and the missed-retirement negative control. Evidence `ube pending retirement 41cc4ee2-3e4d-4a1d-9f2f-53d47380dc76`.
- `bootstrap/tools/runtime-text.ps1` and `bootstrap/tools/llvm-templates.ps1`: exact parity for the 152116-byte runtime and 170 templates (23487 bytes).
- `bootstrap/tests/native-lowering/allocation-check.ps1 -BootstrapExe <bootstrap>` and its `-CallNew` variant: all 70/97 measured allocation sites plus malformed-input, I/O, depth, exact recovery and zero-live-allocation checks passed at O0/O2. Evidence `ube lowering failures 1d56a573-1fed-4637-ab71-09299d2c5ea5` and `ube lowering failures 442c13c5-eb21-4444-9068-674d7065d5de`.

`bootstrap/tests/native-context/check.ps1` and
`bootstrap/tests/native-lowering/allocation-check.ps1` were removed on
2026-11-30. `bootstrap/RECORDS.md`, "Gates retired on 2026-11-30", says what
covers their purpose now.

## Background

An experiment with a lock table for the whole process, made only in a test,
led to this change. Its results are in
[storage-profile](../storage-profile/README.md). Its timings do not replace a
measurement of the per-program implementation described here.
