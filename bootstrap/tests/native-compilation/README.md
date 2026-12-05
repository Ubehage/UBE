# Native compilation gate

This gate checks the `--emit-llvm` and `--build` commands of the bootstrap. It
compiles real UBE source to LLVM IR and to Windows x64 executables, runs them,
and checks what they do.

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/native-compilation/check.ps1
```

Without `-BootstrapExe` the script builds the bootstrap with VB6 first. With
`-BootstrapExe <path>` it tests that executable. All generated source, LLVM
IR, executables and diagnostics stay in the temporary folder that the script
prints.

Every child process has a time limit, and the script keeps its process handle.

## What the gate checks

### The error-flow source (`SourceOracle`)

The gate compiles `../failure-flow/SourceOracle.bas`. A small LLVM harness,
used only by this test, calls the compiled procedures.

- The harness finds each procedure by its resolved symbol number.
- Each call gets a newly initialized context.
- The harness requires a successful status and the result zero. A result that
  is not zero is a set of bits. Each bit names one of the eight checks listed
  in `../failure-flow/source-oracles.json`.
- The input values are read from harness storage with LLVM `volatile` loads
  while the program runs. So the compiler cannot work out the answer in
  advance.
- The same LLVM IR is compiled at O0 and at O2.
- Negative control: at O2 only the harness input is changed to zero. All eight
  checks must then fail, which gives the failure mask 255.

The harness is test equipment. It is not a way for UBE source to call foreign
code.

### The scalar program (`fixtures/Program.bas`)

The exit code of this program names the first check that failed. The checks
are:

- storage that is initialized across modules;
- operands evaluated in source order;
- two aliases of one `ByRef` storage cell;
- grouped `ByRef` arguments, which get temporaries;
- conversion between `Boolean` and `Long`;
- overflow detected at run time;
- a failed assignment leaves its target unchanged;
- narrowing `LongLong` to `Long` fails at run time when the value does not
  fit;
- `Err` keeps its old value after a later statement succeeds with zero;
- failed initializers of local and of module variables;
- a later module is initialized when it is first used;
- when an argument fails, the later arguments and the called procedure are
  not run;
- the explicit `On Error` modes;
- `Err.Clear` inside an active handler;
- the limit on recursion depth, which fails in a controlled way.

A second program checks that a user module named `Err` with a procedure
`Raise` behaves as an ordinary module. Both programs run at optimization 0 and
2.

### Other programs

- The sample `examples/multi-module/Demo.UBE` must return 42.
- A program whose entry is `Sub Main` must return process status zero.
- An `If` whose condition calls a function that succeeds takes the right
  branch. An `If` whose condition fails takes the False branch, and `Err`
  holds the error. Both run at O0 and O2.

### Output files

- Every native output must have an AMD64 PE header.
- Emitting the same source twice must give the same bytes.
- An existing valid executable or IR file must stay unchanged after: a source
  error, a missing backend, a backend that exits with a code other than zero,
  and a backend that reports success but writes no output.
- A fake backend that never ends must reach the 30-second limit of the
  bootstrap, and the earlier executable must stay. The script allows that run
  45 seconds: the 30 seconds plus the limited wait for the tool to stop.
- An invalid output path, and an output path that is also an input, must fail
  and write nothing.
- The executable that was kept is run once more after these failures.

### Refused source

These must be refused with `E_UNSUPPORTED`, and an earlier output must stay:

- `Err.Raise` written directly in `Main`;
- a module with a `Module_Initialize` procedure.

The bootstrap also refuses a possible initialization cycle between modules
(in `src/SourceEmitter.bas`). The script has no case for that.

## What the gate does not check

The gate checks the scalar behaviour listed above. It does not check UBECore
library code in general, how a failure leaves the entry procedure, threads,
foreign callbacks or self-hosting.

## Recorded results

No run is recorded in this file. The results of the runs of this gate are in
[RECORDS.md](../../RECORDS.md). The removed hand-written prototype that came
before `SourceOracle.bas` is described in
[../failure-flow/README.md](../failure-flow/README.md).
