# Specification audit brief

> **Historical record (2026-11-30).** Paths in this folder to compiler, bootstrap, runtime and library
> code name the earlier code, removed in commit 76066fc on 2026-12-06 and kept under the Git tag
> `old-compiler-final`. See also the note at the top of `../Specification-Audit.md`.

Repository: `c:\Users\Ubehage\vscodium\UBE`. Read the root `CLAUDE.md` and `lang-doc/CLAUDE.md` first.

## Why this audit exists

The project owner (not a compiler specialist; the designer of the language) asked for a COMPLETE
verification of the UBE specifications against his vision. Most of the specification text was written by
an earlier AI agent (Codex). The owner found legacy Basic statements in the grammar (`Print`, `Spc`, `Tab`
as statement syntax) that he never wanted, removed them himself, and now worries the whole project stands
on a wrong foundation. His words: "It is not always true, just because it is written."

So: do not trust the documents. A sentence saying "the owner approved X" is itself a claim written by
Codex. Treat it as a claim to be traced, not as evidence.

## The vision you audit against

UBE is an ENHANCED VISUAL BASIC: "Visual Basic, but out of the Kindergarten."

1. The base is classic Visual Basic 6: its syntax, statements, types, operators and behaviour. The rule the
   owner gave for every open question: "Just like VB6 does it, unless it contradicts UBE definitions."
2. The enhancements the owner has stated in his own vision documents (`README.md`,
   `project-docs/Project-Vision.md`, root `CLAUDE.md`):
   - always strictly and explicitly typed (`Option Explicit Off` cannot disable checking);
   - fully 64-bit, native code through LLVM, small and fast executables;
   - native threads; managed memory; portable standard library written in UBE;
   - recoverable failures set Err and by default skip the failed statement (FAIL), no automatic dialog;
   - every executable starts at exactly one `Sub Main()` or `Function Main() As Long`;
   - source-level debugging and an IDE as easy as VB6's;
   - compatibility built-ins such as `Mid$`, `Len` are ordinary library functions, not grammar;
   - the grammar does not enumerate library functions.
3. What the owner has shown he does NOT want: old Basic statement forms carried into the native language.
   He removed `Print`/`Spc`/`Tab` statement syntax. Note that `Print #` and `Spc()` do exist in VB6, so his
   line is not "VB6 or not"; it is closer to "a clean, enhanced VB, with old statement-level baggage moved
   out of the language". You cannot know exactly where he draws that line, so REPORT every candidate and let
   him decide; do not decide for him.
4. Recorded later decisions (written in the repo, mostly by Codex, so mark them "claimed" unless the owner's
   own words are quoted): numeric `LongLong` suffix is `&&`; `^` is only exponentiation; identifier type
   suffixes are removed and declarations require `As datatype`; `String` is immutable Unicode text;
   `Bytes = "text"` is not allowed (arrays assign only from the same element type and rank).

## What to do with your assigned document(s)

Go through the assigned text COMPLETELY, section by section, rule by rule (for a grammar: production by
production). For every rule, statement form, keyword, type, operator, conversion or behaviour, decide
which class it belongs to:

- **VB6-OK** — matches VB6. Do not list these individually; give a count per section.
- **VB6-WRONG** — the document claims or implies VB6 behaviour but VB6 does something else.
- **ENHANCEMENT-TRACED** — differs from VB6 and follows from one of the stated enhancements above (say which).
- **ENHANCEMENT-CLAIMED** — differs from VB6 and the text says the owner approved it, but it is not in the
  vision list above. Quote the approval claim and where it is.
- **INVENTION** — differs from VB6 (new syntax, new keyword, new rule, new restriction, new concept) with no
  traceable owner decision at all. These are the most important findings.
- **LEGACY** — an old Basic/VB statement-level form kept in the language that plausibly belongs in the
  library or nowhere (file I/O statements, `DefInt` family, `GoSub`, `On ... GoTo`, `Let`, `Rem`, `While/Wend`,
  line numbers, `Stop`, `Width`, `Lock`, etc.). List every one you find, VB6 or not.
- **MISSING** — something VB6 has that an "enhanced VB" would be expected to keep, which the document
  omits or forbids without a stated reason.
- **CONTRADICTION** — the document contradicts itself, another specification document, or the vision.
- **OVERREACH** — not a language rule at all: implementation detail, test evidence, process text, limits of
  one compiler build, or speculative machinery written into a normative language document.
- **UNCLEAR** — you cannot tell what the rule means or whether it is VB6. Say why.

Be exact about VB6. If you are not sure what VB6 does, say "VB6 behaviour not confirmed" rather than
guessing. VB6 6.00.9782 is installed on this machine (see `VB6.md` in the repo root); you MAY verify a doubt
by compiling a tiny module with it, but it is slow and may hang when the desktop is locked, so use it
rarely, never leave a process running, and put any temporary files only in your own subfolder of the
audit folder below. Verification by VB6 must be reported as such; everything else is "from knowledge".

## Rules

- STRICTLY READ-ONLY on the repository. Do not edit, create, move or delete anything in it. Do not run
  builds or test gates (a long test run is in progress and reads the sources).
- Write exactly one findings file, named in your task, in
  `C:\Users\Ubehage\AppData\Local\Temp\claude\fd81fc0937def0e4\6f85782b-8bb0-4870-b865-87ceb0383324\scratchpad\spec-audit\`.
- Prefix shell commands with `rtk proxy` (house rule); prefer the Read and Grep tools.
- Do not soften findings and do not pad them. If a section is fine, say so in one line.
- Do not propose rewrites of the specification. Recommend at most one short action per finding.

## Findings file format

```
# Audit of <document(s)>

## Coverage
<which lines/sections you read; anything you did NOT read and why>

## Summary
<10 lines at most: counts per class, and the three findings that matter most>

## Findings
### <ID> <CLASS> — <short title>            (ID = your prefix + running number)
- Where: <file>:<line or section>
- Text: "<short exact quote>"
- VB6: <what VB6 does; "from knowledge" or "verified with VB6" or "not confirmed">
- Why it matters: <one or two sentences, in plain language>
- Severity: foundation | significant | minor
   (foundation = other rules or the compiler design depend on it; significant = a user would notice;
    minor = wording or an edge)
- Suggested action: <one line, or "owner decision needed: <the question in one sentence>">

## Per-section tally
| Section | Rules read | VB6-OK | Other |
```

Your final message back must be under 250 words: counts per class, the top five findings by ID and title,
anything you could not cover, and the path of your findings file.
