# Condensed findings: language-definition.md lines 1-469 (reviewer D1)

VB6 from knowledge, nothing compiled. 31 rules VB6-OK, 9 traced enhancements, 39 findings.
README:79-86 (owner's words): "Variables must be explicitly declared and types are checked, but the runtime still supports convenient automatic conversions"; "All valid VB6 code is intended to compile in UBE".

Ten "confirmed design principles" (lines 26-40): in the vision: Basic-family syntax, strict types with obvious conversions, FAIL+Err, minimal compiler with library built-ins, portability, LLVM, Windows first. Claimed only: CallNew. Not in vision, no approval: compile-time diagnosis of provably invalid programs; recursive custom data types.

| ID | Class | Sev | Where (language-definition.md) | Finding | VB6 |
|---|---|---|---|---|---|
| D1-01 | OVERREACH | minor | 3-20 | Preamble is process history; blanket "owner-confirmed" | n/a |
| D1-02 | CONTRADICTION | foundation | 3, 8-10, 380-381 | "Frozen" but subordinate to language-spec, duplicated, holds a stale open item error-handling.md already settles | n/a |
| D1-03 | INVENTION | significant | 28, 162-170, 221, 246, 379, 406 | Known-bad constant conversions are compile-time errors | compiles, run-time error 13 |
| D1-04 | CLAIMED | significant | 31 | CallNew as thread syntax | none |
| D1-05 | INVENTION | foundation | 32 | Recursive custom types as "confirmed principle" | rejected |
| D1-06 | OVERREACH | minor | 42-47 | Link-time elimination as a principle | n/a |
| D1-07 | CONTRADICTION | foundation | 27, 148-150, 273, 385-397, 465 | "Strict typing" stretched: forbids Date-as-number, `+` on strings, default-property conversion, `Dim s$`, True into Byte, constant conversions; against README "all valid VB6 code compiles" | all allowed |
| D1-08 | INVENTION | foundation | 51-66; spec 61-65; ebnf 25 | Mandatory `UBE SOURCE 1 <KIND>` header and `Attribute UBE_Name`; missing header is an error | `VERSION 1.0 CLASS`, `Attribute VB_Name`; .bas has no version line |
| D1-09 | UNCLEAR | significant | 68-73 | Whether an unmodified VB6 file compiles ("recognizable only as legacy compatibility input") | n/a |
| D1-10 | INVENTION | significant | 75-91 | `Export` keyword, `Kind = "Library"` | ActiveX DLLs only |
| D1-11 | OVERREACH | significant | 89-99 | Foreign ABI machinery (leases, handles) | n/a |
| D1-12 | OVERREACH | minor | 101-111 | Compiler internals (IR, lowering) | n/a |
| D1-13 | INVENTION | significant | 130-134; spec 719-767 | `Intrinsic` declaration keyword | none |
| D1-14 | CLAIMED | minor | 120-128 | "Owner clarification 2026-11-28": source libraries are part of the program; rest is machinery | COM references |
| D1-15 | OVERREACH | minor | 113-118, 136-144 | Platform substrate inventory | n/a |
| D1-16 | INVENTION | significant | 158-159, 166, 178, 392 | `Dim X As T = value` initializers (VB.NET), used in every example | syntax error |
| D1-17 | CLAIMED | foundation | 193-197; spec 244-254 | No identifier type suffixes; unclear how `Mid$`, `Left$` are spelled | `Dim s$` valid |
| D1-18 | CLAIMED | minor | 199-202 | Real-literal suffixes; `D` exponent not accepted | `1D2` probably accepted (not verified) |
| D1-19 | CLAIMED | minor | 204-206, 412-430 | `\` and `Mod` give LongLong; rule written three times | Long |
| D1-20 | INVENTION | minor | 234-242; table 33 | True cannot be stored in Byte | stores 255 |
| D1-21 | INVENTION | significant | 213-224, 399-404 | Text/number conversion ignores regional settings | uses locale |
| D1-22 | CLAIMED | significant | 250-264 | Shortest round-trip number text: 0.1+0.2 prints 0.30000000000000004; -0 printed | 15 digits, prints 0.3 |
| D1-23 | INVENTION | foundation | 266-275, 335-339, 466; spec 238, 1546 | Date redesigned: not a number, no arithmetic, ISO text, year 0001, nanoseconds | Double serial; Now + 1 works |
| D1-24 | INVENTION | significant | 277-298 | `Enum ... As Long`, default LongLong | always Long |
| D1-25 | INVENTION | minor | 318-321 | ReDim Preserve may resize any dimension | last dimension only |
| D1-26 | CLAIMED | significant | 311-316 | "Prepared element aliases" instead of array locking | error 10 when array locked |
| D1-27 | INVENTION | minor | 323-333 | Option Compare Text locale-independent | system locale |
| D1-28 | VB6-WRONG | minor | 375-376; spec 1556 | Null propagates through concatenation | `&` treats Null as "" |
| D1-29 | INVENTION | minor | 368-370; table 109 | Empty converts to Nothing | error 424 |
| D1-30 | INVENTION | minor | 341-344 | Variant holds any custom type | only public UDTs |
| D1-31 | CONTRADICTION | minor | 444 vs spec 1540 | AndAlso/OrElse operand rule differs between documents | n/a |
| D1-32 | INVENTION | significant | 441-450 | AndAlso, OrElse, IsNot, and two-word `Is Not` | none (VB.NET) |
| D1-33 | INVENTION | significant | 385-397; spec 1064-1073 | Objects never convert through a default property; `Mid$(PictureBox,…)` works on handle digits | `n = Text1` works |
| D1-34 | OVERREACH | minor | 261, 429, 438, 452 | Rules for future shift operators, profile status, test requirements | n/a |
| D1-35 | INVENTION | significant | 461-468 | Declarable Decimal, IntPtr, UIntPtr | Decimal only in Variant; LongPtr in VBA7 |
| D1-36 | INVENTION | significant | 464-465; spec 1513 | `+` no longer joins strings; "1" + "2" becomes 3 | "12" |
| D1-37 | CONTRADICTION | significant | 146-468 | Section 3 is a third copy of rules in spec 4/14 and conversion-table, with differences | n/a |
| D1-38 | UNCLEAR | minor | 182, 247, 358 | Jargon ("unfinished destination assignment does not commit") | variable keeps old value |
| D1-39 | LEGACY | minor | 69, 195, 200, 215, 226, 301, 331 | Option Base; Option Compare Database (recognised only to reject); String * n; literal type characters; &O octal; classic VERSION/Attribute lines | all VB6 except Compare Database (Access) |
