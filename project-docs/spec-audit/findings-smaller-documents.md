# Condensed findings: error-handling, adaptive-functions, closure-audit, foreign-abi, project-files, lang-doc README (reviewer M)

VB6 from knowledge, nothing compiled. 43 findings.

## error-handling.md — what happens to VB6 code
- Untrapped error: never stops the program; statement skipped, Err set (traced to owner).
- On Error Resume Next: accepted, equals the default.
- On Error GoTo + Resume/Resume Next: GoTo label and GoTo 0 specified; Resume targets beyond If/Do "remain open".
- Err.Raise: exits the procedure, never enters the raising procedure's own handler.

| ID | Class | Sev | Where | Finding | VB6 |
|---|---|---|---|---|---|
| M1 | INVENTION | foundation | eh 51-52 | Errors do not propagate to the caller unless the procedure itself calls Err.Raise; helper keeps running with stale values and returns "success"; README/vision wording ("the caller skips the failed statement") reads differently | error travels up to nearest handler |
| M2 | CLAIMED | foundation | eh 27-30; status line 3 "owner-approved core behavior, 2026-11-10" | Err.Raise bypasses local On Error GoTo handler; VB6 cleanup idiom breaks | jumps to local handler |
| M3 | CLAIMED | significant | eh 84-94 | Failed If = False ("Owner correction 2026-11-28"); failed Do condition abandons loop | Resume Next enters Then block |
| M4 | INVENTION | significant | eh 22-23, 57 | Err not cleared by procedure exit or On Error statement | cleared |
| M5 | CLAIMED | minor | eh 125-129 | Error inside running handler skipped ("Owner decision", no words/date) | propagates |
| M6 | INVENTION (agent) | significant | eh 109-117 | While/For/For Each/SyncLock header failure skips whole construct, chosen under "2026-11-27 delegation" | not confirmed |
| M7 | CONTRADICTION | significant | eh 47, 84-98 | Default continuation after failed If runs Else; Resume Next for same failure skips whole If | n/a |
| M8 | CONTRADICTION | significant | eh 8-10 | "must not be inferred from VB6 host behavior" vs golden rule "when in doubt do it like VB6" | n/a |
| M9 | UNCLEAR | significant | eh 105, 120, 170; ebnf 350 | Grammar accepts Error n, Resume, Resume label; behaviour undecided; project-docs/Error-Handling.md 188: "HelpFile, HelpContext, Erl and LastDllError must not be assumed" | Error n = Err.Raise n |
| M10-M12 | OVERREACH/UNCLEAR | minor | eh 3-5, 42, 119, 156, 176 | Test status, thread detail duplicated, one meaningless sentence | n/a |
| M13 | note | — | eh 34-39, 61-69 | Print edits read correctly; `Report Count` is a valid call statement; line 32 is a leftover agent note | — |

## adaptive-functions.md
Proposed `Adaptive` function modifier: body returns String, call site converts to the type the caller expects, or via a call suffix (`Mid%`). Status by own text: "owner-proposed language addition, 2026-11-10 … No compiler support is claimed". Not in grammar or spec; other documents treat it as a proposal.

| M14 | CLAIMED | significant | af 3, 13-39 | The modifier itself; adds little if String-to-number conversion on assignment stays | none |
| M15 | CONTRADICTION | significant | af 7-11 vs 16, 53-116 | ~70 of 148 lines describe call suffixes the header says were later forbidden; Workplan.md and std-lib/INVENTORY.md still repeat them | n/a |
| M16 | CONTRADICTION | foundation | af 100; spec 67, 244, 1048; vision 18 | `Mid$` used as a name although identifier suffixes are removed; unclear whether `Mid$`, `Left$`, `Trim$` still compile | distinct built-in names |
| M17-M19 | INVENTION/OVERREACH | minor | af 92-142 | Dim initializer, optimizer rules, other modifiers assumed | n/a |

## closure-audit.md — the eight "owner decisions", none quoting the owner
| # | Item | Attribution |
|---|---|---|
| 1 | WithEvents contract | "The owner approved", no words |
| 2 | Property Get/Let/Set, Default | nobody named |
| 3 | Calls and parameters (named args, Optional, ParamArray, CallNew) | agent "by policy" |
| 4 | Name resolution, no overloading | agent "by policy" |
| 5 | AddressOf | agent "by policy" |
| 6 | Forms/controls, default form, StartupForm | nobody named; departs from VB6 |
| 7 | Operator typing, Decimal/Date, comparisons | nobody named |
| 8 | Compiled library references | nobody named; three sub-items open |
Open: library bundle/manifest syntax, version compatibility, core-library package identity. Deferred: local WithEvents, AddHandler. Supporting `audits/*.md` do not exist.

| M20 | CLAIMED | foundation | ca 37-157 | Eight decisions closed without owner words | n/a |
| M21 | VB6-WRONG | minor | ca 49 | WithEvents on standard-module fields called "VB-style" | object modules only |
| M22 | INVENTION | significant | ca 122 | Default form not recreated after Unload ("frozen hybrid creation rule") | auto-recreates |
| M23 | INVENTION | significant | ca 126; pf 80-89 | StartupForm loads before Main | either/or |
| M24 | CONTRADICTION | significant | ca 3, 24, 114; README 27 | Document is historical, frozen and not-yet-frozen at once | n/a |
| M25 | INVENTION | significant | ca 56, 72, 86, 97, 137 | Non-VB6 rules under "VB-style" labels: Default keyword, Interface, UDT equality, declarable Decimal | none |
| M26 | LEGACY/MISSING | significant | ca 165-191 | Kept: Rem, numeric line numbers, computed On…GoTo/GoSub, file statements, BeginProperty blocks. Rejected: DefType family | all VB6 |

## foreign-abi.md
| M27 | INVENTION | significant | fa 5-8 | `Public Export`, hard keyword Export | none |
| M28 | OVERREACH | significant | fa 10-22, 45-71, 90 | Export machinery: every entry returns a status code, result through out parameter, handles, leases, hashes | n/a |
| M29 | MISSING | foundation | fa whole | The Declare side is not specified at all: calling convention, String passing, As Any, UDT layout, LastDllError, Boolean width | stdcall, ANSI conversion, LastDllError |

## project-files.md
| M30 | INVENTION | foundation | pf 24-38; ebnf 23 | Mandatory `UBE SOURCE 1 <KIND>` + `Attribute UBE_Name`; no approval claim; duplicates VB_Name and the extension | Attribute VB_Name; VERSION lines |
| M31 | UNCLEAR | foundation | pf 40-43; spec 61 | Whether a normal build compiles an untouched VB6 .bas/.cls/.frm (grammar says yes; text says "legacy compatibility input"; bootstrap profile requires the header) | n/a |
| M32 | INVENTION | significant | pf 45-76 | Manifest: `UBE-Project 1`, quoted values, Kind, single Source key, Resource, StartupForm, LibraryReference, Optimization, DebugInformation | .vbp: Type=, Form=, Module=, Class= |
| M33 | INVENTION | significant | pf 69-71 | Source paths may not leave the project folder | `..\Shared\Common.bas` is normal |
| M34 | INVENTION | significant | pf 18, 60, 171-188, 235 | `.UBL` compiled-library bundle with hash in project file; not in vision | none |
| M35 | CONTRADICTION | significant | pf 235 vs ca 149 | .UBL specified byte by byte here, "open" in closure audit | n/a |
| M36 | CLAIMED | minor | pf 102-125 | Automatic std-lib discovery ("Owner clarification 2026-11-28"). Owner's actual words exist for the second part, Architecture-Decisions.md 311: "Code from the standard-library (and other linked source libraries), will be considered a native part of the program. Not a seperate library." | n/a |
| M37 | OVERREACH | minor | pf 106, 130, 175 | Build status in the format definition | n/a |
| M38 | CONTRADICTION | significant | pf 151-155 | Circular module initializers may wait forever | no module initializers |
| M39 | INVENTION | minor | pf 208-233 | .UBR layout, SHA-256 per entry, 64 MiB / 1024-entry caps | .frx has no cap |
| M40 | MISSING | minor | pf 9-18, 251 | .res, .pag, .dsr, .dob not addressed | exist |
| M41 | UNCLEAR | minor | pf 94 | Refers to a missing audit document | n/a |

## lang-doc/README.md
| M42 | CONTRADICTION | significant | 10, 29, 42 | Lists files that do not exist: deferred-questions.md, grammar/fixtures/, tools/validate-grammar.ps1, std-lib/tests/native-type/ | n/a |
| M43 | CONTRADICTION | minor | 13-46 | Omits adaptive-functions.md; says "frozen" beside "decisions must still close" | n/a |
| M44 | CLAIMED | significant | 7-11 | "Owner delegated the native-value mechanism decisions on 2026-10-30": `Type Name As StorageType`, intrinsic binding | none |
