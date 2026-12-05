# `Single` and `Double`

This is the record of the work that gave the compiler the types `Single` and
`Double`. It was finished on 2026-11-27 for Windows x64. The seed (the
VB6-built bootstrap compiler) does not accept floating-point source.

Later work changed two things that this record first described. They are
recorded where they were done:

- How a `Single` or `Double` becomes text, and how text becomes a number:
  `tests/number-text/README.md` and `tests/text-number/README.md`.
- The kind of a written number and of the result of an operator:
  `tests/number-kinds/README.md`.

The grouping of operators is VB6's; the record of that correction is in
[RECORDS.md](RECORDS.md), "VB6 grouping of arithmetic".

*O0* and *O2* are the unoptimized and the optimized build.

## What the compiler does

`Single` and `Double` work as literals, constants, variables, in arithmetic
and comparisons, in conversions to and from `Boolean`, whole numbers and
`String`, as parameters and results, as grouped `ByRef` temporaries, in
arrays, in nested records and in values captured by a worker thread.

The rules for new failures, for the order of evaluation, for a destination
that an unfinished statement leaves alone and for an `Err` that stays hold
as for other types.

### Values

- A `Single` or `Double` is always a finite number. Infinity and NaN are
  refused as input, as a spelling and as a result.
- Rounding is IEEE round-to-nearest, ties to even. Negative zero and
  subnormal numbers are kept.
- A `Single` is kept as the 32 bits of IEEE binary32 in a 64-bit cell. A
  `Double` is the 64 bits of binary64.
- Native operations use typed LLVM arithmetic, without fast-math and without
  flush-to-zero.
- A cell that holds a number is never a root for the collector.

### Literals

- The type characters are `!` (`Single`), `#` (`Double`) and `@`
  (`Currency`). `1!` and `1#` are valid. The characters F, R and D after a
  number are refused.
- The compiler recognizes `@`, but `Currency` arithmetic is not built.

### Operators

- A `Single` or `Double` operand of `\` or `Mod` is rounded to a whole
  number, ties to even, before the checked division. Today the value is made
  a `Long` first; only with a `LongLong` operand do `\` and `Mod` work in
  `LongLong` (`tests/number-kinds/README.md`). When this work was finished,
  both operands and the result were always `LongLong`.
- Not built: the owner decided on 2026-12-05 that whole-number arithmetic is
  to be done in 64 bits (`../lang-doc/language-spec.md`, section 3.11).
- `^` gives a `Double`.

| Failure | `Err` |
|---|---|
| Zero to a negative power; a negative base to a power with a fraction | 5 |
| A result that is too large or not finite | 6 |
| `/` by zero | 11 |
| A text that is not a number, or that names Infinity or NaN | 13 |

A constant that is known to be invalid is refused when the program is built.

### Text

`Text.FromFloating` in UBECore gives the shortest text that reads back as
the same number:

- It uses the fewest significant digits that give the same value back. The
  nearest candidate wins; a tie goes to even.
- It takes the shorter of the plain form and the scientific form, and the
  plain form on a tie.
- It keeps a zero before a fraction, writes `E` in upper case without a plus
  sign and without leading zeroes, and writes negative zero as `-0`. Its
  decimal sign is always a full stop.

Since 2026-12-02 a number that becomes text in a program is written as VB6
writes it, by `Text.ShownFloating` (`tests/number-text/README.md`).
`Text.FromFloating` stays for code that needs the exact form.

### Where the algorithms are

- Exact reading, formatting, constant arithmetic, conversion and power are
  ordinary UBE code in UBECore.
- The power routine accepts a result only when the two ends of a directed
  interval round to the same bits. Exact dyadic results (m/2^k) are handled apart.
  It uses no mathematics library of the host.
- The compiler and a test program that uses `^` import only `KERNEL32.dll`
  (`llvm-readobj.exe --coff-imports <exe>`). No runtime to install and no
  mathematics DLL were added.
- At that time the private support bundle had 13 source files and 11 checked
  support roles.

## Changes to limits made with this work

- The fixed byte and block quotas of the runtime and the fixed collector
  workspace of 4096 records were removed. Sizes are worked out with checked
  arithmetic, and metadata grows under the existing rules for locks and
  ownership. An allocation failure can still be recovered from, with exact
  roots and an unchanged destination.
- Storage for source, projects, tokens, nodes, symbols and output grows past
  its earlier quotas. Gates accepted 129 modules, about 1.2 MiB of source,
  16,400 variables, 45,000 statements, and output of 33,619,968 bytes /
  525,312 lines. This shows those sizes work; it does not show that any size
  works.
- The storage of a procedure uses the stack for at most 128 cells and
  checked heap storage for a larger frame. 128 is no longer a limit on what
  is accepted. Tests run frames of 128, 129 and 4105 cells and check
  allocation failure, retry, refusal by call depth, kept text, restored
  roots and balanced ownership of frames. The wrapper of a managed worker
  has a fixed root frame of its own.
- The emission of a binary expression was split: a compiler frame of 4408
  bytes became frames of 2344 and 2504 bytes. This removed a link failure
  for the missing stack helper in an O0 build.

Limits that remain: indexes and file lengths are `Long`; the guards of the
parser, the layout pass and the work budget; the call-depth guard of 256;
and the time limit of 60 seconds for a native tool (it was 30 seconds and
was raised during the class-member work, [CLASS-MEMBERS.md](CLASS-MEMBERS.md)).
Large spill frames in the backend are a separate limit.

## Verification

Run commands from the repository root with
`rtk proxy powershell -NoProfile -File <script> <arguments>`.
Every listed O0/O2 numerical gate includes a changed-expectation negative control.

Paths below are relative to `$env:TEMP`:

- Seed: `ube dynamic storage d99d4536-7646-4a54-8cce-0051e5d4b511/build/UBE-Bootstrap.exe`.
- Original seed for the constant gate: `ube native intrinsics f844bb77-293e-4c69-af9f-cdb03f67bbb6/build/UBE-Bootstrap.exe`.
- Final compiler: `ube compiler rebuild bd4240e3-5cdd-434a-81d9-a09803a0aedf/generation-2/UBE.exe`.
- Earlier qualified helper compiler: `ube compiler rebuild dcba0bf3-4932-44b3-b729-9755ba31c152/generation-2/UBE.exe`.

| Script and arguments | Assertions / result | Evidence directory under TEMP |
| --- | --- | --- |
| `runtime/tests/floating-point/frontend/check.ps1 -SeedExe <seed> -CompilerExe <final>` | Nine source fixtures at O0/O2, worker negative controls and eight rejected inputs preserving output; PASS | `ube floating frontend e2db1859-c6d1-435a-8fb1-2fe65b37bc29` |
| `bootstrap/tests/native-values/check.ps1 -BootstrapExe <seed>` | Actual LLVM emitter: 84 fragments, 1366 vectors, exact bits/failure/Err/destinations; O0/O2 PASS | `ube native values c2d56185-8fa1-4d21-80b7-e48c52249144` |
| `std-lib/tests/floating-point/check.ps1 -CompilerExe <helper compiler>` | 97 exact decimal parsing and failure cases; O0/O2 PASS | UUID `278b074f-b2c2-4d78-a18c-32cf9573f65c` |
| `std-lib/tests/floating-point/formatting.ps1 -CompilerExe <helper compiler>` | 86 exact shortest texts, independent interval oracle, round trips and atomic failures; O0/O2 PASS | UUID `da1bff56-0891-4cfb-9028-73b8d8362f03` |
| `std-lib/tests/floating-point/power.ps1 -CompilerExe <helper compiler>` | 180 exact/domain cases at O0/O2, forced refinement, deterministic allocation failure and retry; PASS | UUID `fd5448d3-c359-42e5-82b9-1fbd882da606` |
| `std-lib/tests/floating-point/integer-conversions.ps1 -CompilerExe <helper compiler>` | 320 independent exact-rational conversion cases; O0/O2 PASS | UUID `9d3a86ee-2c0f-4bd0-8fce-11afaea6d1da` |
| `std-lib/tests/floating-point/arithmetic.ps1 -CompilerExe <helper compiler>` | 608 arithmetic cases and 152 comparisons against exact rationals; O0/O2 PASS | UUID `87f5c9ab-a738-4a37-9a1c-6dc6b4e0b6c6` |
| `bootstrap/tests/constant-values/check.ps1 -BootstrapExe <original seed>` | 137 constant vectors, including powers and invalid domains; O0/O2 PASS | `ube constant values 3616c8ba-3f32-4232-9360-7e5f4df0d131` |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <final> -BootstrapExe <seed> -CompilerOnly` | 518 final-compiler CLI assertions, deterministic output and backend failure/timeout recovery; PASS | `ube compiler conformance ddcb028b-b437-4155-bc7b-759bed9c0a55` |
| `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <seed>` | Current-source single/two-worker determinism, simultaneous requests, cancellation, new failure, cleanup, overflow and publication/backend recovery; PASS | `ube concurrent compilation 81ba7175-7992-461a-b6fc-6f17b208fd86` |

The seed's part of the common conformance passed in a separate run of seed
and compiler: 1004 assertions in
`ube compiler conformance 68a6dc56-d041-4648-a0f7-364193102e2f`.

The helper compiler is older than the last corrections to frames, worker
wrappers and expression emission. It verifies the library algorithms, which
did not change. The gates with the final compiler verify the whole. The
oracles do not try every pair of floating-point operands.

### Rebuild comparison

Command: `bootstrap/tests/self-hosting/rebuild-check.ps1
-InitialCompilerExe <afb4bdc8 generation-2/UBE.exe>
-FirstGenerationDirectory <b1909b95 first self-build>`.

The first self-build was built from current sources in
`ube compiler rebuild b1909b95-2f5c-4da8-84fb-e39ea2c215b3` (30,935 ms).
The comparison reused that package and built the second self-build in
`ube compiler rebuild bd4240e3-5cdd-434a-81d9-a09803a0aedf` (29,216 ms).
Both source ledgers and all native assets matched the current files.
LLVM matched byte for byte, SHA256
`BED973DBF3A0E12AE5BAE2A608AD78EA6D7C11BEC3484D7AAB2FD348BF06B8AA`.
The executables differed only in the PE COFF time stamp.

### Frames and managed memory

`runtime/tests/frame-storage/boundary-check.ps1 -CompilerExe <795b2d3a compiler>`
passes first/last-cell execution at O0/O2 (UUID `bdd6750e-7e11-47b6-afa4-4e01a37c4928`).
`lifetime-check.ps1` in that directory passes injected allocation failure,
Err 7/retry, depth Err 28/recovery, preserved String roots, zero live owned
frames and restoration of the pre-Main root head before disposal, plus its
negative control (UUID `d7b2f350-ef8c-486d-a7fa-dc39d895620e`).

`runtime/tests/managed-text/text-check.ps1` passes full text/5000 retained
strings (UUID `dbd8a0ae-04e2-4a2d-9bbe-71bb050f85df`), and
`-AllocationFailure` asserts two refused allocation attempts, preserved
destination/roots and recovery (`a14d0c11-631f-43c9-bc12-dd95f7c106de`).
The `-Threads` gate passes retained payloads and concurrent collectors
(`18f3dfd7-1803-46fe-956c-84d70f6d662a`, afb4bdc8 second self-build).
These are O0/O2 gates with negative controls.
`fault-check.ps1 -ProgramIR <CollectorFast.ll>` in the same directory passes
ordinary faults, `-Growth`, `-Graph` (5000 records) and `-Rendezvous`;
their evidence is recorded in the managed-text test README.

### The manual

The `Single`, `Double` and `Mod` examples of the manual were taken from the
HTML and built with the final compiler at O0/O2: six positive executions
returned zero and six changed-result controls returned one. Evidence:
`%TEMP%/ube numeric manual examples 4cf3c351-b49d-4905-868d-6094f3b21860`.

The HTML validator passed 274 public pages in a temporary copy, evidence
`%TEMP%/ube numeric documentation 0170d7eb-8a8c-40b8-9cef-823034108c2b`.
How the pages look and behave in a browser was not verified; no browser tool
was available.

## Not covered by this work

`Currency`, `Decimal`, `Date`, and floating-point source in the seed.
