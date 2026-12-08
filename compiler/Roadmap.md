# UBE compiler roadmap

This is the plan of record for the compiler. It follows the steps of
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 11.3, which says what each step builds and which gates end it. A
finished item names its record. The task in hand, with its plan, is in
[Progress.md](Progress.md).

The language is defined by
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md): Visual Basic 6
plus the owner's additions. What VB6 does is measured in
[vb6-measurements/](vb6-measurements/).

The compiler is being rewritten from nothing. On 2026-12-06 Claude proposed
to tag the last commit, delete the old code from `main`, and start the new
compiler from the VB6 seed; the owner answered: "Please go ahead." and later
confirmed: "I absolutely approved removing all the old code. A pile of poo
can never be turned into a castle." (Target-Design 11.1). Commit 76066fc removed the earlier
compiler, bootstrap, runtime and library code; the Git tag
`old-compiler-final` keeps all of it, with the earlier repair route and task
lists (`git show old-compiler-final:compiler/Roadmap.md`). The new compiler is
built on `main` with the final folder names (Target-Design 11.1).

Marks: `[x]` finished, `[~]` in progress, `[ ]` open, `[!]` blocked (with the
reason). The *seed* is the VB6 build of the new compiler (Target-Design 5.3).

## Steps

- [x] **S0. Baseline** of the earlier compiler, taken before it was removed.
  Procedure, results and evidence: Target-Design 11.3, S0.
- [ ] **S1. The VB6 comparison suite** (11.3; design 9.2). `run-probes.ps1`,
  `ProbeOutput.bas`, a probe for every finding of
  [vb6-measurements/](vb6-measurements/), V1-V8, A.4 and A.5, recorded native
  and P-code; the section 12 measurements marked S1 and S2. Runs alongside
  S2 (11.3).
- [~] **S1a. VB6 on a clean machine** (11.3; design 5.2). Done 2026-12-06 on
  the VirtualBox machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 SP6 without
  add-ins): the bootstrap builds there, `[VBCompiler]` is honoured (console,
  large-address-aware), the IDE opens the project with no message, and the
  six bootstrap gates pass. Record:
  [`../bootstrap/README.md`](../bootstrap/README.md), "Verification". Open:
  whether an IDE save keeps `VersionCompanyName=""`.
- [~] **S2. The chain skeleton, the front end and exact constants** (11.3;
  design 5, 6.1-6.12, 6.20). Done: the VB6 bootstrap (`../bootstrap/`:
  `UBE-Bootstrap.vbp`, the VB6 host modules of 5.6 with `BootstrapChain`),
  the shared `src/CompilerCommand.bas` (5.11), `Compiler.UBE`, `UBECore.UBE`
  and six gates with `tests/run-gates.ps1`, verified on the VB6 machine
  2026-12-06 (record: [`../bootstrap/README.md`](../bootstrap/README.md),
  "Verification"); `OperatorRules`, the one rule table (6.9), verified on
  the VB6 machine 2026-12-06 (record:
  [`../std-lib/tests/operator-rules/README.md`](../std-lib/tests/operator-rules/README.md));
  `SoftFloat`, exact `Single` and `Double` constants (6.9), verified on the
  VB6 machine 2026-12-07 after its review's fixes (record:
  [`../std-lib/tests/soft-float/README.md`](../std-lib/tests/soft-float/README.md));
  P0, loading the project, with the diagnostics of 6.20 and the first parallel
  job, verified on the VB6 machine 2026-12-07 (record:
  [`tests/diagnostics/README.md`](tests/diagnostics/README.md)); P1 and P3,
  decoding and scanning with `/dump:tokens`, verified 2026-12-07 (record:
  [`tests/pass-dumps/README.md`](tests/pass-dumps/README.md)); P4, parsing
  the language of VB6 with `/dump:syntax`, and its UBE additions, verified
  2026-12-07 (same record); the constant folder (6.10) with 128-bit whole
  numbers, verified 2026-12-07 (record:
  [`tests/constant-folding/README.md`](tests/constant-folding/README.md)); P2,
  `#If` and `#Const`, verified 2026-12-07 (record:
  [`tests/scanner-and-if/README.md`](tests/scanner-and-if/README.md)); P5,
  collecting each file's names and symbols with `/dump:symbols` and VB6's
  rules for names declared twice, verified 2026-12-08 (record:
  [`tests/declarations/README.md`](tests/declarations/README.md)); P6,
  the build's tables, every declaration's type, the values of `Const`,
  `Enum` and `Optional` and the layouts, verified 2026-12-08 (record:
  [`tests/constants/README.md`](tests/constants/README.md)); P7a, the
  bound tree of every procedure body for the language of VB6 with VB6's
  binding errors and `/dump:bound`, verified 2026-12-08 (record:
  [`tests/binding/README.md`](tests/binding/README.md)). Next,
  in the work order of [Progress.md](Progress.md): the rest of P7 and P7b with
  diagnostics and `/dump` (with `HostWork.RunWork` at the first parallel
  job), then the library's `WholeArithmetic` and `Machine` in full UBE
  (checked by that front end; they make `../std-lib/UBECore.UBE` a valid
  project), and a minimal UBE host. Exit: the gates
  listed for S2 in 11.3, ending with the seed running its own shared source
  through P0-P7b with zero diagnostics; the seed's front-end time recorded.
- [ ] **S3. The core, the mechanism and the library's base** (11.3; design 2,
  3, 4, 6.13-6.18, 7.2, 7.9, 8.2-8.4). P8-P11, native types, `Asm`, the start
  code and allocator in `../std-lib/src/win-lib/`, `String` basics, debug
  information, the object cache, determinism. From here each step records
  the seed's time to compile its own source and its count of unsupported
  constructs (root `CLAUDE.md` time rule).
- [ ] **S4. Arrays, text, files and processes** (11.3; design 7.3, 7.5, 8.5).
- [ ] **S5. Classes, in single-thread mode** (11.3; design 7.7). Exit includes
  zero unsupported constructs in the compiler's own source.
- [ ] **S6. The first self-build** (11.3; design 5.3). `BootstrapChain.bas`;
  generations 1-3 byte-identical; the self-build time becomes the baseline;
  `../bootstrap/bin/UBE.exe` replaces the seed as the gates' compiler.
- [ ] **S7. Threads** (11.3; design 6.19, 7.10).
- [ ] **S8. The rest of VB6, a feature at a time** (11.3; design 7.4, 7.7,
  8.4, 8.5). Exit includes deleting `src/Vb6LibraryNames.bas` and the
  binder's `NotBuilt` path for library names (P7a, 2026-12-08): every name
  of VB6's library is then in the library itself. Until then the gate
  `tests/binding` fails when a listed name is already declared by the
  library, so the list only shrinks.
- [ ] **S9. Cycles and links** (11.3; design 7.7, spec 3.1).
- [ ] **S10. Forms and the IDE** (11.3; design 6.21, 7.8, spec 5).

## Documents to correct as steps land

Target-Design 11.4 lists the `lang-doc/` documents that contradict the design.
Each is corrected by the step that builds the part it describes, before that
step's exit.
