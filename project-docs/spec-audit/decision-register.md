# Decision register: what "the owner decided" actually rests on

## Coverage

Searched all `*.md`, `*.ebnf`, `*.bas`, `*.ps1` outside `docs/`, `archive/`, `compiler/archived/`, `.git` for
owner / approv / delegat / decid / confirm / authoriz / "the creator". Read in full:
`project-docs/Architecture-Decisions.md`, `lang-doc/error-handling.md`, `lang-doc/README.md`,
`project-docs/Project-Vision.md`, `README.md`, `Owner-ideas.md`, `Release-Requirements.md`. Read every hit in
context in the other `lang-doc/`, `project-docs/`, `compiler/*.md`, `bootstrap/*.md`, `std-lib/*.md`,
`runtime/*.md`, `IDE/DESIGN.md`, `Workplan.md`, `Agent-ideas.md`. Git history checked with `git log -S` and
`git show`. Not read line by line: `bootstrap/RECORDS.md` (1,300 lines) and `compiler/Progress.md` beyond their
hits; test READMEs. Nothing was verified with VB6. All git statements below are what I observed.

## Summary

- Distinct decision claims registered: **58**. Grade A: 11. Grade B: 27. Grade C: 12. Grade D: 8.
- **Git cannot tell owner from agent in general.** All 109 commits carry the owner's name. The one usable
  signal: 16 commits were made through the GitHub web page (committer "GitHub", e-mail differs). Those are
  README edits and two uploaded agent-rule files. They are the only text I can show the owner typed himself.
- **Only two owner sentences are quoted** in the specification material (A7, A8). The rest is agent paraphrase.
- **No question or answer is retained.** The cited records (`deferred-questions.md`, `audits/*.md`) are missing.
- **Three delegations** carry much text: native-value types (2026-10-30), String and managed memory
  (2026-11-13), loop/lock header failure (2026-11-27).
- **The two biggest claims are blanket ones**: `language-definition.md` (1,420 lines) calls itself "approved
  and frozen" and "owner-confirmed"; `language-spec.md` calls itself "frozen". Neither says what he was shown.
- **The owner's own README text contradicts claimed decisions** on the error model and on "all valid VB6 code
  compiles" (X1, X2). Three earlier settled rules were later reversed by him (B7, B4, B10).

## Grade A — owner's own words

| Name | Date | What was decided | Stated at | Notes |
|---|---|---|---|---|
| A1 Product vision | 2026-10-16 to 10-22 | Readable Basic syntax, strict types, native threads, managed memory, portable libraries, 64-bit, small fast executables, stdlib written in UBE, debugger, VB6-simple IDE. | `README.md:11-27` | Vision text present in web-edited README of 2026-10-21 (`cc9b9b6`). |
| A2 FAQ: what differs from VB6 | 2026-10-21/22 | Minimal compiler core with a separate standard library; "extensible native types" (define own native data types incl. memory representation, initialise/access/destroy); LLVM backend; strict declaration with friendly automatic conversions. | `README.md:71-80` | Added by GitHub web commit `3579a2a`, refined `d9b072a`, `cc9b9b6`, `8693887`, `1a1bf2f`. Strongest authorship evidence in the repository. |
| A3 FAQ: VB6 source compiles | 2026-10-21 | "Yes. All valid VB6 code is intended to compile in UBE." VB6 syntax preserved; semantics (errors, conversions, runtime behaviour) reconsidered. VB6 *runtime* compatibility is not a requirement (`09fb83a`). | `README.md:66`, `README.md:83-87` | Web commits. Conflicts with later claimed decisions; see Contradictions X2. |
| A4 FAQ: error model, original wording | 2026-10-21 | "Rather than interrupting execution for ordinary recoverable failures, UBE is design to return an invalid or default value and record error information for the programmer to inspect." | `git show cc9b9b6:README.md` (no longer in the file) | Owner's web-edited wording. Replaced by the FAIL wording in commit `8841302` (2026-11-10), not a web commit. See X1. |
| A5 "Like VB6 when in doubt" | rule text entered 2026-11-30 | For any open behaviour question: as VB6 does it, unless it contradicts a UBE definition in `lang-doc/`. | root `CLAUDE.md` "When in doubt, do it like VB6" (commit `d48ab63`) | The same rule is *claimed* as "Owner clarification, 2026-11-10" at `lang-doc/language-spec.md:35-39` and `bootstrap/DYNAMIC-STORAGE.md:91-93` (those two are grade B wording: "minor behavioral details"). |
| A6 Project rules | 2026-10-21 | Never crash; written in UBE; source "intended to accept classic VB6 source"; 64-bit; debugging support; no Tauri/Electron/webview. | `git show 51311ab:AGENTS.md` (web upload), now root `CLAUDE.md` | Owner upload. |
| A7 Low-level versatility | 2026-11-28 | Quoted: UBE should be "as low-level and versatile as possible, but avoid obvious security issues." | `project-docs/Architecture-Decisions.md:66-67` | Only the quoted sentence is A. The "agreed interpretation" that follows (lines 67-77) and the 55-line enforcement recommendation are agent text (see D7). |
| A8 Source libraries are part of the program | 2026-11-28 | Quoted: "Code from the standard-library (and other linked source libraries), will be considered a native part of the program. Not a seperate library." | `project-docs/Architecture-Decisions.md:311-313` | Spelling "seperate" kept, which suggests a verbatim quote. Restated without quote at `lang-doc/language-definition.md:120`, `project-docs/Development-Plan.md:14-21`, `lang-doc/project-files.md:184-188`. |
| A9 Documentation website requirement | undated | Build and maintain complete language documentation in `docs/`. | `Release-Requirements.md:16-26` | Owner-only file. Not a language decision. |
| A10 Core commitments in Project-Vision | in first commit 2026-10-16 | Always strictly typed, `Option Explicit Off` cannot disable checking; one `Sub Main()` or `Function Main() As Long`; `Mid$`/`Len` are library functions; grammar does not list library functions. | `project-docs/Project-Vision.md:11-34` | Grade A **only because the brief names this an owner vision file**. Git shows it arrived in the bulk first commit `bbf7160`; I cannot show who wrote it. The FAIL bullet in the same list (lines 13-17) is later agent text (see B1). |
| A11 Removal of `Print` / `Spc` / `Tab` statement syntax | uncommitted, 2026-11-30 | `print-statement`, `print-list`, `print-item` deleted from the grammar; examples reworded. | working-tree diff of `lang-doc/grammar/ube.ebnf`, `language-spec.md`, `language-definition.md`, `error-handling.md` | Owner's action according to the audit brief. **No document records it as a decision**; `compiler/LANGUAGE-SURFACE.md` "Legacy I/O" row still lists statement grammar. |

`Owner-ideas.md` contains no ideas (header only), although `IDE/DESIGN.md:31` says it "requires thirteen sample programs".

## Grade B — attributed and specific, not quoted

| Name | Date | What was decided | Stated at | Notes |
|---|---|---|---|---|
| B1 FAIL error contract | 2026-11-10 | A failing call returns "FAIL" with no usable value; `Err.Raise` leaves the procedure at once; the caller skips the failed statement by default or enters its `On Error GoTo` handler; clean-up must happen before raising; no dialog. | `lang-doc/error-handling.md:3` and whole file; `language-spec.md:17-19`; `language-definition.md:12-16`; `lang-doc/README.md:34`; `project-docs/Error-Handling.md:123-155`; `Workplan.md:201-207`; `README.md:82`; `Project-Vision.md:13-17` | Described concretely, never quoted. Replaces the owner's own earlier wording (A4). The 186-line contract is far more detailed than the four points `Workplan.md:204-206` says he approved. |
| B2 Failure inside a running handler | undated ("Owner decision") | A failed call inside an error handler skips that statement and continues in the handler; no re-entry, no propagation. | `lang-doc/error-handling.md:125-134`; `project-docs/Error-Handling.md:168` ("Approved") | No date. |
| B3 Handler state is per call | undated | Each procedure call has its own handler state; a callee does not inherit the caller's handler. | `bootstrap/RECORDS.md:477-480` ("The owner's handler-scope observation") | An "observation", turned into normative text by the agent. |
| B4 If/ElseIf condition failure = False | 2026-11-28 | A run-time error in an `If`/`ElseIf` condition records Err and counts as False; execution goes on to `ElseIf`/`Else`. | `lang-doc/error-handling.md:84-90`; `project-docs/Error-Handling.md:165`; `bootstrap/SOURCE-SCANNING.md:18`; `compiler/Roadmap.md:14`; `lang-doc/bootstrap-profile.md:365`; `Workplan.md:27` | Called "Owner correction": it reverses B5. |
| B5 If/Do condition failure skips the whole construct | 2026-11-10 to 11-13 | A failed `If` or `Do` condition skips the complete construct. | `Workplan.md:343-344`; `bootstrap/RECORDS.md:569-571` | The `If` half was reversed by B4. The `Do` half still stands (`error-handling.md:92-94`) on this same claim. |
| B6 Worker thread ending in error | 2026-11-13 | An error escaping a worker's entry procedure ends the worker normally; `ThreadWait` reports FAIL and the error number on the waiting thread. | `lang-doc/error-handling.md:176-183`; `project-docs/Error-Handling.md:48-55,177`; `Development-Plan.md:107-111`; `compiler/CONCURRENCY.md:742-744` | |
| B7 VB6 operator precedence | 2026-11-28 | Arithmetic precedence and associativity follow VB6 (`*` `/` above `\` above `Mod`; `^` left-associative; `-2 ^ 2 = -4`). | `language-spec.md:986-990`; `Architecture-Decisions.md:11`; `bootstrap-profile.md:12,213`; `Agent-ideas.md:105`; `compiler/Progress.md:656-660` | Reverses an earlier grammar where `Mod` bound tighter than `\`, tighter than `*`, and `^` was right-associative. That earlier order had no decision claim at all. |
| B8 `&&` LongLong literal suffix | 2026-11-28 | LongLong number literals end in `&&`; `^` is only exponentiation; `"&&"` in a string stays two ampersands. | `Architecture-Decisions.md:523-533`; `language-spec.md:250-254`; `language-definition.md:193-197`; `bootstrap-profile.md:27-30`; `compiler/Progress.md:369`; `Workplan.md:133` | Says "chosen for keyboard accessibility" and "as confirmed with the owner". Not quoted. |
| B9 No identifier type suffixes; `As` required | 2026-11-28 | `Count&`, `Text$` etc. are not allowed on declarations or uses; every declaration needs `As datatype`. | `Architecture-Decisions.md:527-531`; `language-spec.md:244-248`; `bootstrap-profile.md:27-28`; `adaptive-functions.md:7-11` | Makes valid VB6 source fail to compile; see X2. |
| B10 Static initialisation retry | 2026-11-28 | A failed `Static` initialiser is tried again on a later use. | `Architecture-Decisions.md:212-219`; `language-spec.md:513-516`; `language-definition.md:815-816`; `threading.md:124-127` | "The owner rejected the initial recommendation". The 40-line retry state machine (lines 231-268) is agent design presented as "supporting the approved policy". |
| B11 Static locals per object | 2026-11-28 | `Static` locals in class members belong to each object (as VB6); module ones to the program. | `Architecture-Decisions.md:281-286`; `language-spec.md:496-500`; `managed-memory.md:30`; `threading.md:124` | Backed by a VB6 test described in the text; evidence folder is in `%TEMP%`, not in the repository. |
| B12 Cancelled wait on Static initialisation | 2026-11-28 | A stop request wakes a thread waiting for another thread's initialiser and gives it a FAIL; the initialiser continues. | `Architecture-Decisions.md:288-297`; `language-spec.md:546-550`; `threading.md:12` | "The owner chose fresh FAIL". |
| B13 Reject overlapping builds of one output | 2026-11-28 | A second build targeting the same output file is refused. | `Architecture-Decisions.md:153-155`; `compiler/CONCURRENCY.md:125`; `Workplan.md:156` | "The owner selected the first offered option". Tooling, not language. |
| B14 Currency/Decimal `\` and `Mod` | 2026-11-28 | Both operands convert to LongLong; result is LongLong. | `Architecture-Decisions.md:444-446`; `language-spec.md:1516-1519`; `language-definition.md:412`; `conversion-table.md:68` | "use the proposed": approval of an agent proposal. |
| B15 Automatic standard-library discovery | 2026-11-28 | Projects do not list standard-library files; the compiler finds them. Later exception: `Compiler.UBE` may keep its explicit list. | `Architecture-Decisions.md:38-45`; `lang-doc/project-files.md:102-109`; `Development-Plan.md:23-29`; `compiler/Progress.md:359-362`; `std-lib/README.md:23` | |
| B16 Runtime becomes part of UBECore | 2026-11-30 | The native runtime belongs to UBECore; later rewritten in UBE piece by piece. | `Architecture-Decisions.md:540-575` (uncommitted); `compiler/Roadmap.md:142` | Written by the current agent, not Codex. |
| B17 Array element alias keeps old storage | 2026-11-10 | A `ByRef` element stays attached to the original storage if the array is resized or replaced during the call. | `language-spec.md:400-406`; `language-definition.md:316`; `bootstrap/DYNAMIC-STORAGE.md:36`; `bootstrap/RECORDS.md:748`; `Workplan.md:329` | VB6 instead locks the array (error 10). VB6 behaviour from knowledge, not verified. |
| B18 Exclusive file creation and byte packing | 2026-11-10 | `File.TryCreateNew` fails if the file exists; the bootstrap may pack bytes through temporary storage. | `language-spec.md:880-884`; `std-lib/FILE-OUTPUT-CONTRACT.md:6`; `std-lib/FILE-BYTES-CONTRACT.md:83`; `bootstrap/FILE-IO.md:34,39`; `bootstrap/RECORDS.md:658` | Internal primitives, written into the language specification. |
| B19 `CLngLng` and `CLngPtr` | 2026-11-10 | Added as ordinary library functions returning LongLong and IntPtr. | `std-lib/INVENTORY.md:39-41`; `std-lib/VB6-RUNTIME-INVENTORY.md:243`; `compiler/LANGUAGE-SURFACE.md:69` | Phrase first in git on 2026-10-30. |
| B20 Integer literal typing by destination | 2026-11-01 | An unsuffixed integer literal takes the type of its destination; otherwise Long, else LongLong. | `language-spec.md:256-268`; `conversion-table.md:14` | Entered git 2026-11-02 (`1314191`). Differs from VB6 (Integer first). |
| B21 Real literal suffixes | 2026-11-20 | Only `!`, `#`, `@`; `F`, `R`, `D` removed; unsuffixed real is Double. | `language-spec.md:136-140`; `language-definition.md:199-202`; `compiler/FLOATING-POINT.md:202` | |
| B22 No NaN or infinity | 2026-11-20 | Single/Double hold only finite values; overflow and division by zero fail. | `language-spec.md:1482-1486`; `language-definition.md:250`; `conversion-table.md:53` | |
| B23 Shortest round-trip float text | 2026-11-20 | Numbers print with the fewest digits that read back exactly; `-0` prints as `-0`. | `language-definition.md:256-260`; `language-spec.md:1467-1470` | Differs from VB6 (7/15 digits). |
| B24 Float `\` and `Mod` use LongLong | 2026-11-20 | Operands round to LongLong, not VB6's Long. | `language-definition.md:204-206`; `language-spec.md:1516` | |
| B25 `Exit Loop` | 2026-11-20 | New statement: leaves the outermost enclosing loop of the procedure. | `language-definition.md:1073-1080`; `Workplan.md:97` | Dated 2026-11-20, but the phrase first appears in a commit of 2026-11-27 (`09884eb`). The commit of 2026-11-20 does not contain it. |
| B26 Pointer as text input / Adaptive functions | 2026-11-10 | A pointer passed to a text function is formatted as its number. "Adaptive" String functions were *proposed* by the owner; suffix part superseded by B9. | `language-spec.md:1059-1062,1103`; `Workplan.md:289-298`; `lang-doc/adaptive-functions.md:3,13,53`; `compiler/LANGUAGE-SURFACE.md:55` | Adaptive is labelled a proposal, not normative. |
| B27 Project and process decisions | 2026-11-10 to 11-30 | Restart with VB6 as bootstrap host; `.UBE` multi-module projects from the first bootstrap; `IS_IN_IDE` read-only Boolean constant (undated); WithEvents contract (undated); refactoring, gate retirement, two shared constant modules (2026-11-30). | `Project-Vision.md:48`; `bootstrap/README.md:3`; `Development-Plan.md:3,61`; `compiler/IDE-CONTEXT.md:3-8`; `lang-doc/closure-audit.md:41-58`; `compiler/Progress.md:26,40,91`; `bootstrap/RECORDS.md:1253` | `IS_IN_IDE`: `compiler/IDE-CONTEXT.md:523-530` says the launch design waited for the owner "through multiple goal turns", then was "superseded by the owner's approval" with no description of it. |

## Grade C — attributed, vague

| Name | Date | What was decided | Stated at | Notes |
|---|---|---|---|---|
| C1 Whole expanded definition "approved and frozen" | none | The entire 1,420-line document is "approved", "owner-confirmed language and architecture requirements". | `lang-doc/language-definition.md:3-7`, `:1406` ("The owner-level decisions recorded in the preceding sections are approved") | The largest single claim. No list of what was shown or asked. |
| C2 Core specification "frozen UBE 1.0" | none | The 1,588-line specification and the grammar are a "frozen" contract. | `lang-doc/language-spec.md:4`; `lang-doc/README.md:15-17`; `closure-audit.md:24` ("The core definition is frozen") | No actor named for the freeze. |
| C3 Property contract | none | Get/Let/Set grouping, read-only/write-only, one indexed Default property. | `lang-doc/closure-audit.md:61-77` ("approved and promoted"); `language-spec.md:447,569`; `language-definition.md:939,1068` | Does not say who approved. |
| C4 "Approved UBE language and minimal compiler/library boundary" | 2026-11-10 | The restart "preserves the approved UBE language". | `compiler/Roadmap.md:3-5`; `Project-Vision.md:52` ("owner's subsequent explicit decisions") | |
| C5 Bootstrap storage roles | none | Intrinsic roles `Array.Length`, `Array.TryResize`, `Memory.Collect`, `Array.TryCopy`, `Memory.CopyBytes` with fixed signatures. | `lang-doc/language-spec.md:796-808` ("owner-approved bootstrap storage roles") | |
| C6 Fallible managed-storage hooks | none | "a separate approved addition". | `lang-doc/language-spec.md:792` | |
| C7 Conversion matrix and rounding | none | All implicit conversions; ties-to-even rounding. | `lang-doc/conversion-table.md:6,32` ("approved in language-definition.md", "approved ties-to-even rounding") | Points to C1. VB6 also rounds half to even (from knowledge). |
| C8 Threading and foreign-interface adjectives | none | "all approved atomic operations", "approved waits", "approved independent lease", "approved 0/1 status", "approved object semantics". | `lang-doc/threading.md:48,91`; `foreign-abi.md:61`; `managed-memory.md:83`; `lang-doc/README.md:30`; `language-spec.md:1410,1441` | "approved" used as an adjective with no approver. |
| C9 Managed text increment | 2026-11-13 | "approved managed text increment". | `runtime/managed-memory.md:3`; `Workplan.md:174` | Rests on delegation D2. |
| C10 IDE design "Locked" decisions | "October 2026" | Layout, docking, View Definition, Registers window, text storage and more. | `IDE/DESIGN.md:6-8,35-38`, nine "Locked" items | "established by the owner in the October 2026 IDE design discussion". Not language. |
| C11 Remaining Error-Handling rows marked "Approved" | none | Scalar assignment commits only on success; first failure abandons the statement. | `project-docs/Error-Handling.md:163,167` | Follow from B1 but carry their own unexplained "Approved". |
| C12 Architecture-review authority | 2026-11-28 | "The owner authorized fixing the architecture review findings." | `compiler/Progress.md:350`; `Architecture-Decisions.md:5` | The review itself is agent work (`Agent-ideas.md`). |

## Grade D — delegated or agent-made, presented as settled

| Name | Date | What was decided | Stated at | Notes |
|---|---|---|---|---|
| D1 Native-value types | 2026-10-30 | See delegation 1. | `lang-doc/README.md:7-11`; `language-spec.md:324`; `grammar/ube.ebnf:2-3` | |
| D2 String and managed-memory implementation | 2026-11-13 | See delegation 2. | `compiler/TEXT-SUPPORT.md:4-6,172-178,224-227`; `Workplan.md:174-176` | |
| D3 Loop and lock header failure | 2026-11-27 | See delegation 3. | `lang-doc/error-handling.md:109-117`; `language-spec.md:1201-1204`; `project-docs/Error-Handling.md:35-38,166`; `compiler/LOOP-CONTROL.md:234,554` | |
| D4 Calls and parameters | none | Named arguments `name := value`, evaluation order, exact `ByRef`, `Optional` defaults, `ParamArray`. | `lang-doc/closure-audit.md:79-90` | "VB-derived contract approved **by policy**": no owner decision; the cited audit file is missing. |
| D5 Name resolution; no overloading | none | No user procedure overloading; lookup order; ambiguity errors. | `lang-doc/closure-audit.md:92-101` | "approved by policy"; audit file missing. |
| D6 `AddressOf` restriction | none | `AddressOf` only as a direct argument to a foreign call; not storable. | `lang-doc/closure-audit.md:103-110` | "classic VB bridge approved by policy". VB6 also allows storing the address in a Long (from knowledge). |
| D7 Forms, default form, runtime-primitive enforcement, library metadata | none / 2026-11-28 | Default form is created on first bare use and not recreated after unload; which intrinsic roles ordinary code may call; `.UBL` bundle metadata rules. | `lang-doc/closure-audit.md:112-125` ("compatible VB rules promoted", "The default-form choice is resolved"); `Architecture-Decisions.md:67-77,94-128,328-372` | Agent recommendations. The register says recommendations are not approved (`:28-32`), but `language-spec.md` already contains much of the detail. |
| D8 Compiler message catalogue design | 2026-11-30 | Readable catalogue plus generated module. | `compiler/Progress.md:162-165` | "left the design to Claude". Tooling only. |

## Delegation claims in detail

**1. Native-value mechanism, 2026-10-30.** Claim: "The owner delegated the native-value mechanism decisions on
2026-10-30" (`lang-doc/README.md:7`); elsewhere the same thing is called "owner-authorized" (`language-spec.md:324`,
`ube.ebnf:2`). What was delegated is not described. Decided under it:
- new syntax `Type Name As StorageType ... End Type` (a type with no fields);
- nominal typing with no implicit conversion; `=`/`<>` only; no ordering, arithmetic, text formatting or Boolean use;
- allowed storage types limited to Byte, Integer, Long; layout and calling convention (`language-spec.md:322-353`);
- "explicit intrinsic-binding addition": `Value.Pack` / `Value.Unpack` and the `Intrinsic` attribute binding in
  section 6.2 (`language-spec.md:704-893`, about 190 lines, including the role and file-primitive tables).
The only owner text near this subject is A2 ("define their own native data types, including their memory
representation and how values are initialized, accessed and destroyed"). The adopted design gives no user
control of initialisation, access or destruction, so it is narrower than, and different from, that sentence.
First appears in git on 2026-10-31 (`3a10e45`).

**2. String and automatic memory, 2026-11-13.** Claim: the owner "approved String and automatic-memory
implementation ... and delegated implementation decisions that follow established UBE definitions first, known
VB6 behavior second" (`compiler/TEXT-SUPPORT.md:4-6`); "Do not ask again for routine decisions within that
approval" (`:174-175`); "This closes the architectural approval question; do not request it again" (`:227`).
Decided under it (`TEXT-SUPPORT.md:27-66`, `runtime/managed-memory.md`):
- String is immutable UTF-8 text with a byte length and a Unicode scalar count, held as an opaque identity;
- lengths and positions count Unicode scalars (VB6 counts 16-bit units; from knowledge);
- a stop-the-world tracing garbage collector, non-moving, with precise roots, safe points and a write barrier;
- record equality compares String content; quota accounting; allocation retry after collection.
This is where "String is immutable Unicode text" comes from. **I found no sentence anywhere that says the owner
decided String is immutable**, nor one that says he decided `Bytes = "text"` is not allowed. The array rule is a
plain sentence at `language-spec.md:284` with no attribution.

**3. Loop and lock headers, 2026-11-27.** Claim: "the owner delegated the remaining implementation choices for
the Exit Loop dependencies, requiring preservation of established definitions" (`lang-doc/error-handling.md:109-110`).
Decided under it: an error in a `While` condition, a `For` start/bound/step, a `For Each` source or a `SyncLock`
target skips the whole construct (`error-handling.md:111-117`, `language-spec.md:1201-1204`). The document itself
says "The selected rule follows the existing Do behavior", that is, the agent chose by analogy with B5. One day
later the owner corrected the `If` half of B5 (B4), so the analogy's base was partly wrong. Also added under the
same increment per `compiler/LOOP-CONTROL.md:238-240,551-553`: Variant boxes, array `For Each`, empty classes,
`SyncLock` emission.

**4. "By policy" (no date).** `closure-audit.md` items 3, 4, 5 are "approved by policy". The policy is the VB6
fallback rule (A5). No owner decision is claimed for the individual rules; they are agent applications of it.

**5. Smaller ones.** `compiler/Progress.md:163-164`: the owner "left the design to Claude" (message catalogue).
`TEXT-SUPPORT.md:172-173`: approval "required by AGENTS.md" for changing a shared runtime boundary, used to add
precise roots and safe points.

## Presented as settled, with no decision claim found

All of these are in `lang-doc/language-spec.md` and/or the grammar. Most were already in the bulk first commit
(`bbf7160`, 2026-10-16), so git history cannot show how they were decided.

- `CallNew` (start a thread) and the thread functions `ThreadWait`, `ThreadRequestStop`, `ThreadStopRequested`.
  The vision says "native threads" but not this syntax.
- `SyncLock ... End SyncLock`.
- `AndAlso`, `OrElse` short-circuit operators.
- `Interface ... End Interface` declarations (VB6 has `Implements` only).
- `Public Export`; `Inline` and `ForceInline` procedure modifiers; `Intrinsic` procedures and `Attribute ...UBE_Primitive`.
- `Asm` and `Bytecode` blocks (section 10 "UBE low-level extensions").
- Section 7 "Variable access hooks".
- Types `IntPtr`, `UIntPtr`; `Decimal` as a declarable type; `Date` with nanosecond resolution, years 0001-9999.
- Declaration initialisers (`Dim x As Long = 5`, section 6.3).
- `&` as the only string concatenation operator, `+` numeric only (`language-spec.md:1514`); comparisons do not chain.
- Array bounds and indexes are LongLong; arbitrary rank; array assignment needs identical element type and rank.
- UTF-8 source files, Unicode identifiers, the required "UBE source header".
- `Function Main() As Long` as a second entry form (in Project-Vision, see A10).
- Project formats `.UBE`, `.UBG`, `.UBR`, `.UBL`; `Reference` entries with version and interface hash.
- Foreign interface (`foreign-abi.md`): handles, leases, status codes. Managed-memory finalisation and low-memory rules.
- Section 9.1 "Legacy control-flow and file statements": `Open`, `Close`, `Input #`, `Line Input #`, `Get`, `Put`,
  `GoSub`, `Return` kept as statement grammar; no claim either way after the `Print` removal.
- The earlier operator order and the earlier identifier-suffix rules (including `^` as a LongLong suffix) that
  B7-B9 replaced: no decision claim existed for them.
- Stable error numbers, `Resume` targets, `Select Case` failure behaviour: stated as open, not settled.

## Contradictions between decision claims

- **X1 Error model.** Owner's web-edited README (2026-10-21, A4): a failure returns "an invalid or default
  value" and records the error. Claimed decision B1 (2026-11-10): no usable value at all, statement skipped;
  the specification says it "supersedes earlier neutral-result continuation wording" (`language-spec.md:18-19`).
  The README sentence was rewritten in the same non-web commit that introduced the contract (`8841302`).
- **X2 VB6 source compatibility.** A3 and A6 (owner): "All valid VB6 code is intended to compile in UBE" and
  the syntax "is intended to accept classic VB6 source"; both still in `README.md:84` and root `CLAUDE.md`.
  B9 forbids `Dim Count&` / `Text$` / `Mid$`-style identifiers and requires `As`; A11 removes `Print`; A10 says
  `Mid$` is a built-in name. `language-spec.md:247-248` says B9 "overrides the earlier
  identifier-type-character compatibility rule". Both cannot hold.
- **X3 If-condition failure.** B5 ("The owner approved skipping the entire If/Do construct", `Workplan.md:343`,
  `bootstrap/RECORDS.md:569`) against B4 ("Owner correction, 2026-11-28": treat as False and continue to
  `ElseIf`/`Else`). The older claim is still in the two files without a note.
- **X4 Native-value: delegated or authorized?** `lang-doc/README.md:7` says the owner *delegated* the decisions;
  `language-spec.md:324` and `ube.ebnf:2` call the result *owner-authorized*. Different meanings for one event.
- **X5 Loop header rule: approved or delegated?** `Workplan.md:97` and `language-definition.md:1073` call
  `Exit Loop` "owner-approved ... 2026-11-20"; the header-failure rules attached to it are "delegated" on
  2026-11-27, and the `Exit Loop` text itself first appears in git on 2026-11-27.
- **X6 Is the register approved?** `Architecture-Decisions.md:3` says "mixed; approval is recorded per subject";
  `language-spec.md:11` and `language-definition.md:1411` call it a register of "unapproved proposals";
  `closure-audit.md:156` calls it "unapproved". Yet B8-B14 cite it as the place where the decisions are normative
  (`compiler/Progress.md:374`). Its summary also says "All five subjects" above a six-row table.
- **X7 `CLngLng` failure result.** `std-lib/INVENTORY.md` (reported at `Agent-ideas.md:336-341`) says a failed
  conversion returns zero and records Err; B1 says no value is returned. Both are attached to "approved" text.
- **X8 Missing record.** `lang-doc/README.md:29` still lists `deferred-questions.md` as an existing document;
  `closure-audit.md:209` and `Architecture-Decisions.md:596` say it is not retained and that the new register
  "does not claim to preserve every missing historical item".
- **X9 Sample programs.** `IDE/DESIGN.md:31` says `Owner-ideas.md` requires thirteen samples; that file is empty.
