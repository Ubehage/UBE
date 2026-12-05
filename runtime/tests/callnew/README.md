# CallNew: workers and what they share with their creator

This gate checks `CallNew` (`lang-doc/language-spec.md`, section 3.2) from
source code: what a worker thread shares with the procedure that started it,
who owns each value, and what happens when memory or thread creation fails.

## How to run

```powershell
powershell -NoProfile -File runtime/tests/callnew/check.ps1 -BootstrapExe <host>
```

| Parameter | Meaning |
|---|---|
| `-BootstrapExe <path>` | The seed that compiles the test sources. When it is left out, the gate first builds the VB6 bootstrap project. |
| `-VB6 <path>` | The VB6 program used for that build. The default is `C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE`. |

The gate compiles and runs the source assertions unoptimized (O0) and
optimized (O2). Then it runs `fault-check.ps1`. Generated files and the output
of every process stay in the temporary folders that the gate prints.

## What the source tests cover

- `CallNew` as a statement and as an expression, `Sub` targets, `Function`
  results that are ignored, and trusted error operations.
- Variables that a worker still refers to after its creator has returned:
  locals, `ByVal` scalar parameters, whole records, the descriptors of dynamic
  and fixed arrays, fields of fixed records, and indexed fields of globals.
- A reference to an array element that keeps the old elements alive after the
  array was replaced without `Preserve`.
- Ordinary `ByRef` calls passed on through several procedures, and grouped
  temporaries from the same call site in a loop, each with its own owner.
- `ByVal` copies of a record or an array that were taken before a later
  argument of the same call changed the original.
- Repeated delivery of a worker's new failure while `Err` is zero; a normal
  return while `Err` holds an older error; nested workers; and identifiers
  that are ignored.
- Exactly 64 live workers held at once. The next `CallNew` is refused with
  error 7. After that every admitted worker is joined.
- Negative control: a changed expected scalar value gives the failure exit
  that the test prescribes.

## `fault-check.ps1`

`check.ps1` runs it. It has the parameters `-BootstrapExe` (required),
`-LoweredIR`, `-ExerciseSymbol` and `-Clang`. With `-LoweredIR` and
`-ExerciseSymbol` it tests LLVM text that another compiler emitted. The symbol
number must come from that compiler: the seed and the UBE-written compiler do
not give the same numbers.

The script wraps allocation, release and native thread start. The wrappers
exist only in the test image.

1. It counts the places where the test program allocates (11 at present).
2. At each place it makes both native attempts fail. It checks that a new
   failure is reported, with the right error.
3. After every failure it runs the program again normally.
4. A failure to create the native thread gets the same cleanup and recovery
   checks.

Every run must finish all threads, dispose the context and reach zero live
allocations.

This covers references to a mix of scalars, records and arrays, `ByVal`
copies, grouped captures, frame boxes, capture storage and the runtime's
worker records.

## The same tests through the UBE-written compiler

The four source files of this gate (`Workers.bas`, `CaptureProbe.bas`,
`Capacity.bas`, `Acceptance.bas`) are also built by the seed and by the
UBE-written compiler side by side in `bootstrap/tests/self-hosting/check.ps1`
(its `CallNew` case).

Earlier the command
`powershell -NoProfile -File bootstrap/tests/native-lowering/check.ps1 -CallNewOnly -BootstrapExe <host>`
ran the same source behaviour and the allocation failures on code emitted by
the UBE-written compiler. That script was removed on 2026-11-30
(`bootstrap/RECORDS.md`, "Gates retired on 2026-11-30"). No script supplies
`fault-check.ps1` with `-LoweredIR` today.
