# Concurrent compilation gate

The UBE compiler can generate code with two threads at once. This gate checks
that the result is correct and the same as with one thread, and that failures
are handled safely. The feature itself is described in
[`compiler/CONCURRENCY.md`](../../../compiler/CONCURRENCY.md).

## How the compiler does it

- The coordinator is ordinary UBE code. It uses one or two workers. The caller
  of `CompilationRequest.TryCompile` chooses the number. The number does not
  follow the hardware.
- `CompilerCommand` chooses two workers. It prints the structured result that
  the request API returns.
- One request prepares the frontend facts once. The workers read these facts
  and do not change them.
- Each worker emits one continuous range of symbols into its own private
  file. The ranges are weighted by the number of syntax nodes.
- Each worker owns its writer, its numbering and its traversal buffers.
- The private entry of a worker takes the checked rendering catalog `ByVal`.
  So each renderer gets its own array descriptor and its own data. The
  project facts stay shared and read-only. The header and footer are emitted
  with the coordinator's original catalog. Direct calls and the replay of a
  failure also use `ByVal`.
- When every started worker has finished, the request checks the totals of
  work, bytes and lines. It copies the closed chunks in the fixed order of the
  symbols, writes the footer, and leaves publication to the guarded
  publication code (see [output-publication](../output-publication/README.md)).
- The replay of a failure keeps the position of the accepted diagnostic.
- The limit of 10000000 work charges applies. The byte and line totals of the
  LLVM IR are checked `LongLong` values; there is no fixed limit on output
  size.

Ownership:

- The request resources, the range results and the stage stay with the caller,
  so that cleanup can be tried again.
- `SourceFinished` means that a worker's source code has ended and no longer
  uses its captured values. It does not mean that the thread handle of the
  operating system is closed.
- Thread identities, and native handles whose cleanup failed, stay with the
  program's registry until the final drain.
- `WaitFailed` records a new failure whatever its error number is, also zero.
- Requests that run at the same time share the allocator of the program and
  its checked accounting. A request has no heap allowance of its own.
  Allocation is limited by the resources of the system.

## Running the gate

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <qualified-bootstrap>
```

The gate builds the real compiler and a small UBE program that drives
requests. Observers written in LLVM, used only by this test, wait at barriers
with a time limit. They record that emitter and request bodies really overlap
in time, and they require the counts of active bodies to return to zero. The
observers are not part of the compiler's scheduling. They are marked
`noinline`, so that they do not move the compiler's frame allocations out of
their entry blocks.

The gate checks:

- that the LLVM IR is the same with one and with two workers;
- requests for different sources that run at the same time;
- ordered diagnostics, including the operation, and the paths in diagnostics;
- cancellation after both chosen emitters have emitted a real symbol;
- a worker failure beside a successful request that is checked by itself;
- a new failure at completion while `Err` is zero;
- the limits of the work and output totals, and overflow of the counters.
  The byte and line fault cases start the counters near the `LongLong`
  limits;
- a failed close that is kept and tried again;
- two requests that publish to the same output;
- pairs of requests that run the native backend: each has its own process,
  job and log. The cases are a failure with exit code 7, a time-out, an
  existing output that must stay, and recovery afterwards;
- at O0 and O2, a failure with `Err` 8 injected at the second call of the
  catalog copy helper, after the first worker has started. All workers must
  be cleaned up, the earlier output must be unchanged, and the next request
  must succeed. This tests how the caller handles the failure. It does not
  imitate the retry inside the allocator.

A scenario counts as checked only when the script prints its assertion as
passed. Reading the source is not a check of concurrency.

`-ContextOnly` and `-ClassOnly` run only the cases for the execution context
and for classes.

## Measuring time

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <qualified-bootstrap> -MeasureOnly
```

- This mode switches all observers off.
- It runs complete requests from source to LLVM IR with 1, 2, 2 and 1 workers,
  in that order. All four outputs must have the same hash.
- The time does not include the compilation of the harness or the native
  backend.
- The kept package includes its list of source hashes. The evidence includes
  the identity of the hardware, the raw times, and the hashes of the
  executable and of the output.
- Run it on an idle computer.

`-MeasurementManifest <frozen-package/Compiler.UBE>` measures an earlier
package again. Every entry of its `sources.sha256` is checked before timing.
The hashes of the manifest, of the current driver IR and of the runtime are
recorded separately.

## Recorded results

### Correctness

The newest run recorded in this file passed with the `d99d4536` seed in
`ube concurrent compilation 81ba7175-7992-461a-b6fc-6f17b208fd86`. It checked
deterministic single/two-worker output, simultaneous request isolation,
cancellation, fresh failures, cleanup recovery, checked counter overflow,
publication and backend failure/timeout recovery.

Two earlier runs of the complete correctness command are recorded only in
this file:

- On 2026-11-13 it exited zero in
  `ube concurrent compilation 41f66ece-9d0b-4398-81c0-dc927ebab23d`, using the
  bootstrap `ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e/build/UBE-Bootstrap.exe`.
  The run included retained-close cleanup at O0/O2, exact work-boundary and
  footer byte/line quota diagnostics at both worker counts, native backend
  isolation, and the 30-second backend timeout followed by a usable request in
  the same process.
- A later run passed in
  `ube concurrent compilation 95205396-5aaf-4636-b717-0b1298181b0b`. It was
  made after the private renderer began to take its catalog `ByVal`. Its added
  O0/O2 cases inject a synthetic new failure with `Err` 8 at the second call
  of the catalog copy helper, after the first source worker has entered. They
  require cleanup of all workers, unchanged earlier output and a successful
  request afterwards. This tests how the caller handles the failure. It does
  not test the retries inside the allocator.

Further runs of the same command are recorded in
[`compiler/CONCURRENCY.md`](../../../compiler/CONCURRENCY.md),
[`compiler/TEXT-SUPPORT.md`](../../../compiler/TEXT-SUPPORT.md) and
[`compiler/CLASS-MEMBERS.md`](../../../compiler/CLASS-MEMBERS.md).

### Time

The newest measurement used the seed of
`ube native context 5b726a73-2fe7-48a4-865b-887e684959b6` and a frozen
workload of 51 modules and 722143 bytes, on an AMD Ryzen 9 3950X with 32
logical processors. The exact command was:

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe 'C:\Users\Ubehage\AppData\Local\Temp\ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe' -MeasureOnly -MeasurementManifest 'C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compilation 38e1d451-c37a-4bfb-94d5-f36e273423a9\compiler package\Compiler.UBE'
```

It exited zero in `ube concurrent compilation 39e257c4-0c53-40d9-885a-7938c4adb51d`.
Trials in worker order 1, 2, 2, 1 took 3939, 3581, 3517 and 3915 ms. Two workers
averaged 3549 ms versus 3927 ms with one worker, a 9.63% reduction on this
workload and machine. The observed ranges did not overlap. All four output
hashes were `8D4021512E2C1F4F4DAE9D0B560DA3358D1D8B158E5F484C52AACF5D69B81115`.

The measurement does not include the native backend or the building of the
driver. It promises nothing for other projects or other hardware. The raw
times, the hardware identity, the frozen list of source hashes and the hashes
of the driver and the runtime are kept with the evidence. The earlier
measurements, in which two workers were slower than one, are recorded in
[`compiler/CONCURRENCY.md`](../../../compiler/CONCURRENCY.md).

The self-hosting comparison made at the same time passed in
`ube compiler rebuild 18c217dd-d417-4e79-b96a-198202d3613a`; common conformance
passed 860 assertions for the bootstrap and the second self-build and 446 for the first self-build.

### The integer text cache

These checks of the private-power scalar cache in `ByteText.TryAppendInteger`
ran on 2026-11-13:

```powershell
$hostExe = 'C:\Users\Ubehage\AppData\Local\Temp\ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe'
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/byte-text/check.ps1 -BootstrapExe $hostExe
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/llvm-format/check.ps1 -BootstrapExe $hostExe
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/llvm-writing/check.ps1 -BootstrapExe $hostExe
```

All three exited zero. Byte-text evidence `bbdae312-c4ad-4c56-b536-01b124f5c661`
contains 16 exact integer vectors, six bounds/publication cases and seven file
range cases at O0/O2, plus a negative control. Format evidence
`850e570b-a7c4-467f-a36b-e9aa04f1291f` contains 170 exact templates at O0/O2,
malformed-input and negative controls, and generator parity. Writer evidence
`b37e2e22-e70a-49a2-8a99-450c308af3a0` contains 14 native scenarios and the
changed-payload negative control.

The script `bootstrap/tests/llvm-writing/check.ps1` was removed on 2026-11-30;
see [RECORDS.md](../../RECORDS.md).

### Imports of the compiler

A separate emission by the UBE compiler accepted the compiler's own source
within the existing frame limits. Its O0 and O2 objects contained only the 42
reviewed native imports, with no CRT or stack-probe helper dependencies
(`ube private catalog planning`).
