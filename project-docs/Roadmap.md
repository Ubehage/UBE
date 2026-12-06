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
| `[x]` | 2-6. The earlier compiler | A VB6 bootstrap compiler, then a compiler in UBE that built itself | Met; the S0 baseline in `Target-Design.md` 11.3 records the last verification. On 2026-12-06 Claude proposed to tag the last commit, delete the old code from `main` and start the new compiler from the VB6 seed; the owner answered: "Please go ahead." and later confirmed: "I absolutely approved removing all the old code. A pile of poo can never be turned into a castle." Commit 76066fc removed that code | the Git tag `old-compiler-final`; `Target-Design.md` 11.2 and 11.3 (S0) |
| `[~]` | 7. Rebuild the compiler to the target design, to its first self-build | VB6 builds the real compiler from its own source; the VB6 comparison suite; the front end, the core, the library's base, arrays, text, files, classes | Steps S1-S5 and S6 of [`Target-Design.md`](Target-Design.md) section 11.3, each with its exit gates; generations 1, 2 and 3 byte-identical | `../compiler/Roadmap.md` |
| `[ ]` | 8. Complete the language and the product | Threads, the rest of VB6, cycles and links, forms, debugging, the IDE, the samples and the documentation | Steps S7-S10 of `Target-Design.md` 11.3; the owner's release requirements and the release gates pass on every target that is claimed | `../compiler/Roadmap.md`; `../Release-Requirements.md` |

The current goals are in [`../Workplan.md`](../Workplan.md).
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
