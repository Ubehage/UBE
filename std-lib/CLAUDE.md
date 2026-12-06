# UBECore Standard Library

This folder contains the UBECore project and standard library, including the
runtime support every program needs (there is no separate runtime). Its
design is `../project-docs/Target-Design.md` sections 2, 3, 7 and 8; layout
and rules are in section 8.1.

**State: to be rebuilt. No library source exists now.** The earlier library
code was removed on 2026-12-06 (commit 76066fc) and is kept under the Git tag
`old-compiler-final`. A module from the tag may be ported only where it fits
the design; code written for UTF-8 immutable strings, 8-byte cells or the
tracing collector is not (Target-Design 11.2). The library is built step by
step as the compiler steps need it (`../compiler/Roadmap.md`).

**Before you write any library code,** read `../compiler/CLAUDE.md` ("Before
you write any code") and `../compiler/Progress.md`. They apply here too.

- `OperatorRules` and `SoftFloat` are shared source: valid VB6 within
  Target-Design 5.7, which VB6 builds into the seed. Their gates test them on
  the VB6 machine.
- Library code in full UBE (`LongLong`, intrinsics, native types, `Asm`) can
  be checked only by the seed's front end, and run only from S3/S4. Write it
  only when `../compiler/Progress.md`'s work order reaches it. The first is
  `WholeArithmetic` with `Machine`, after the front end exists.

The project file is `std-lib/UBECore.UBE`. Every program gets the library
without listing it; the compiler finds it from its own location
(Target-Design 5.9). All UBECore production source files must be under
`src/`. Shared, portable production code belongs in `src/portable/`: the
native types (`String`, `Variant`, `Array`, `Object`, `Currency`, `Date`,
`Link`), `TypeInfo`, `Machine` (intrinsics), `CompilerSupport`,
`OperatorRules`, `SoftFloat`, `Whole`, the allocator's logic, reference
counting, the cycle collector, conversions, and the VB6 functions and
objects.

Platform-specific code, including constants, declarations and functions,
must be implemented in these subfolders:

- `src/win-lib/` for Windows-specific code: process and thread entry,
  callbacks, memory pages, threads, locks, files, processes, the console,
  the `oleaut32` conversions, `memcpy` and kin, `__chkstk`, `_fltused`
- `src/lin-lib/` for Linux-specific code (create when needed)
- `src/mac-lib/` for macOS-specific code (create when needed)

Platform implementations must be selected for the compilation target, not
the machine running the compiler. How the library project names the OS
sub-library per target is decided with the second target (Target-Design
8.1). Portable code must use the shared platform interface rather than
depend directly on a platform-specific implementation.

Rules from Target-Design 8.1 that every library module keeps:

- Runtime-core modules (`Attribute UBE_RuntimeCore = True`) use only core
  kinds, `LongPtr` addresses, records of those, intrinsics, `Asm` and other
  runtime-core modules, never allocate, and never run user code.
- A library procedure never clears its caller's `Err`.

Tests live in `tests/` (one folder per gate with `check.ps1`, run by
`../compiler/tests/run-gates.ps1`) and maintenance scripts in `tools/`; they
are not required to live under the production source directory.

Agents may create additional folders as needed within the approved project
architecture.
