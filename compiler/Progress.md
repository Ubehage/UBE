# Compiler development handoff

This file holds only the work in progress and what is needed to resume it.
`../Hierarchy.md` defines what each planning file holds.

## Where finished records live

Other documents that say "evidence is in `compiler/Progress.md`" refer to
records that now live in these files:

| Finished work | Record |
|---|---|
| If/ElseIf condition error correction (2026-11-28) | `tests/if-errors/README.md` |
| Compiler project location and checked-in compiler project | `RECORDS.md` |
| Checked integer operations and Unicode scalar codecs | `RECORDS.md` |
| Class instance members | `CLASS-MEMBERS.md` |
| `IS_IN_IDE` and hosted execution | `IDE-CONTEXT.md` |
| Exit Loop and loop dependencies | `LOOP-CONTROL.md` |
| Single and Double support | `FLOATING-POINT.md` |
| Managed String and text-library support | `TEXT-SUPPORT.md` |
| Concurrent compilation | `CONCURRENCY.md` |
| Runnable compiler, self-hosting, native lowering and all earlier bootstrap gates | `../bootstrap/RECORDS.md` |

## Active task: align the compiler with the language definition

Started 2026-11-30. The language is defined by `../lang-doc/UBE-language.md`
(Visual Basic 6 plus the owner's additions). The ordered work list is the
section "Align the compiler with the language definition" in `Roadmap.md`.

**Current item: remove the forms that are not VB6.**

Scope, from `Roadmap.md`: declaration initializers (`Dim x As T = value`, 68
uses in the compiler and UBECore), `IsNot`, `Exit Loop`, `Exit While`, and
yes/no library results typed `Long` instead of `Boolean`. Not started; the
owner asked on 2026-11-30 to stop after the previous item and wait for him.

Finished items and their records: VB6 source headers
(`tests/source-headers/README.md`), VB6 names and declarations
(`tests/type-characters/README.md`).

Carried over, not part of an item:
- `compiler/tests/ide-context/loading-probe.bas` skips tokens with `Line > 2`;
  correct, but no longer tied to a two-line header.
- `bootstrap/tests/concurrent-compilation/check.ps1` is one of the three known
  failing gates, so the position expectations inside it are unconfirmed.
- `bootstrap/tests/shared-storage/check.ps1` timed out once at 1500 s with an
  empty log and has passed in seconds on every run since; cause not found.
- `bootstrap/README.md`, `bootstrap/DESIGN.md` and `bootstrap/MODULE-PARSING.md`
  still speak of "native source envelopes"; `GRAMMAR-WORDS.md` still lists
  `UBE_Name` because it is generated from the old `ube.ebnf`.

Standing arrangement with the owner: at each completed step, update the project
status in the root `README.md`, commit and push.

Paused earlier work is not in this file. The code clean-up and the
architecture-review follow-up are listed in `Roadmap.md` under "Paused earlier
work"; their notes are in `RECORDS.md`.
