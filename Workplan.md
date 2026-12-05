# UBE workplan

This file holds the current goals of the whole repository and one short note
that says where to resume. `Hierarchy.md` says what each planning file holds.

| For | Read |
|---|---|
| The owner's requirements for the next release | `Release-Requirements.md` |
| The long-term phases and their exit criteria | `project-docs/Roadmap.md` |
| The items of one module | that module's `Roadmap.md` and `Progress.md` |
| The record of a finished feature | the feature document or the test folder's `README.md` in its module |

## Where to resume

- **Documentation cleanup, paused on 2026-12-05 (unfinished, not committed).**
  Every document was being rewritten to say what is true now, once, and then
  checked by an independent agent for lost definitions. The state before it is
  commit `5237b37`; git-ignored documents are copied in
  `%TEMP%\ube ignored docs backup 2026-12-05`. State when paused:
  - Cleaned, checked and corrected: `lang-doc/error-handling.md`,
    `threading.md`, `managed-memory.md`, `foreign-abi.md`,
    `bootstrap-profile.md`; `project-docs/` and this file; the test READMEs
    under `compiler/tests`, `runtime/tests`, `std-lib/tests`; `docs/*.md`.
    `lang-doc/closure-audit.md` and `adaptive-functions.md` are deleted
    (checked: nothing lost).
  - `lang-doc/language-details.md`, `conversion-table.md`, `project-files.md`:
    cleaned and checked; the corrections from the check were being applied
    when paused and may be half done. Three rules must be in
    `language-details.md` before `lang-doc/language-spec.md` and
    `language-definition.md` may be deleted: a comment may follow the
    line-continuation `_`; the words UBE adds are reserved and `[Name]` is the
    way round; `Intrinsic` only in a standard module.
  - `compiler/*.md` (not the tests): cleanup was in progress when paused; some
    files are rewritten, some not; not checked. `compiler/Roadmap.md` needs
    open lines for: put `Exit Loop` back; every bound a `LongLong`;
    whole-number arithmetic in 64 bits (`lang-doc/UBE-language.md` 3.11,
    changed by the owner on 2026-12-05; documents that say "at least `Long`"
    must follow);
    `AndAlso`/`OrElse` still accepted in `#If`; `Class_Initialize` and
    `Class_Terminate` refused.
  - `bootstrap/*.md` and `runtime/`, `std-lib/`, `IDE/` documents: cleaned;
    their independent checks were running when paused and gave no result.
  - Still to do after the checks: delete the two old lang-doc files; rename
    `UBE-language.md` to `language-spec.md` (the owner wants that name to be
    the authority) and fix every link; rewrite `lang-doc/README.md`; fix the
    stale pointers in `docs/CLAUDE.md`, `lang-doc/CLAUDE.md`, `navigation.md`;
    move the six contracts that describe the compiler out of `bootstrap/`;
    fix `std-lib/tools/build-vb6-inventory.ps1` and regenerate its file.
- The language is defined by `lang-doc/UBE-language.md`: Visual Basic 6 plus
  the owner's additions.
- The current goal is to bring the compiler in line with that definition. The
  ordered list is in `compiler/Roadmap.md`, section "Align the compiler with
  the language definition". The item in hand is in `compiler/Progress.md`.
- How to build, and how to run every test gate, is in `bootstrap/CLAUDE.md`.
  Some gates are known to fail from unfinished earlier work;
  `compiler/Roadmap.md` names them.

## Status markers

- `[ ]` not started
- `[~]` in progress
- `[x]` complete and verified
- `[!]` blocked, with the reason and the decision that is needed

## Current goals

- [~] Bring the compiler and the UBE libraries in line with
  `lang-doc/UBE-language.md`, with source-level debugging and compilation that
  is safe on several threads. Items: `compiler/Roadmap.md`. The requirement
  that the compiler is multithreaded: `project-docs/Development-Plan.md`.
- [ ] Put `Exit Loop` back into the compiler. It is the owner's addition
  (`lang-doc/UBE-language.md` section 3.12) and was removed in commit
  `9792834`. Earlier record: `compiler/LOOP-CONTROL.md`. Item:
  `compiler/Roadmap.md`.
- [~] Let the compiler find the standard library by itself, so that a project
  lists only its own sources. Decision:
  `project-docs/Architecture-Decisions.md`. State: `compiler/Roadmap.md`.
- [~] List every VB6 runtime name and decide which belong to the compiler and
  which to UBECore. See `compiler/LANGUAGE-SURFACE.md` and
  `std-lib/INVENTORY.md`. The names are covered. The exact UBE signatures, and
  the points where sources disagree on meaning, are open.
- [ ] Make the native runtime part of UBECore. Decision:
  `project-docs/Architecture-Decisions.md`, section "Runtime ownership". Item:
  `compiler/Roadmap.md`.
- [ ] Deliver the native IDE, the accepted samples and the complete offline
  manual, each against compiler support that has been shown to work.
- [ ] Finish the acceptance of the public manual: checking and running the
  examples, and browser checks of rendering on all pages, keyboard use,
  screen readers, preferences and offline use. The limits met so far are in
  `docs/ROADMAP.md` and `docs/VERIFICATION.md`. Item 1 of `Owner-ideas.md`
  stays active.

## Architecture review follow-up

This work started on 2026-11-28 and is paused. The decisions are in
`project-docs/Architecture-Decisions.md`. The notes are in
`compiler/RECORDS.md`, section "Paused work". The full review is in the local file `Agent-ideas.md`.

- [~] Stop a compilation that was asked to stop, in every long phase of the
  compiler and while the native backend runs. A stopped request must be told
  apart from a failed one, and ownership must be kept. The checks before a
  native tool starts and while it runs pass a focused gate. The emitter checks
  for a stop request within 256 charges, and its focused assertions pass. The
  front end, and the diagnostics and publication of a whole request, are open.
  Record: `compiler/RECORDS.md` and
  `compiler/tests/scanner-cancellation/README.md`.
- [~] Enforce the rules for runtime values and the collector, while keeping
  the low-level byte and native capabilities. Checked `String` publication and
  the support-only roles pass their focused gate
  (`compiler/tests/primitive-authority/`). The final integration gates are
  open.
- [~] Refuse a build that overlaps another build to the same output. The
  focused gates for leases, aliases, cleanup, real replacement and mixed
  processes pass (`bootstrap/tests/output-publication/`). The final gate with
  several requests at once is open. The older tests of atomic publication do
  not cover this rule.
- [~] Finish the definitions of what was decided for the retry of a failed
  `Static` initialization, for library memory shared inside one program, and
  for `\` and `Mod` with `Currency` and `Decimal`. Building these features is
  separate work.
- [~] Resolve the remaining findings of the review. A feature that is known to
  be unsupported does not become a promise by being listed there.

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
