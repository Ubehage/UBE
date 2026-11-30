# Condensed findings: language-spec.md sections 6-9.1, lines 671-1241 (reviewer S2)

VB6 from knowledge, nothing compiled. About 35 rules VB6-OK. 37 findings.

| ID | Class | Sev | Where (language-spec.md) | Finding | VB6 |
|---|---|---|---|---|---|
| S2-01 | INVENTION | significant | 921-976; ebnf 119-127, 209, 288 | Section 7 variable access hooks (`On Get`/`On Set`/`End Variable`); nothing else in the repository uses it; removable | Property procedures only |
| S2-02 | UNCLEAR | minor | 963-973 | Hooks refer to compound assignment and "effect annotations" that do not exist | n/a |
| S2-03 | INVENTION | foundation | 719-734, 758-784; ebnf 185 | `Intrinsic` declarations + `Attribute X.UBE_Primitive = "Role"`; heavily used by compiler and std-lib | Declare ... Lib is nearest |
| S2-04 | OVERREACH | foundation | 736-756, 786-892 | ~150 lines of bootstrap primitive role tables, evidence remarks and build caveats inside the "frozen" language contract | n/a |
| S2-05 | CLAIMED | significant | 792, 796, 880 | "owner-approved bootstrap storage roles", "Owner clarification 2026-11-10: File.TryCreateNew…" | n/a |
| S2-06 | UNCLEAR | significant | 736-749 | Undefined jargon: support authority, installed support provenance, unpublished text candidate | n/a |
| S2-07 | INVENTION | significant | 706-728; ebnf 176 | `Inline`, `ForceInline` modifiers | none |
| S2-08 | TRACED | minor | 673-694 | Single Main entry point: matches vision | Sub Main or a form |
| S2-09 | INVENTION | significant | 696-702 | Startup form loaded before Main, in addition to Main | either/or |
| S2-10 | INVENTION | foundation | 894-919 | `Dim x As T = expr` initializers; module initialization order; Module_Initialize | none |
| S2-11 | CONTRADICTION | minor | 914-915 | Refers to a circular-reference rule that is not there | n/a |
| S2-12 | INVENTION | significant | 999-1001 | AndAlso / OrElse | VB.NET |
| S2-13 | INVENTION | minor | 1001-1002 | IsNot and `Is Not` | `Not a Is b` |
| S2-14 | VB6-WRONG | minor | 984 | "Comparisons do not chain" | `a = b = c` parses as `(a = b) = c` |
| S2-15 | VB6-WRONG | minor | 1019-1022 | `TypeOf Nothing Is T` returns False | error 91 |
| S2-16 | UNCLEAR | significant | 1002-1005 | Parenthesised ByRef argument "may" pass a copy "in compatibility mode" | always passes a copy |
| S2-17 | INVENTION | significant | 1064-1075 | Object passed to Mid$/Len becomes its handle number as text | default property or error |
| S2-18 | CLAIMED | minor | 1059-1062, 1102 | "Owner-confirmed text-input rule (2026-11-10)": pointer formats as numeric text | n/a |
| S2-19 | TRACED | foundation | 1115-1121, 1166-1172 | Default skip: consequence unstated — a caller's `On Error GoTo` no longer catches run-time errors inside procedures it calls; only Err.Raise crosses | error travels up the call stack |
| S2-20 | CLAIMED | foundation | 1123-1128; error-handling 27-30 | Err.Raise always leaves the procedure, never enters its own handler | jumps to local handler |
| S2-21 | CLAIMED | significant | 1157-1160; eh 125 | Error inside a running handler is skipped | passed to caller or fatal |
| S2-22 | VB6-WRONG | minor | 1180 | `Resume 0` means numeric label 0 | same as Resume |
| S2-23 | INVENTION | significant | 1130-1136 | Err survives On Error statements and procedure exit | documented as cleared (run-time not confirmed) |
| S2-24 | MISSING | significant | 1113-1181; ebnf 354 | Err members, Erl and the `Error n` statement not specified | full Err object |
| S2-25 | CONTRADICTION | significant | 4 vs 1206; eh 105, 120 | "Frozen" with open decisions (Select Case failure, Resume targets) | n/a |
| S2-26 | CLAIMED | significant | 1191-1199; eh 84 | Failed If condition = False ("Owner correction 2026-11-28"); failed Do condition skips whole loop | Resume Next enters the Then block |
| S2-27 | INVENTION | significant | 1201-1207; eh 109 | While/For/For Each/SyncLock header failure skips the construct: "2026-11-27 delegated implementation choice" (agent-chosen) | not confirmed |
| S2-28 | CLAIMED | significant | 1217-1231 | Exit Loop leaves the OUTERMOST loop | none |
| S2-29 | INVENTION | minor | 1230 | `Exit While` called "existing" | does not exist |
| S2-30 | VB6-WRONG | minor | 1211-1214 | On…GoTo out-of-range always falls through | negative or >255 is error 5 |
| S2-31 | LEGACY | foundation | 1183-1240 | Full list kept: On…GoTo, On…GoSub, GoSub/Return, While/Wend, Open, Close, Input #, Line Input #, Get, Put, Seek, Lock, Unlock, Write #, Width #, Kill, Name…As, FileCopy, ChDir, ChDrive, MkDir, RmDir. Grammar also keeps Let, LSet, RSet, Rem, DefBool…DefVar, line numbers, GoTo, Stop, End, Erase, Mid(...) =, Load, Unload, SavePicture, Error n, Option Base, Global. 9.1 says file statements' meaning is "defined by the separately linked portable file library" | all VB6 |
| S2-32 | CONTRADICTION | significant | 1233 and 41-49 | After Print removal: Width # (serves Print #) and Write # remain; section 1 still promises VB6 file statements parse | n/a |
| S2-33 | CONTRADICTION | significant | 1234 vs 67-69; ebnf 331-337, 358 | Kill, MkDir, RmDir, ChDir, ChDrive, FileCopy, SavePicture are library procedures in VB6 but enumerated in the grammar, against "built-in functions are not grammar productions" | ordinary procedure calls |
| S2-34 | MISSING | minor | 1233-1240 | Reset, SetAttr neither kept nor listed | exist |
| S2-35 | OVERREACH | minor | 990, 1032, 1100, 1109, 1174 | Implementation notes in sections 8-9 | n/a |
| S2-36 | OVERREACH | minor | 1183 | "9.1 Legacy" section also defines Select Case, If failure rules, Do…Loop, Exit Loop | n/a |
| S2-37 | CLAIMED | minor | 986-993 | Precedence follows VB6 ("Owner-confirmed 2026-11-28"); result is correct VB6; text admits an earlier non-VB6 ordering and that the compiler may still implement it | correct |
