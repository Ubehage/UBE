# Files used by several threads at once

This gate checks the table of open resources in the native runtime when
several threads open, use and close files at the same time. Each thread works
on its own files. A separate case checks what happens when two threads use
one file token at the same time.

A file token is the number the runtime gives a program for an open file.

## Test

```powershell
powershell -NoProfile -File runtime/tests/resource-concurrency/check.ps1 -BootstrapExe <seed>
```

| Parameter | Meaning |
|---|---|
| `-BootstrapExe <seed>` | Required. The seed builds the test library to LLVM text |
| `-LoweredIR <path>` | Optional. LLVM text to use in place of the text the seed writes. It must come from the same three modules in the same order: `ThreadPrimitives`, `FilePrimitives`, `Owners` |
| `-ProbeSymbol <number>` | Optional. The number of the procedure `Probe` in that LLVM text. Without it the gate reads the number from the seed's `--dump-bound` output |
| `-Clang <path>` | Optional. Default `C:\Program Files\LLVM\bin\clang.exe` |

The gate does this:

1. It builds a library from `Owners.bas` in this folder and the modules
   `FilePrimitives` and `ThreadPrimitives` of `std-lib/src/portable/`.
2. It links the result with `probe.ll`, the test's own `main`, once
   unoptimized (O0) and once optimized (O2), and runs both programs.
3. It prints one `PASS` line for each of the two programs.

`Probe` is the last procedure in `Owners.bas`, declared as
`Probe(ByVal Mode As Long, ByRef Value As Long)`. `probe.ll` calls only this
procedure, so it works with LLVM text from either compiler.

Every process the gate starts must end within 60 seconds. The gate prints a
temporary folder and leaves the built files and the output of every process
there.

## What it checks

Each program runs four schedules. Every schedule starts with a new program
context and ends by disposing it.

**Threads with their own files.** A schedule starts eight threads with
`CallNew`. Each thread does this 16 times, with a new file each time:

1. creates the file and writes four known bytes;
2. closes it, opens it again, reads the four bytes and compares each one;
3. closes it and deletes it.

In each of the 16 rounds, every thread waits after creating its file until
all eight threads have created theirs. So eight files are open at the same
time. The schedule number decides which thread and which round give up their
turn first, so the threads reach the runtime in a different order in each
schedule.

The test source checks:

- for every call, that it succeeded; for every call except `TryDelete`, also
  that it reported failure 0 (for `TryDelete` only the return value is
  checked);
- the length of the reopened file (4) and the number of bytes written and
  read (4);
- that a close sets the token to zero;
- that all 256 tokens of a schedule are above zero and that no two are equal.

The table of open resources starts with 64 entries
(`../open-resources/README.md`). 256 tokens in a schedule therefore use
entries again after a close.

**Two threads on one token.** The test's `main` opens one file and claims
its entry in the table directly, through the runtime routine
`ube.resource.acquire`. A thread then writes to the same token. The write
must return `False` with failure `OwnerBusy` (13) and error 5, and must
report zero bytes written. `main` releases its claim when the thread has
ended.

**Disposal.** After all threads have ended:

- disposing the context must be refused while the file is still open;
- the test source closes and deletes the file;
- the table must then be empty and disposal must succeed;
- no memory allocated by the runtime may remain. `probe.ll` counts
  allocations and releases by wrapping `ube.target.allocate` and
  `ube.target.release`.

The gate also requires that no test file is left in the folder and that the
programs print nothing.

The gate adds nothing to the runtime: no test-only entry point and no change
to its locks.

## Not checked

- Every possible order of the threads. The gate runs four schedules.
- Processes and folders used by several threads. The gate opens files only.
- The compiler itself running on several threads.

## Record

Passed on 2026-11-13 with the seed, unoptimized and optimized:
`ube resource concurrency b0bd98d8-7b0c-43ab-b892-297f6579c03c`.
