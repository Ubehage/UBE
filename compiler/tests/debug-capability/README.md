# Debug information requests

Source-level debugging is not built yet. Until it is, the compiler must say
so when a program asks for debug information, and must not pretend to have
written any. This gate checks that.

## The behaviour checked

A project asks for debug information with one of three modes: `Full` (the
default when nothing is written), `Line` or `None`.

- **Command line.** A build or an LLVM emission that succeeds and was asked
  for `Full` or `Line` prints the warning `W_DEBUG_UNAVAILABLE` on standard
  error. Standard output and the exit status stay those of a success. `None`
  prints no warning.
- **Compilation API.** `RequestDiagnostic.UnavailableDebugInformation` holds
  the mode that could not be met: 0 for `None`, 1 for `Line`, 2 for `Full`.
  It is separate from the failure fields, and the API prints no warning
  itself. A failed request sets the field back to zero.

## Run

```powershell
powershell -NoProfile -File compiler/tests/debug-capability/check.ps1 -CompilerExe <UBE.exe>
```

The `llvm` folder and the `support` folder that belong to the compiler must
lie beside `UBE.exe`.

| Parameter | Meaning |
|---|---|
| `-CompilerExe` | The compiler to test. Required. |
| `-Clang` | Path of `clang.exe`. Default `C:\Program Files\LLVM\bin\clang.exe`. |
| `-ApiOptimization` | The optimization levels for the API part. Default both, `0` and `2`. `-ApiOptimization 2` runs only level 2. |
| `-SkipApi` | Leaves the API part out. |

Only a run with neither `-ApiOptimization` nor `-SkipApi` is the gate. A
passing run prints the number of assertions and which API part ran. A program
that merely compiles is not a pass.

The script keeps the project files, the copies of the packaged sources, the
process output and the executables in the temporary evidence folder that it
prints.

## What it checks

**Command line.** Every combination of: mode left out, `Full`, `Line` and
`None`; ordinary and IDE-context compilation; LLVM emission and executable
build. For each one the gate checks:

- the exact standard output, standard error and exit status;
- the files that were written;
- that the built program runs correctly;
- that the LLVM text is the same whatever the mode is;
- that the LLVM text holds no source debug metadata.

A compilation that fails, and an output that is refused, must leave earlier
files unchanged and must not print the warning, which belongs to a success
only.

**Compilation API.** `Probe.bas` is built together with the real compiler
sources; it replaces only the module that holds the command-line entry. It
calls the public compilation API and checks:

- `Full` is reported as not met, and `None` reports nothing;
- the field is zero again when a request that failed is used again;
- one report does not change another;
- an earlier successful output is kept.

The probe is built and run at both optimization levels, and no stack-probe
routine is added for it. This also guards a link failure that happened once:
the whole compiler source, built without optimization, needed the routine
`__chkstk`, which is not available, because of the stack space LLVM reserved
in `NativeThreads.TryEmitThunk`, `NativeExpressions.EmitCall`,
`NativeCompilation.TryEmit` and the routine that formats the warning. The
classifying of arguments and the replay tests were moved into small shared
routines, and the warning text was made shorter. The planning of native
frames and the contract with the platform runtime were not changed.

## Record

This file holds no recorded run. `../../Roadmap.md` notes the present state
of the gate.
