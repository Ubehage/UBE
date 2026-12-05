# Pending retirement collection

The collector scans the heap under the storage lock to free blocks that nobody
refers to. A program keeps a pending-retirement flag: it says that a last
reference was dropped, so a scan can find something to free. This gate checks
that a scan is skipped when the flag is clear and that no block is missed.

## How to run

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/pending-retirement/check.ps1
```

The script takes no parameters. It builds the production runtime unoptimized
(O0) and optimized (O2), counts every entry into a locked scan, and checks the
exact numbers of scans and of successful releases.

## What it checks

- A collection with nothing to do makes no scan.
- Dropping a reference that is not the last one.
- Dropping the last reference frees the block.
- A live block at the head of the list was already inspected. It is retired
  while the block after it is being released. This retirement must not be
  missed.
- A release that is refused, followed by a retry that succeeds.
- A scan forced by overflow of the accounting, with no pending retirement.
- Reuse of a context.

The release callback of the test reproduces, the same way every time, the
legal case in which a reference is dropped while the collector holds the
storage lock.

Negative control: the test moves the exchange of the flag to the end of the
scan. The program must then fail at the missed-retirement assertion (exit 4).
The unchanged programs must exit 0.

The test uses the block layout of the current runtime. It does not add a heap
quota to production code.

The gate checks the behaviour of the collector. The effect on the speed of the
compiler is not checked here. It needs a separate idle benchmark.

## How the flag works

- The flag is a hint that is derived from other state.
- A drop of a last reference sets it with an atomic OR (release ordering).
- A scan clears it with an exchange (acquire/release ordering) when the scan
  starts.
- A release that fails sets it again.
- A retry of an allocation still scans without looking at the flag.
- A reference drop receives the thread context of its owner. It computes the
  address of the program before it lowers the reference count. After the last
  decrement it does not touch the block again.

## Record

On 2026-11-13 the command passed both optimization levels and both negative controls, with evidence retained in `%TEMP%\ube pending retirement 0da58c39-c0e8-479b-8919-099ad290bdb9`.

Related gates that passed, using the seed `%TEMP%\ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe`:

- `bootstrap/tests/native-context/check.ps1`: eight native executions, four actual UBE emissions, and the exact order negative control passed at O0/O2. This invocation built that bootstrap from current sources.
- `bootstrap/tests/shared-storage/check.ps1 -BootstrapExe <bootstrap>`: 26 harness assertions passed, including real native contention, isolated errors/programs, retained descriptors and boxed storage, injected failures, recovery and zero live allocations. Evidence: `%TEMP%\ube shared storage be48d3b1-6b9e-4ff8-be1c-1aa607bc7f2f`.
- `runtime/tests/threads/check.ps1`: 42 native lifecycle/failure/cleanup executions passed. Evidence: `%TEMP%\ube native threads 8f618618-2613-4613-ab9c-3c86b1594e6e`.
- `bootstrap/tools/runtime-text.ps1` and `bootstrap/tools/llvm-templates.ps1`: exact generated parity passed (runtime 150717 bytes; 170 templates, 23451 bytes).

`bootstrap/tests/native-context/check.ps1` was removed on 2026-11-30.
`bootstrap/RECORDS.md`, "Gates retired on 2026-11-30", says what covers its
purpose now.
