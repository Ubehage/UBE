# Performance gates for generated programs: design

This folder holds two gates. Both test programs that the compiler generates.
Neither measures how fast the compiler itself works.

| Script | Purpose |
|---|---|
| `check.ps1` | Builds five small programs, checks their results exactly, and can measure their run time. |
| `pressure-check.ps1` | Checks that memory which is no longer used does not pile up. It tests correctness and use of memory, not time. |

Neither gate has a speed limit. The results are not a comparison with VB6.
Recorded runs are in [RESULTS.md](RESULTS.md).

O0 and O2 below mean a build without and with optimization.

## The five programs (`check.ps1`)

Run the correctness check first, from the repository root:

```powershell
powershell -NoProfile -File compiler/tests/performance/check.ps1 -CompilerExe <qualified-UBE.exe>
```

The script prints its temporary evidence folder. For measurements, make sure
the machine does nothing else, then use the same binaries again:

```powershell
powershell -NoProfile -File compiler/tests/performance/check.ps1 -CompilerExe <qualified-UBE.exe> -Mode Measure -PreparedDirectory <evidence-directory> -Batch 1 -Repetitions 5
```

| Parameter | Meaning |
|---|---|
| `-CompilerExe` | The compiler to test. Required. |
| `-Clang` | Path of `clang.exe`. Default `C:\Program Files\LLVM\bin\clang.exe`. |
| `-Mode` | `Correctness` (default) or `Measure`. |
| `-PreparedDirectory` | The evidence folder of an earlier correctness run, whose binaries are measured. |
| `-Batch` | 1 to 9, default 3. |
| `-Repetitions` | 3 to 20, default 5. |
| `-Warmups` | 1 to 3, default 1. |

The script writes no build output into the repository and installs nothing.
Every process has a time limit. A failure keeps its logs and a report marked
failed. Correctness is checked in both modes. In `Measure` mode the prepared
sources, harness, binaries, project files, compiler and runtime files must
still have the hashes that were recorded for them.

### Cases and expected results

Each program takes two numbers on its command line: a batch (0 to 9) and a
seed (1 to 9). N is the batch times the fixed number of iterations per batch
of the case. S is the seed. With N = 0 every case returns the checksum zero.
For N above zero the harness works out the expected checksum itself, from
these formulas:

| Case | Iterations per batch | Observable work | Expected checksum |
| --- | ---: | --- | --- |
| scalar | 2000000 | scalar arithmetic and function calls | S×N×(N+1)/2 + 21×floor(N/7) + r×(r+1)/2, r=N mod 7 |
| array-record | 100000 | update 128 record cells each pass | 8128×S + 128×S×N + 379 |
| managed | 2000 | object method calls, UTF-8 String construction/equality | N×(N+1)/2 + S×N |
| collection | 20000 | two objects and a checked reference cycle per iteration; explicit collection every 64 iterations and at end | N×(N+1)/2 + 2×S×N |
| workers | 20000 | two workers adding through a shared object's SyncLock | N×(N+1) + 2×S×N |

Each executable, at O0 and at O2, must pass: zero work, batch one with seed
three and with seed seven, and the refusal of a seed that is not valid. Every
timed run also checks its exact result, count, seed, exit status and empty
standard error.

Reasons for this design:

- The input arrives when the program runs and the result is checked, so the
  compiler cannot replace the work by a constant that ignores the input.
- Lawful optimization, including inlining, stays allowed. The scalar case is
  therefore not a test of the cost of one call.
- Checks on strings and references are added to the numeric checksum.
- The collection case does not require that an explicit collection reclaimed
  anything: an automatic collection may already have done so.
- The programs do not prove that nothing leaks.

### Reading the measurements

`results.csv` keeps every raw sample. `report.json` holds the host, the
hashes and observed versions of the tools, the hashes of the copied sources
and of the support runtime, build times, image sizes and the samples. When a
tool cannot report its version, that is recorded and the hash of its
executable is what counts (`llvm-dlltool` need not accept `--version`). A
native file must have an x64 PE32+ header.

| Value | Meaning |
|---|---|
| `WorkMs` | Time around the work inside the program. Reading the arguments and writing the result are not included. |
| `ProcessMs` | The whole process: creation, start-up, work, output, shutdown, and the time the host needs to start it and wait for it. |
| Start-up baseline | A run of the same image with zero work. It is not the loader time alone. |

- `WorkMs` uses the monotonic millisecond clock. Its unit is a millisecond,
  but the clock may advance in larger steps. A value below 10 ms is marked
  resolution-limited; it is not a failure.
- Do not subtract the baseline from a timed run and call the difference pure
  start-up cost or pure working cost. Both timings are noisy.
- Warm-up runs are marked as such. The order of the trials is reversed from
  one repetition to the next, and the seeds alternate.
- CPU time and peak working set of the process are recorded only when the
  operating system gives them. A memory value that is not available stays
  null, with the reason. The working set is not the size of the managed heap
  and not a count of allocations.
- The declared work units are: scalar terms, cell updates, managed
  iterations, constructions of two objects, and synchronized additions. They
  do not count every machine operation or every runtime allocation.

### Acceptance

A run is accepted when every checksum, input and status assertion passes,
every process ends within its time limit, and the identity and file checks
pass. There is no speed threshold.

When reporting, give medians and ranges together with the raw data, the
optimization level, the batch and the environment. Do not rank cases that are
resolution-limited. The harness cannot tell whether the machine was idle, and
it records that.

One Windows host, these small workloads and the present support runtime
cannot show portability, an advantage over VB6, behaviour on other workloads,
or a budget for performance regressions.

## Allocation pressure (`pressure-check.ps1`)

```powershell
powershell -NoProfile -File compiler/tests/performance/pressure-check.ps1 -CompilerExe <qualified-UBE.exe>
```

The gate makes twelve runs, at O0 and O2.

1. **Replacing a string field.** The program replaces the same live `String`
   field 512 and 1024 times. It checks that the text, the object and a
   checksum are exactly kept, and that an error 55 already in `Err` is still
   there. It then reads the counts of allocations and roots. At most 512
   allocations may be outstanding; the number must not grow with the number
   of iterations. One explicit collection leaves exactly four reachable
   allocations. The count of roots stays the same.
2. **A collection in every iteration.** The same with an explicit collection
   each time also leaves exactly four.
3. **Two workers.** Two threads that allocate share an object protected by
   `SyncLock`. The program waits for both and checks both sums and both
   completion markers. Each worker must keep its own `Err` 55 through an
   automatic collection.

The gate reads the counts through a native helper that exists only in the
test. It is put in place of every permitted `Thread.CurrentId` call in the
emitted LLVM text. Ordinary source cannot declare the collector's raw
intrinsics, and the gate does not loosen that.

### The scheduling policy it guards

Before this policy existed, the runtime collected automatically only when an
allocation failed. A compiler from that time fails the gate with 1028
allocations after 512 iterations
(`%TEMP%/ube allocation pressure 3c1db34e-910c-4689-8c69-716cc98410c4/`).

The policy:

- Automatic collection is first tried at 256 allocations.
- After an attempt, the next threshold is the number of live allocations plus
  max(256, floor(live/2)). The existing limit on the number of allocations
  makes sure this sum fits a 64-bit integer.
- Reserving and setting the threshold use the existing storage lock. The
  collector's callback runs with that lock released.
- The thread that is collecting does not ask for a pressure collection again.
- An error already in `Err` is kept (the existing `report=0` path).
- Collection and retry after a failed allocation are unchanged.

This is an internal policy. A program cannot set it, and it is not a new
collector.

This gate alone does not cover the policy. The native fault gates
(`runtime/tests/managed-text/fault-check.ps1`, also with `-Rendezvous`) must
pass too. RESULTS.md records those runs.
