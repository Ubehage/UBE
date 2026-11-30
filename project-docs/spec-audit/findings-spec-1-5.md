# Condensed findings: language-spec.md lines 1-670, sections 1-5 (reviewer S1)

VB6 from knowledge, nothing compiled. About 62 of 178 rules VB6-OK. 71 findings. Section 3 (grammar conventions): all nine rules VB6-OK.

| ID | Class | Sev | Where (language-spec.md) | Finding | VB6 |
|---|---|---|---|---|---|
| S1-01 | CONTRADICTION | foundation | 41-52 vs 136, 244, 357, 426, 576, 646 | Section 1 says "a valid classic VB6 core construct has a UBE parse"; later sections reject `Dim s$`, untyped Dim/Function, `Const X = 5`, DefInt, `#10/13/2026#`, `Optional n As Long`, Private Declare in class/form, `Text1 = "abc"`, mixed-visibility properties, late binding, `b() = "text"` | all valid |
| S1-02 | CONTRADICTION | foundation | 35-39 | VB6 fallback limited to "minor behavioral details", excludes "quirks" and "documented unsupported implementation boundaries" — narrower than the owner's rule | n/a |
| S1-03 | OVERREACH | significant | 4, 7-19, 64, 139, 194, 269, 345, 560, 603 | Process/status text; "frozen" beside "are to be specified" | n/a |
| S1-04 | UNCLEAR | significant | 17-31 | Conflicts between six documents resolved by ranking | n/a |
| S1-05 | LEGACY | significant | 41-43; ebnf 281-347 | File statements, GoSub, While, Stop, line numbers as core syntax | exist |
| S1-06 | LEGACY | minor | 67-69; ebnf 364 | `Mid$(s, 2) = value` statement; only place grammar accepts `$` | exists |
| S1-07 | INVENTION | foundation | 61-65, 438 | `UBE SOURCE 1` header, `Attribute UBE_Name`, importer/save-as model | VB_Name, VERSION |
| S1-08 | INVENTION | significant | 56-59, 565 | UBE_Primitive attribute, Intrinsic declarations | none |
| S1-09 | UNCLEAR | minor | 49-51 | "identical numeric overflow" not promised | error 6 |
| S1-10 | UNCLEAR | significant | 43-44, 51 | Designer metadata "has no core-language execution semantics": does a compiled .frm show its controls? | designer block creates controls |
| S1-11 | INVENTION | significant | 73-79, 104 | Unicode/UTF-8 source, Unicode identifiers ("Unicode 18.0"); ANSI files only when selected | ANSI code page |
| S1-12 | INVENTION | minor | ebnf 475 | Identifier may start with underscore; spec never defines identifier form | must start with letter |
| S1-13 | INVENTION | minor | 80-81 | `]]` escape in bracketed identifiers | not confirmed |
| S1-14 | INVENTION | significant | 85-86 | Hard keywords AndAlso, OrElse, IsNot, Interface, Export | VB.NET |
| S1-15 | TRACED | significant | 85, 423 | CallNew, SyncLock spellings | no threads |
| S1-16 | VB6-WRONG | minor | 85-86 | WithEvents and Me listed as keywords UBE "adds" | both VB6 |
| S1-17 | INVENTION | foundation | 112, 159-166; ebnf 368 | Inline assembly blocks change scanner phase order | none |
| S1-18 | VB6-WRONG | minor | 116-118; ebnf 79 | Comment allowed after line-continuation underscore | nothing may follow ` _` |
| S1-19 | LEGACY | minor | 114-116 | Rem comments | exists |
| S1-20 | CLAIMED | minor | 122-126, 250 | `&&` LongLong suffix; `^` only exponentiation | VBA7 uses `^` |
| S1-21 | MISSING | significant | 251, 271 | Hex/octal literals not defined (is &HFFFF -1 or 65535?) | &HFFFF = -1 |
| S1-22 | VB6-WRONG | significant | 132-134, 156 | VB6 date literals called "locale-dependent" | always m/d/y in source |
| S1-23 | INVENTION | significant | 142-157 | ISO date literals by default; VB6 form needs a "compatibility mode" | #10/13/2026# |
| S1-24 | INVENTION | significant | 75, 133, 157, 435 | "Compatibility modes" never defined | n/a |
| S1-25 | UNCLEAR | minor | 172-174 | #Const scope details | not confirmed |
| S1-26 | INVENTION | minor | 185-197 | IS_IN_IDE compiler-supplied constant | none |
| S1-27 | OVERREACH | minor | 139, 252 | History of removed F/R/D suffixes; D exponent unstated | 1D5 accepted |
| S1-28 | TRACED | minor | 233, 281 | LongLong, 64-bit bounds | n/a |
| S1-29 | INVENTION | significant | 234 | IntPtr/UIntPtr; no LongPtr anywhere | LongPtr in VBA7 |
| S1-30 | INVENTION | minor | 237 | Declarable Decimal | Variant only |
| S1-31 | INVENTION | significant | 238 | Date redefined (year 0001, nanoseconds) | Double day count |
| S1-32 | UNCLEAR | minor | 229 | Boolean storage size unstated | 2 bytes |
| S1-33 | UNCLEAR | minor | 235 | "Finite" Single/Double: NaN from outside? | possible via API |
| S1-34 | MISSING | significant | 240, 467 | Late binding on Object/Variant removed | `o.Anything` resolved at run time |
| S1-35 | CONTRADICTION | foundation | 67, 244-248, 428, 450; ebnf 473 | Identifier suffixes "ignored", "not accepted", and `Mid$` "a normal call"; grammar identifier has no `$`, so `Mid$(s, 2)` as an expression cannot parse | all valid |
| S1-36 | INVENTION | foundation | 260, 265, 315, 510, 633; ebnf 117 | `Dim x As T = expr` used, never introduced | VB.NET |
| S1-37 | CLAIMED | significant | 256-272 | "Owner-confirmed integer-literal rule (2026-11-01)": literal takes destination type, default Long | Integer/Long/Double |
| S1-38 | INVENTION | significant | 274-279 | `String * n` counts Unicode scalars, allows 0, n must be a literal | UTF-16 units; constant allowed; fixed byte size |
| S1-39 | INVENTION | minor | 277, 395 | Fixed-length String must match exactly for ByRef | can pass to ByRef String |
| S1-40 | CLAIMED | significant | 284 | Arrays assign only same type and rank | Byte array <-> String |
| S1-41 | INVENTION | minor | 285 | ReDim Preserve any bound | last only |
| S1-42 | INVENTION | significant | 291-294; ebnf 130, 206 | Array rank part of type, `As Long(,)` | rank set at ReDim |
| S1-43 | INVENTION | significant | 298-301 | Self-containing Type ("empty implicit edge… materializes automatically") | error |
| S1-44 | INVENTION | minor | 304-307 | `=`/`<>` on Types | error |
| S1-45 | INVENTION | significant | 309-312 | Enum LongLong by default; `Enum Name As Long` | always Long |
| S1-46 | CLAIMED | significant | 322-340 | Opaque native value types `Type Octet As Byte` ("owner-authorized addition adopted on 2026-10-30") | none |
| S1-47 | OVERREACH | minor | 342-353 | ABI detail for opaque values | n/a |
| S1-48 | INVENTION | significant | 316, 397; ebnf 119 | Hooked variables | none |
| S1-49 | INVENTION | significant | 359-368 | Optional parameters must have a default; no IsMissing; grammar disagrees | default optional; IsMissing |
| S1-50 | CONTRADICTION | minor | 359 vs 371 | Optional/ParamArray wording | n/a |
| S1-51 | UNCLEAR | foundation | 393-398, 412 | Passing an expression or constant to a ByRef parameter: error or temporary? ByRef is the default | temporary |
| S1-52 | MISSING | significant | 393-396 | Typed variable cannot be passed to ByRef Variant parameter | allowed |
| S1-53 | CLAIMED | significant | 400-410 | "Owner decision, 2026-11-10": ByRef array element stays attached to old storage after ReDim/Erase (silent lost write) | array locked, error 10 |
| S1-54 | VB6-WRONG | minor | 432-435 | `Option Explicit On/Off` presented as VB compatibility | VB.NET only |
| S1-55 | LEGACY | minor | 436-439; ebnf 91 | DefInt family kept in grammar only to be rejected | exists |
| S1-56 | VB6-WRONG | minor | 441, 488; ebnf 105 | Global only on standard-module variable | Global Const also valid |
| S1-57 | VB6-WRONG | minor | 479-483 | Type/Enum in a class default Private | Enum is Public by default |
| S1-58 | OVERREACH | foundation | 510-561 | 50 lines of thread-safe Static-initialization machinery (depends on S1-36); two "Owner-confirmed 2026-11-28" points | Static has no initializer |
| S1-59 | INVENTION | significant | 563-570, 492 | Inline, ForceInline, Intrinsic, Export, Default modifiers | none |
| S1-60 | MISSING | significant | 659-664 | Parameterless default members removed | `Text1 = "abc"` |
| S1-61 | INVENTION | significant | 592-609 | Module_Initialize/Module_Terminate; "may remain waiting until stopped" | none |
| S1-62 | MISSING | minor | 592 | Entry-point rule not in sections 1-5 (it is in 6.1) | n/a |
| S1-63 | INVENTION | significant | 611-614, 572 | Interface…End Interface with Events | class module + Implements |
| S1-64 | INVENTION | minor | 485, 576, 616, 623 | WithEvents in standard modules; handlers must be Private | object modules only |
| S1-65 | OVERREACH | minor | 584, 636 | Reserves AddHandler/RemoveHandler/Shared for later | VB.NET |
| S1-66 | MISSING | significant | 579-582 | Declare not allowed in classes, forms, controls | Private Declare very common |
| S1-67 | MISSING | significant | 647 | Property accessors must share one visibility | mixed is legal |
| S1-68 | UNCLEAR | significant | 650 vs 357 | Setter value parameter must be ByVal; unmarked form? | unmarked accepted |
| S1-69 | INVENTION | minor | 648, 654 | Let and Set together only for Variant | both allowed |
| S1-70 | INVENTION | minor | 440, 458, 491 | "package" undefined; ambiguity instead of reference priority | project; priority order |
| S1-71 | CONTRADICTION | minor | 357 vs 363; 440 vs 488; 426 vs 244 | Rules stated two or three times with different wording | n/a |
