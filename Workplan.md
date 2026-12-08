# UBE workplan

This file holds the current goals of the whole repository and one short note
that says where to resume. `Hierarchy.md` says what each planning file holds.

| For | Read |
|---|---|
| The owner's requirements for the next release | `Release-Requirements.md` |
| The long-term phases and their exit criteria | `project-docs/Roadmap.md` |
| The design of the new compiler, library and build chain, and the order of its steps | `project-docs/Target-Design.md` |
| The items of one module | that module's `Roadmap.md` and `Progress.md` |
| The record of a finished feature | the feature document or the test folder's `README.md` in its module |

## Where to resume

- **The rewrite.** On 2026-12-06 Claude proposed to tag the last commit,
  delete the old code from `main`, and start the new compiler from the VB6
  seed; the owner answered: "Please go ahead." and later confirmed: "I
  absolutely approved removing all the old code. A pile of poo can never be
  turned into a castle." UBE is rebuilt from nothing to
  `project-docs/Target-Design.md`. Commit `76066fc` removed the earlier
  compiler, bootstrap, runtime and library code; the Git tag
  `old-compiler-final` keeps it. Step S0 (baseline) is done; its record is in
  Target-Design 11.3.
- **Done: the VB6 bootstrap**, the first part of step S2, verified on the VB6
  virtual machine `UBE Build W11` on 2026-12-06 (record:
  `bootstrap/README.md`, "Verification").
- **Done: `OperatorRules`**, the one rule table of operators and
  conversions, verified on the VB6 machine on 2026-12-06 (record:
  `std-lib/tests/operator-rules/README.md`).
- **Done: `SoftFloat`**, exact `Single` and `Double` arithmetic and
  conversions for constants, verified on the VB6 machine on 2026-12-07
  after the fixes from its independent review (record:
  `std-lib/tests/soft-float/README.md`).
- **Done: P0, loading the project**, the front end's first pass, verified
  on the VB6 machine on 2026-12-07 (record:
  `compiler/tests/diagnostics/README.md`).
- **Done: P1 and P3, decoding and scanning the source**, verified on the
  VB6 machine on 2026-12-07 (record: `compiler/tests/pass-dumps/README.md`).
- **Done: P4, parsing the language of VB6 and UBE's additions**, verified
  on the VB6 machine on 2026-12-07 (record:
  `compiler/tests/pass-dumps/README.md`).
- **Done: the constant folder (6.10)**, verified on the VB6 machine on
  2026-12-07 (record: `compiler/tests/constant-folding/README.md`).
- **Done: P2, `#If` and `#Const`**, verified on the VB6 machine on
  2026-12-07 (record: `compiler/tests/scanner-and-if/README.md`).
- **Done: P5, collecting each file's names and symbols**, verified on the
  VB6 machine on 2026-12-08 (record: `compiler/tests/declarations/README.md`).
- **Done: P6, working out the declarations** (types, constant values,
  layouts), verified on the VB6 machine on 2026-12-08 (record:
  `compiler/tests/constants/README.md`).
- **Resume here: P7, Bind**, `compiler/Progress.md` work item 3. The
  owner asked to be asked before the next part is started.
- **In hand: the rest of S2**, in the work order of `compiler/Progress.md`:
  the front end, with S1 (the VB6
  comparison suite) alongside. Before any code, read the rules at the top of
  that work order: take only the first open item; name its gate first; it is
  finished only when the gate passes on the VB6 machine; nothing in full UBE
  before S3. Steps: `compiler/Roadmap.md`.
- VB6 runs only on the VB6 machine, never on the owner's PC (the owner,
  2026-12-06: "Wait for the VB6 machine."). Any agent that starts VB6 builds
  with `/make` only, never types into a window on the owner's PC, and closes
  every VB6 it started on every path.
- Nothing compiles programs yet, so there is no self-build time to watch until
  the seed compiles its own source (S3).

## Status markers

- `[ ]` not started
- `[~]` in progress
- `[x]` complete and verified
- `[!]` blocked, with the reason and the decision that is needed

## Current goals

- [~] Build the new compiler to `project-docs/Target-Design.md`, step by step
  (S1-S10 of its section 11.3), up to the first byte-identical self-build (S6)
  and then threads, the rest of VB6, cycles, forms and the IDE. Items:
  `compiler/Roadmap.md`.
- [ ] Rebuild the standard library (`std-lib/UBECore.UBE`,
  `std-lib/src/portable/`, `std-lib/src/win-lib/`) as Target-Design sections
  2, 3, 7 and 8 describe, as the compiler steps need it. Reference:
  `std-lib/INVENTORY.md`.
- [ ] Deliver the native IDE, the accepted samples and the complete offline
  manual, each against compiler support that has been shown to work.
- [ ] Bring the public manual (`docs/`) in line with the rewrite: it still
  describes the earlier compiler and its files. Then finish its acceptance:
  checking and running the examples, and browser checks of rendering on all
  pages, keyboard use, screen readers, preferences and offline use. The limits
  met so far are in `docs/ROADMAP.md` and `docs/VERIFICATION.md`. Item 1 of
  `Owner-ideas.md` stays active.

The earlier workplan's goals and its paused architecture-review follow-up
described the earlier compiler; they are in the tag
(`git show old-compiler-final:Workplan.md`).

## Finished work that is recorded only here

Documentation redesign of 2026-11-20. No other file in the repository holds
these results. Later runs of the validator and of the example check are in
`docs/ROADMAP.md`.

- All 274 original public HTML pages were assessed and every disposition was
  reconciled: 270 reworked originals, four deletions and 73 additions, 343 HTML
  files in total.
- The content, layout and navigation pass was done, and search and indexes
  were synchronized. Static validation passed all 343 files. First-program
  execution passed 22 assertions at O0/O2. The latest offline archive passed
  extraction/hash and static checks (350 reader files plus unchanged LICENSE).
  All 766 displayed blocks have individual review/evidence records; exact
  block hashes agree.

Maintenance tools and evidence for the manual are under the ignored folders
`docs/assets/tools` and `docs/.work`.
