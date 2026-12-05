# Managed text gates

These gates check `String` values whose memory the runtime manages, the
collector that frees them, and the library modules ("managed support") that
the compiler installs for them. The feature record is
`compiler/TEXT-SUPPORT.md`.

Most gates build and run their programs unoptimized (O0) and optimized (O2):

| Script | Optimization levels |
|---|---|
| `text-check.ps1`, `fault-check.ps1`, `publication-check.ps1`, `collector-check.ps1`, `support-roles-check.ps1` | O0 and O2 |
| `metadata-check.ps1` | O0 and O2; its regression test for a null metadata list runs at O0 only |
| `managed-roles-check.ps1` | O0 and O2; its changed-ID negative control runs at O2 only |
| `support-install-check.ps1` | Builds each program once and sets no level |
| `support-package-check.ps1` | Builds no program |

A **negative control** is a run in which an expected value or the tested code
is changed on purpose. The changed program must then fail. The gate passes
only when it does.

## The scripts

| Script | Parameters | Checks |
|---|---|---|
| `text-check.ps1` | `-CompilerExe <UBE.exe>` (required), `-Simple`, `-Conditions`, `-Threads`, `-AllocationFailure`, `-Clang` | `String` values from source code |
| `fault-check.ps1` | `-ProgramIR <emitted Collector.ll>` (required), `-Growth`, `-Graph`, `-Rendezvous` | Failures, growth, graphs and stopping of threads in the native runtime |
| `metadata-check.ps1` | none | Native metadata |
| `publication-check.ps1` | none | Publication of typed arrays |
| `collector-check.ps1` | `-CompilerExe <UBE.exe>` (required), `-Clang` | The collector algorithm; see [COLLECTOR.md](COLLECTOR.md) |
| `support-package-check.ps1` | none | The managed support package |
| `support-roles-check.ps1` | `-BootstrapExe <seed.exe>` (required), `-Clang` | Role declarations of managed support |
| `managed-roles-check.ps1` | `-BootstrapExe <seed.exe>` (required), `-Clang` | Declarations of the managed primitives |
| `support-install-check.ps1` | `-CompilerExe <UBE.exe>` (required), `-Clang`, `-SkipIntegrityCheck` | Installed managed support beside the compiler |
| `probe-vb6-numbers.ps1` | `-VB6` | Not a gate. It observes how the installed VB6 converts numbers (`NumericProbe.bas`). |

Run a script from the repository root, for example:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/managed-text/metadata-check.ps1
```

`-Clang` defaults to `C:\Program Files\LLVM\bin\clang.exe`.

## `text-check.ps1`

Without a switch it runs the full client. The client checks text values,
conversions, that a failure leaves earlier values unchanged, roots in
aggregates and in workers, and allocation pressure, with a negative control
that changes a scalar count. It keeps 5,000 `String`s alive and checks the
value of each after a collection. The heap has no fixed quota, so the client
does not expect the heap to run out.

| Switch | Checks |
|---|---|
| `-Simple` | A smaller client: literals, `ByVal`, results and comparisons, with a changed-value negative control. It is for finding the cause of an integration failure. |
| `-Conditions` | A `String` as a `Boolean` condition and as an array index, including invalid text. |
| `-AllocationFailure` | Exactly two failed attempts to allocate text are injected. The gate checks that a new failure is reported, that the destination and the roots are unchanged, that a retry succeeds, and that `Err` keeps its value. The injection exists only in temporary test IR. |
| `-Threads` | See below. |

`-Threads` checks:

- A worker holds a `ByRef` element of a `String` array behind a gate. The
  parent replaces the array descriptor, once discarding and once preserving
  the values. A full collection runs before the worker is released. What the
  worker reads and writes, and the independent new descriptor, are checked
  exactly.
- Three live workers allocate and collect repeatedly. Their final strings are
  independent and are checked exactly.
- Grouped `ByRef` conversions in both directions: a numeric box must not be
  treated as a `String` root, and a converted `String` box must survive a
  collection.
- All waits and loops are bounded.
- Negative control: a changed retained value.

Record:

| Run | Compiler | Evidence |
|---|---|---|
| Full client, 5,000 `String`s, with negative control | See [FLOATING-POINT.md](../../../compiler/FLOATING-POINT.md) | `dbd8a0ae-04e2-4a2d-9bbe-71bb050f85df` |
| `-AllocationFailure` | See FLOATING-POINT.md | `a14d0c11-631f-43c9-bc12-dd95f7c106de` |
| `-Threads`: retained String-array payload and simultaneous collector checks, with changed-value control | The self-built compiler; see FLOATING-POINT.md | `18f3dfd7-1803-46fe-956c-84d70f6d662a` |
| `-Threads`, earlier run, including the grouped `ByRef` conversions | Second self-build from `ube compiler rebuild 2a484f43-e11e-4490-8436-686fe60cb92a` | `ube managed text 7144e855-6f8c-4e4e-833e-dfb92f84ce2b` |
| Full client, earlier run | The same second self-build | `299a500f-fb4c-41fe-a5fa-3af04a7db266` under `%TEMP%/ube managed text ` |
| `-Simple` | The same second self-build | `a6271c60-763d-4b23-be3e-6ea3562f19ec` under `%TEMP%/ube managed text ` |
| `-Conditions`, with negative controls | Not recorded | `b972f7b8-435f-47ef-b9ae-bca740ce12b7` |

In the earlier run of the full client, the client also filled a fixed quota of
retained allocations, asserted that failed destinations were unchanged, and
recovered after it dropped retained values. That quota was removed from the
runtime. The growth and `-AllocationFailure` cases check allocation failure
now.

The full provenance of the compilers and the separate `Single` and `Double`
gates are recorded in [FLOATING-POINT.md](../../../compiler/FLOATING-POINT.md).

## `fault-check.ps1`

It takes the LLVM text of a program that the compiler emitted and tests the
native runtime in it. [The runtime README](../../README.md) describes the
modes. All four passed at O0/O2 with their negative controls:

| Mode | Evidence |
|---|---|
| Default faults | `0c4d335f-cd11-4ea6-b18a-70d8355c4ad9` |
| `-Growth` | `9f09facd-f677-4d3b-b86a-68b68463cf70` |
| `-Graph` (5,000 records) | `9026943c-5282-43cc-940c-53b98455b614` |
| `-Rendezvous` | `40768c67-4228-4017-9a65-b33f986d7820` |

## `metadata-check.ps1`

It checks the mechanics of native metadata: snapshot, marking and frame
assertions. Its negative control changes the runtime under test: one
`store i64 -1` becomes `store i64 0`. The program must then exit with 1. It also
holds the regression test for a null metadata list: the production guard must
reject it in a controlled way, and when the guard is removed on purpose in
temporary test IR the program must stop with an access violation.

It does not check the collector from source code, workers or heap frames.
Those have their own gates.

Record: on 2026-11-25, `rtk proxy powershell -NoProfile -File
runtime/tests/managed-text/metadata-check.ps1` passed against the
230,936-byte runtime. Evidence:
`%TEMP%/ube managed metadata 8e890b6c-cedf-4ed1-aa51-df49e9b5deb1`.

## `publication-check.ps1`

It instruments the boundary where a typed array is published, and runs the
production array resize, copy and preserving resize. It asserts the exact
layout identity, the element counts, that the elements are preserved, and
that numeric arrays are left out. Negative control: with the production
barrier calls removed, the independent count of calls must fail.

It checks only that publication goes the right way. That a managed `String`
survives, and that the compiler rejects wrong facts, is checked by other
gates.

Record: O0/O2 passed. Evidence: `ube managed publication
c1b57870-0ebe-44c6-ac5e-cbbc5c2a10f4`.

## `support-package-check.ps1`

It checks the private managed support package: the exact bytes of the
sources, the fixed order of the manifest, and the SHA-256 ledger. It asserts
that packaging is refused for a destination that already exists, for a
missing authoritative source and for a path that leaves the package. For the
last case the script writes `../untrusted.bas` into the source list
`managed-support-sources.txt`, not into the SHA-256 ledger.
Negative control: a changed byte must be detected.

It checks packaging only. It does not show that the packaged `String` or
collector code can run.

Record:

- All nine sources passed on 2026-11-20; evidence `ube support package
  a63149db-5e98-49c4-95b7-cd04773ec8f5`.
- Passed again after the last update of comments in the reviewed sources and
  a self-build: `ube support package 0c89e5c4-1041-4fbc-99e7-fb6ed2665661`.

## `support-roles-check.ps1`

It runs the parser and binder of the UBE-written compiler on private
declarations of support roles. It checks exact identities, that visibility is
isolated, signatures, that role output is all-or-nothing, that support is
selected by syntax, and the canonical source identities.

Record:

- `ube managed support roles 844ca9d0-e981-4880-be5e-e3a773425394`.
- `ube managed support roles 2ce6c4ad-7fe6-4bdb-8cae-757fe5c3dc6a`: also
  passes twelve private source span/count/domain tests against the provenance
  helper used by NativeLowering.
- `ube managed support roles e6d4c1d7-9531-444b-adc7-12c16a0ecbdb`: all prior
  cases with ten syntax selectors, including exact `Memory.Collect`
  activation and refusal of a longer name.

## `managed-roles-check.ps1`

It checks that the declarations of the managed primitives are bound
correctly. It does not check what the native primitives do; separate gates
run them.

Record: passed 75 O0/O2 cases for the 20 managed/text/collection primitive
identities, independent declaration renaming, signature/name negatives and
unchanged rejected role maps, plus a changed-ID oracle negative. Evidence:
`ube managed primitive roles 4f613ad8-e1b2-4782-abd9-a3b236f68874`.

## `support-install-check.ps1`

It checks:

- that the compiler finds managed support relative to its own location;
- that source and manifest outputs are protected, also against a hard link
  to the same file;
- that a numeric program builds without the optional managed assets;
- a controlled error for missing or corrupt managed assets;
- that an earlier IR file and executable are preserved, and that a later
  build recovers exactly.

Record:

- The full default gate passed against `ube managed collection compiler
  stable/UBE.exe`; evidence `ube support install
  a93185e9-ea73-460c-ae7f-2b2c61edb499`.
- The full gate passed against the second self-build made after the last
  update of comments in the reviewed sources: `ube support install
  b1559fc8-17eb-4621-b790-320762b5b74d`.

## `admission-check.ps1` (removed)

This script recorded what the compiler rejected before it supported managed
`String`. It was removed on 2026-12-05, because it expected `String` to be
refused and the compiler accepts it. `String` support is tested by the other
gates in this document.

What it checked:

- A numeric control had to emit, build and run with exit 42.
- Three separate `String` cases (a local, a literal expression and a
  `Function` result) each had to fail with its exact source diagnostic, leave
  the bytes of the existing IR and executable unchanged, and allow a later
  numeric build with exactly the original IR hash.

Record: passed using the second self-build from `ube compiler rebuild
30c8f236-462a-4e4f-a55d-7cf29fe9b408`. Evidence: `ube managed text admission
e8f82468-c9c5-468a-91b9-1fb69cc716c8`. A rerun after a cleanup of argument
quoting also passed: `ube managed text admission
04ebd0dd-4fcd-4d13-9e32-1c9835f57981`. The artifacts are under the system
temporary directory.
