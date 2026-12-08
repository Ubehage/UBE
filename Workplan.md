# UBE workplan

This file holds the current goals of the whole repository and one short note
that says where to resume. `Hierarchy.md` says what each planning file holds.

| For | Read |
|---|---|
| The owner's requirements for the next release | `Release-Requirements.md` |
| The vision, the steps and what each step needs | `project-docs/Roadmap.md` |

## Where to resume

- **Starting over, 2026-12-08.** The owner deleted all code, language
  definitions and design documents, keeping only the agent instructions, the
  root files, `docs/` and `media/`. The deleted state is kept under the Git
  tag `second-rewrite-final`; the one before it under `old-compiler-final`.
  Neither is a source for the new work: nothing comes back because it
  existed.
- **The plan** is `project-docs/Roadmap.md`. The owner answered its questions
  on 2026-12-08.
- **Done: step 0**, approved by the owner on 2026-12-08:
  `lang-doc/language-spec.md` (the language) and `lang-doc/compiler-source.md`
  (what the compiler's own source may use).
- **Done: step 1**, 2026-12-08: the first programs compile and run, the same
  as VB6 (`compiler/first-program.md`). Pushed to GitHub as the owner asked:
  "If you get done with step 1. then update the readme status-section, and
  push to Githib. Then carry on with step 2."
- **Resume here: step 2** (`compiler/Progress.md`). Before any code: the
  step's short design note, and an independent agent's check that
  everything it needs is in the step.
- VB6 runs only on the build machine `UBE Build W11`. The compiler and test
  programs may run on the owner's PC, hidden (`Agent-permissions.md`).

## Status markers

- `[ ]` not started
- `[~]` in progress
- `[x]` complete and verified
- `[!]` blocked, with the reason and the decision that is needed

## Current goals

- [ ] Build the compiler, the standard library and the build chain, step by
  step, as `project-docs/Roadmap.md` orders them.
- [ ] Bring the public manual (`docs/`) in line with the new language when it
  exists: it still describes the earlier compiler. Item 1 of
  `Owner-ideas.md` stays active.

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
