# Specification audit, 2026-11-30

> **File names in this record.** It was written on 2026-11-30 and is kept as
> written, here and in [`spec-audit/`](spec-audit/). The `language-spec.md` and
> `language-definition.md` it audits were the earlier documents, deleted on
> 2026-12-05 (see git history before commit `d726d26`). The
> `UBE-language.md` it names was renamed `lang-doc/language-spec.md` on
> 2026-12-05 and is the language definition today. Paths to compiler,
> bootstrap, runtime and library code (`compiler/src/`, `compiler/tests/`,
> `bootstrap/`, `runtime/`, `std-lib/src/` and the like) name the earlier
> code, removed in commit 76066fc on 2026-12-06 and kept under the Git tag
> `old-compiler-final`.

The owner asked for a complete verification of the UBE specifications against
his vision of an enhanced Visual Basic, on the assumption that text written by
the earlier AI agent (Codex) is not true merely because it is written.

This is the result. The detailed findings, one file per reviewed document, are
in [`spec-audit/`](spec-audit/).

> **After the audit, 2026-11-30.** The owner did not go through the tables
> below. He defined the language instead: Visual Basic 6 plus self-referencing
> types, multithreading, what self-compilation needs, and silent errors. He also
> confirmed the error model as the compiler implements it, so rows B1 and B2 are
> his decision and not a departure to fix. The result is
> [`../lang-doc/UBE-language.md`](../lang-doc/UBE-language.md), which replaces
> the recommendations in this report. The report is kept as the record of what
> was found.

## Verdict

**The foundation is not wrong, but the specification cannot be trusted as it
stands.**

- The base really is Visual Basic 6. Of about 500 rules read one by one, about
  230 match VB6.
- The compiler stands on the sound part. It parses a small VB core (modules,
  variables, constants, `Type`, `Sub`/`Function`, `If`, `Do`, `While`, `For`,
  `GoTo`, `On Error`, classes, `New`, strings). It recognises 145 keywords and
  uses 78. Most of what is questioned below is text that nothing has been built
  on.
- Around that core the specification has five kinds of problem:
  1. **It claims approvals it cannot show.** Of 58 places that say you decided
     something, 11 rest on your own words.
  2. **It breaks your promise that VB6 code compiles**, in more than twenty
     places, without recording a decision for any of them.
  3. **It imports vocabulary from VB.NET and elsewhere** that you are not on
     record as asking for.
  4. **Much of it is not language at all** but compiler and runtime design,
     test notes and project history.
  5. **The documents contradict each other**, and call themselves "frozen"
     while listing their own open questions.

The reviewers reported about 360 findings. Many are the same issue seen from
several documents; there are roughly 70 distinct ones. Sections A to E below
turn them into decisions for you.

## How the audit was done, and its limits

- Nine independent reviewers each read one part completely, rule by rule:
  the grammar; the language specification in three parts; the expanded language
  definition in three parts, with threading and managed memory; the smaller
  documents; and a register of every claimed owner decision.
- They were told to treat "the owner approved" as a claim to be traced, never
  as evidence.
- **Nothing was compiled with VB6.** Every statement about VB6 is from
  knowledge. The headline items in this report are ones I am confident of.
  Where a reviewer was unsure, the detailed file says "not confirmed".
- "The grammar rejects X" comes from reading the grammar by hand, not from
  running a parser.
- I checked a sample of the reviewers' quotations against the files (the README
  promise, the identifier rule in the grammar, the error-propagation sentence)
  and they were accurate.

## What you decided during the audit

Recorded in your own words in
[`spec-audit/owner-decisions-during-audit.md`](spec-audit/owner-decisions-during-audit.md).

| Topic | Your decision |
|---|---|
| `Print`, `Spc`, `Tab` | Not language statements. They are leftovers from text-based BASIC and exist only on objects. |
| A `Type` that contains itself | Mandated. UBE must support self-referencing and cross-referencing types. |
| Form variables after `Unload` | Approved: variables referring to the unloaded object become `Nothing`. |
| `Form.Show` after `Unload` | Must always work and load the form automatically. The specification says the opposite in three places and has to change. |

## A. The question everything else hangs on

Your README says, in text you typed yourself on GitHub:

> Will UBE compile existing VB6 projects? **Yes. All valid VB6 code is intended
> to compile in UBE.** […] existing VB6 code will compile without modification,
> but certain VB6 quirks may behave differently.

The specification does not keep this. It rejects ordinary VB6 source such as
`Dim s$`, `Const MAX = 10`, `x = Left$(s, 1)`, `Text1 = "abc"`, `Now + 1`,
`#10/13/2026#`, `Optional n As Long`, and `Private Declare` inside a form. It
also requires every file to begin with a new `UBE SOURCE 1 MODULE` header.

**You need to choose one of two meanings:**

1. **VB6 source compiles unchanged.** Then nearly every row in section B goes
   back to the VB6 behaviour, and the new header becomes optional.
2. **UBE is VB6-like, and old source is converted by an import tool.** Then the
   README promise changes, and each row in section B needs your explicit yes.

My recommendation is the first, because it is what you wrote, and because your
rule "like VB6 unless it contradicts a UBE definition" only works if the UBE
definitions are few and deliberate.

## B. Where the specification departs from VB6 without a recorded decision

"Built" says whether the compiler already implements the departure.

| # | Topic | The specification says | VB6 does | Built | Recommendation |
|---|---|---|---|---|---|
| B1 | Errors in called procedures | A run-time error inside a procedure is skipped there. The caller's `On Error GoTo` never sees it; only `Err.Raise` reaches the caller | The error travels up to the nearest handler | Yes | Your decision; see the note below |
| B2 | `Err.Raise` with a local handler | Always leaves the procedure; never enters its own `On Error GoTo` handler | Jumps to the local handler | Yes | Your decision |
| B3 | Clearing `Err` | Not cleared by procedure exit or by an `On Error` statement | Cleared by both | Yes | VB6 |
| B4 | `Class_Terminate` | Runs some time later, or never ("at most once"); three documents give three rules | Runs at once when the last reference goes | Yes | Your decision; see the note below |
| B5 | Names ending in `$` | Not allowed, so `Mid$`, `Left$`, `Chr$` cannot be written, although your vision document names `Mid$` | Ordinary function names | Yes | VB6 |
| B6 | `As` on every declaration | Required even on `Const MAX = 10`; `Dim s$` rejected | Both valid | Yes | Keep for variables (strict typing); allow `Const MAX = 10` |
| B7 | File header | `UBE SOURCE 1 MODULE` and `Attribute UBE_Name` are mandatory | `Attribute VB_Name` | Yes | Accept the VB6 header as it is |
| B8 | `Date` | Not a number; no `Now + 1`, no date differences; ISO text; year 0001 | A day count; arithmetic works | No | VB6 |
| B9 | `+` on strings | Numeric only; `"1" + "2"` is unclear (3 or an error) | `"12"` | No | VB6 |
| B10 | Default properties | `Text1 = "abc"` and `n = Text1` forbidden | Used everywhere | No | VB6 |
| B11 | Date literals | `#10/13/2026#` rejected unless a "compatibility mode" is on | Normal | No | VB6 |
| B12 | `Enum` | `LongLong` unless written `As Long` | Always `Long` | No | VB6 |
| B13 | `Optional` | A default value is mandatory; no `IsMissing` | Default optional; `IsMissing` exists | No | VB6 |
| B14 | `Declare` | Forbidden in forms and classes; `ByVal` at the call site missing; `AddressOf` cannot be stored; how arguments are passed is not specified anywhere | All normal API practice | No | VB6, and write the `Declare` rules down |
| B15 | Property visibility | `Get`, `Let` and `Set` must share one visibility | `Public Get` with `Friend Let` is normal | No | VB6 |
| B16 | `Object` variables | No late binding (`o.Anything` rejected) | Resolved at run time | No | Your decision (strict typing may justify it) |
| B17 | `Dim A As New T` | Created at the declaration, never re-created | Created on first use, re-created after `Nothing` | No | VB6 |
| B18 | Text conversion | Ignores regional settings; `0.1 + 0.2` prints `0.30000000000000004` | Uses regional settings; prints `0.3` | Partly | Your decision |
| B19 | Result types in arithmetic | `Byte + Byte` is `Integer`; `Double + Currency` is `Double` | `Byte`; `Currency` | No | VB6 |
| B20 | Passing an expression `ByRef` | Not stated whether `Foo 5` is an error or passes a temporary | Passes a temporary | Unknown | VB6 |
| B21 | Shared source files | A project may not list a file outside its own folder | `..\Shared\Common.bas` is normal | Unknown | VB6 |
| B22 | Failed `If` and loop conditions | A failed `If` counts as False; a failed loop or lock header skips the whole block. The loop rule was chosen by the agent | Continues with the next statement | Yes | Your decision |

Three plain errors in the grammar need no decision, only fixing:

- A call through an indexed member is rejected: `Forms(0).Show`,
  `List.Item(1).Delete`.
- `:` is not allowed after a declaration or a block header: `Dim i As Long: i = 1`,
  `Case 1: DoIt`.
- Blank lines and comments are not allowed inside `Type`, `Enum`, or before the
  first `Case`.

**Note on B1.** Your original README text, typed on GitHub on 2026-10-21, said
UBE would "return an invalid or default value and record error information for
the programmer to inspect". On 2026-11-10 that was replaced by the FAIL wording,
in a commit that was not made through the GitHub page. The skip-the-statement
idea is clearly yours. What is not on record is the consequence: a helper
procedure whose statement fails keeps running with stale values and returns as
if it had succeeded, and the one-handler-at-the-top pattern stops working. This
is the largest thing the compiler is built on that you may not have meant.

Added on 2026-12-05: the FAIL wording is replaced. A failed call returns
nothing; there is no fail code. See `../lang-doc/UBE-language.md` section 3.4.

**Note on B4.** Your words are "managed memory". The specification took that to
mean a garbage collector that decides when objects die. VB6 classes that close a
file or restore the mouse pointer in `Class_Terminate` then stop working
reliably. There is a middle way that keeps VB6 timing: objects die at once when
the last reference goes, and a collector only cleans up cycles. The
specification's own reason for needing a full collector (self-containing types)
does not hold, because those are copied as values and cannot form cycles.

## C. Additions that are not VB6

| Addition | Origin | Built | Recommendation |
|---|---|---|---|
| `CallNew` (start a thread) | Threads are yours; the word is not on record | Yes | Keep; confirm the word |
| `SyncLock … End SyncLock` | VB.NET | Yes | Keep; confirm. It only locks objects, so a shared `Long` needs a dummy object |
| Atomics, semaphores, thread events, message queues | Not on record | Partly | Library, not language; decide the set later |
| Yes/no results as `Long` 1 or 0 (`ThreadWait`, `CollectGarbage`) | Not on record | Yes | `Boolean`, as in VB |
| `IsNot` | VB.NET | Yes | Your decision |
| `AndAlso`, `OrElse` | VB.NET | No | Your decision |
| `Exit Loop` (leaves the **outermost** loop), `Exit While` | "Owner-approved 2026-11-20", not quoted | Yes | Confirm that "outermost" is what you asked for |
| `Dim x As T = value` | VB.NET; never introduced, just used | Yes (the compiler source uses it) | Your decision; module start-up order depends on it |
| `Intrinsic` procedures with `Attribute … UBE_Primitive` | Follows from "standard library written in UBE" | Yes | Keep, but as a library-only device |
| `Type Name As Byte` (a type with a chosen representation) | Your README: "define their own native data types, including their memory representation and how values are initialized, accessed and destroyed". The design was "delegated 2026-10-30" and is narrower than your sentence | Partly | Confirm the goal; the design needs your review |
| Variable hooks (`On Get`, `On Set`, `End Variable`) | Possibly the "accessed" in the same sentence; no decision recorded | No | Your decision; `Property` procedures already do this |
| `Interface … End Interface` | VB.NET | No | Cut; VB6 uses a class with `Implements` |
| `Export`, `Inline`, `ForceInline`, `Default` modifiers | Not on record | No | Cut `Inline`/`ForceInline`; decide `Export` with libraries |
| `Asm`, `Bytecode` | Your quoted wish for "as low-level and versatile as possible" may cover `Asm`; `Bytecode` has no defined meaning | No | Cut `Bytecode`; your decision on `Asm` |
| `Module_Initialize`, a start-up form that loads before `Main` | Not on record; strains "exactly one `Main`" | No | Cut |
| `IntPtr`, `UIntPtr`, declarable `Decimal` | .NET names | No | One pointer-sized type; VBA calls it `LongPtr` |
| Comparing whole `Type` values with `=` | Not on record | Yes | Your decision |
| `.UBL` compiled-library file | Not in your vision; specified byte by byte in one document, "open" in another | Partly | Postpone |
| `Adaptive` functions | "Owner-proposed 2026-11-10"; half the document describes call suffixes later forbidden | No | Withdraw the document until you want it |
| The mechanics around self-containing types | The feature is yours. The mechanics are not on record: reading a field allocates memory, there is no way to test for the end of a list, and every assignment copies the whole chain | No (the compiler rejects such a type today) | Design it with you before building |

## D. Old statements still in the grammar

Your rule: a statement belongs in the language only if it is a real Visual
Basic language statement, not something VB provides on an object or in its
library.

| Group | Members | Recommendation |
|---|---|---|
| Library procedures written as statements | `Kill`, `FileCopy`, `ChDir`, `ChDrive`, `MkDir`, `RmDir`, `Load`, `Unload`, `SavePicture` | Remove from the grammar. In VB6 they are library procedures and already parse as ordinary calls |
| Numbered-file statements | `Open`, `Close`, `Input #`, `Line Input #`, `Get`, `Put`, `Seek`, `Lock`, `Unlock`, `Write #`, `Width #`, `Name … As` | **Your decision.** They are real VB6 statements, but your removal of `Print #` left the family inconsistent: text can be read from a file but not written, and `Width #` only exists to serve `Print #`. Either `Print #` returns for files only, or the whole family moves to the library |
| Recognised only to be rejected | `DefInt` family (eleven words), `Option Compare Database` | Remove |
| Old control flow | `GoSub`/`Return`, `On … GoTo`, `On … GoSub`, line numbers, `While … Wend` | Your decision; all are VB6 |
| Old forms | `Let`, `LSet`, `RSet`, `Mid(...) =`, `Rem`, `Stop`, `End`, `Error n`, `Global`, `Option Base`, `Eqv`, `Imp` | Your decision; all are VB6 |
| Designer file text | `Begin`, `BeginProperty`, `VERSION`, `Object` | Move to a separate file-format grammar |

One consequence of removing `;` with `Print`: `Debug.Print a; b` no longer
parses, although `Debug.Print x` does. If you want the `;` list on object
`Print` methods, it has to be allowed there.

No list of reserved words exists anywhere. Until one does, nobody can say
whether `Width = 100` in a form or a method named `Close` is legal.

## E. The state of the documents

- **"Frozen" and "approved" are self-awarded.** `language-spec.md` calls itself
  frozen; `language-definition.md` calls itself "approved and frozen" and
  "owner-confirmed". Neither says what you were shown. The last section of the
  definition claims approval of everything above it and then admits the evidence
  for the historical decisions is missing.
- **Decision register** ([`spec-audit/decision-register.md`](spec-audit/decision-register.md)):
  58 claimed decisions. 11 rest on your own words, 27 are specific but not
  quoted, 12 are vague, and 8 were made by an agent under a claimed delegation.
- **Three delegations carry a great deal of text**: native-value types
  (2026-10-30), `String` and memory (2026-11-13, with "do not ask again"), and
  loop headers (2026-11-27).
- **No decision is recorded** for `String` being immutable or for
  `Bytes = "text"` being forbidden. I relied on that second rule earlier today
  when I chose the text catalog for the compiler; the catalog still works either
  way, but the reason I gave was weaker than I presented it.
- **The cited records do not exist**: `deferred-questions.md`, the `audits/`
  files, the grammar fixtures and the grammar validator that the README lists.
- **The same rules are written two or three times** (conversions in three
  documents) and already differ.
- **Much of it is not language.** About 150 lines of one specification section
  are private compiler interfaces. About 60% of `threading.md` and 85% of
  `managed-memory.md` is runtime design.
- **One document forbids your own rule.** `error-handling.md` says open points
  "must not be inferred from VB6 host behavior".

## F. What this means for the compiler

Built on ground that now needs your decision:

1. The error model without propagation (B1, B2, B3, B22).
2. The garbage collector and delayed `Class_Terminate` (B4).
3. The mandatory file header (B7).
4. No `$` names and `As` on everything (B5, B6).
5. `String` as immutable text counted in Unicode characters, where VB6 counts
   16-bit units.

Everything else in sections B, C and D is specification text only. Changing it
costs editing, not rebuilding.

The compiler also lacks much of plain VB6 that nobody disputes: `Select Case`,
`With`, `Property` procedures, `Enum`, `Optional`, `ReDim`, `Declare`. That is
unfinished work, not a wrong foundation.

## G. Recommended next steps

1. You answer section A, then go through the tables in B, C and D. The
   recommendation column is my default; where it says "your decision" I do not
   want to guess.
2. I rewrite the specification as one document that contains only language
   rules. Every rule that differs from VB6 carries your decision in your own
   words with its date, kept in one decision log. The word "frozen" goes.
   Compiler and runtime design moves to implementation documents.
3. I fix the three grammar errors and write the reserved-word list.
4. Only then is the compiler aligned with the result, starting with whichever of
   the five items in section F you change.

## Evidence

| File in `spec-audit/` | Covers |
|---|---|
| `decision-register.md` | Every claimed owner decision, graded by evidence |
| `findings-grammar.md` | Both grammars and the keyword list |
| `findings-spec-1-5.md` | Specification: scope, lexical rules, types, procedures, modules |
| `findings-spec-6-9.md` | Specification: entry point, intrinsics, hooks, expressions, errors, legacy statements |
| `findings-spec-10-16.md` | Specification: low-level extensions, objects, threads, conversions; the conversion table |
| `findings-definition-1-3.md` | Definition: principles, compiler/library split, conversions |
| `findings-definition-4.md` | Definition: custom types, lifetime, forms, interfaces, properties |
| `findings-threads-memory.md` | Definition: threads; `threading.md`; `managed-memory.md` |
| `findings-smaller-documents.md` | Error handling, adaptive functions, closure audit, foreign ABI, project files |
| `owner-decisions-during-audit.md` | Your decisions on 2026-11-30, in your words |
| `BRIEF.md` | The instructions the reviewers worked from |

The findings files are condensed tables. Each row gives the place in the
specification, what it says, what VB6 does and a severity.
