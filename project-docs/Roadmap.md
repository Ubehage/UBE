# UBE roadmap

The long-term goal is a complete compiler that builds itself, a standard
library, a debugger and a native IDE. This file lists the phases of that work
and what must be true before a phase counts as finished.

The phases are ordered by dependency. Work on a later phase may start early,
but a phase is finished only when its exit criteria are met.

## Markers

- `[ ]` Not started
- `[~]` In progress
- `[x]` Complete and verified
- `[!]` Blocked; add a short explanation and a link to the issue or design note

## Phases

| | Phase | What it delivers | Exit criteria | Record |
|---|---|---|---|---|
| `[x]` | 1. Agree on the error rules | The language documents and the manual pages agree: a failed call returns nothing, the failed statement is skipped by default, the caller's handler is used, and cleanup is explicit | An audit for contradictions in that scope; the documentation validator passes; undecided points are written down | `../lang-doc/language-spec.md` section 3.4; `../docs/ROADMAP.md` |
| `[x]` | 2. Define what the bootstrap accepts | `../lang-doc/bootstrap-profile.md` and the compiler acceptance plan | Every accepted feature has a result that a test can observe; what is excluded gets a diagnostic, not a guess | `../compiler/ACCEPTANCE.md` |
| `[x]` | 3. Prove the native error flow | The prototype in `../bootstrap/tests/failure-flow/` | Exact assertion results with optimization off and on: success while `Err` holds an old error; no assignment when the statement fails; a handler is not entered again; explicit cleanup; earlier effects kept | `../bootstrap/tests/failure-flow/README.md` |
| `[x]` | 4. Source to native code for scalars, in VB6 | A `.UBE` project loader with several ordered modules from the start, a source reader, a parser, semantic checks and LLVM output | Manifest validation and ordered loading of several modules are asserted first. Then real UBE test programs are compiled and match the same expected results, including the negative and recovery cases. LLVM text written by hand is not enough | `../bootstrap/RECORDS.md` |
| `[x]` | 5. Extend the bootstrap with what the compiler needs | Checked arithmetic, source buffers, arrays and records, library calls, explicit operating-system I/O | For each addition: tests of values and ownership, input bounds, allocation failure and the passing on of errors | `../bootstrap/DEPENDENCIES.md`; `../bootstrap/RECORDS.md` |
| `[x]` | 6. Build the compiler in UBE | The compiler sources and the UBECore modules they need | The VB6 bootstrap builds the compiler; the compiler builds itself; the outputs are the same from build to build; the shared conformance tests agree | `../bootstrap/SELF-HOSTING.md`; `../compiler/CONCURRENCY.md` |
| `[~]` | 7. Complete the language and the product | The rest of the language, the standard library, debugging, the IDE, the samples and the documentation | Their requirements and the release gates pass on every target that is claimed | `../compiler/Roadmap.md`; `../Release-Requirements.md` |

The current goals inside phase 7 are in [`../Workplan.md`](../Workplan.md).
The compiler's own items are in `../compiler/Roadmap.md`.

## Keeping this file correct

- Update this file in the same change that finishes a phase or changes its
  scope. Keep finished phases in the table.
- Do not mark a phase finished because a first implementation exists. Its
  tests, diagnostics and documentation must meet the exit criteria.
- When a decision changes the language, update
  [`../lang-doc/language-spec.md`](../lang-doc/language-spec.md) first or in the
  same change. For project, project-group and resource files, update
  [`../lang-doc/project-files.md`](../lang-doc/project-files.md).
- [`../Hierarchy.md`](../Hierarchy.md) says what each planning file holds.
