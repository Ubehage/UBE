# Condensed findings: grammar/ube.ebnf, grammar/conditional-compilation.ebnf, compiler/GRAMMAR-WORDS.md (reviewer G)

VB6 from knowledge; "the grammar rejects X" from reading productions by hand, not a parser. 60 findings.
Print removal: no dangling production in either EBNF or GRAMMAR-WORDS.md. Leftover mentions: std-lib/tools/build-vb6-inventory.ps1:35 ('Spc','Tab'), bootstrap-profile.md:349.

| ID | Class | Sev | Where (ube.ebnf) | Finding | VB6 |
|---|---|---|---|---|---|
| G1 | CONTRADICTION | foundation | 472-476, 364 | `Mid$`/`Left$`/`Chr$` calls cannot parse: identifier cannot contain `$`; vision names `Mid$` as a library function | ordinary names |
| G2 | VB6-WRONG | foundation | 230-232, 425 | Call statement through an indexed/called member rejected: `Forms(0).Show`, `List.Item(1).Delete`; `Foo(1)` without space rejected | valid |
| G3 | VB6-WRONG | significant | 211-213, 251-289 | `:` not allowed after declarations or block headers: `Dim i As Long: i = 1`, `Case 1: DoIt`, `For …: …: Next` | valid |
| G4 | VB6-WRONG | significant | 133-152, 258, 44-54 | Blank/comment lines not allowed inside Type, Enum, Interface, before first Case | valid |
| G5 | CONTRADICTION | significant | 331-337, 356-359 | Library procedures as statements: Kill, FileCopy, ChDir, ChDrive, MkDir, RmDir, Load, Unload, SavePicture | library procedures with call syntax |
| G6 | CONTRADICTION | minor | 71, 91-97 | DefInt family in grammar only to be rejected | valid |
| G7 | CONTRADICTION | significant | 305-348 | Print # removed, siblings remain; `Debug.Print a; b` no longer parses (`;` exists nowhere) | valid |
| G8 | CONTRADICTION | significant | 19-28 | Native header vs vision "classic text formats" | n/a |
| G9 | VB6-WRONG | minor | 115-116 | WithEvents shape: `Dim WithEvents` rejected, bare `WithEvents x` accepted | Dim/Private/Public WithEvents |
| G10 | VB6-WRONG | minor | 99-105, 113, 178 | Visibility words accepted where VB6 rejects (`Public Dim`, `Friend Const`…) | errors |
| G11 | VB6-WRONG | minor | 299-301 | Exit While called existing | VB.NET |
| G12 | VB6-WRONG | minor | 85-89 | Option Compare Database; Option Explicit On/Off | Access only; VB.NET |
| G13 | VB6-WRONG | minor | 393-397; cc 27-30 | One comparison per expression; `Not` not allowed as right operand | `a = b = c`, `a = Not b` valid |
| G14 | VB6-WRONG | minor | 274-275 | `Next i, j` written so it cannot parse | closes two loops |
| G15 | VB6-WRONG | minor | 309-315 | Open requires `For mode` | optional |
| G16 | VB6-WRONG | minor | 321-324 | `#` optional in Input # (not confirmed) | probably required |
| G17 | VB6-WRONG | minor | 444 | `String * n` requires digits | constant allowed |
| G18 | VB6-WRONG | minor | 475 | Identifier may start with `_` | letter only |
| G19 | VB6-WRONG | minor | 445-448, 432 | `Any`, `Decimal` as general type names; `New` as general expression | restricted |
| G20 | VB6-WRONG | minor | 30-42 | Legacy header variants (`VERSION 5.00 FORM`…) probably invented; no headerless alternative | VERSION 1.0 CLASS / VERSION 5.00 |
| G21 | VB6-WRONG | minor | various | `&123` octal, leading `!` in With, `If x Then 100`, `(,)` rank, Event Optional, `^` missing in #If, unary sign precedence differs between the two grammars | as noted |
| G22 | INVENTION | foundation | 19-28 | `UBE SOURCE n MODULE|CLASS|FORM|CONTROL` + `Attribute UBE_Name` | none |
| G23 | INVENTION | foundation | 147-159 | Interface … End Interface | class + Implements |
| G24 | INVENTION | foundation | 119-127 | Variable hooks On Get/On Set/End Variable | Property procedures |
| G25 | INVENTION | significant | 285-287 | SyncLock | VB.NET |
| G26 | INVENTION | significant | 233, 428, 434 | CallNew | none |
| G27 | INVENTION | significant | 185-189 | Intrinsic declarations | none |
| G28 | INVENTION | significant | 176-179 | Export, Inline, ForceInline | none |
| G29 | INVENTION | minor | 156, 183 | Default modifier | VB_UserMemId attribute |
| G30 | INVENTION | significant | 372-376 | Asm | none |
| G31 | INVENTION | significant | 377 | Bytecode | none |
| G32 | INVENTION | significant | 388-401; cc 24, 26 | AndAlso, OrElse, IsNot, Is Not (also in #If) | VB.NET |
| G33 | INVENTION | significant | 117-118 | Declaration initializer `= expr` | VB.NET |
| G34 | INVENTION | minor | 139-140 | Enum … As Long/LongLong | none |
| G35 | INVENTION | significant | 447-448 | IntPtr, UIntPtr | LongPtr (VBA7) |
| G36 | INVENTION | significant | 465; spec 132-157 | ISO date literals; VB6 date literals off by default | #10/13/2026# |
| G39 | CLAIMED | foundation | 110, 117, 138, 155, 164, 193, 197, 206 | Every declaration requires As (even `Const MAX = 10`); no type characters ("Owner-confirmed on 2026-11-28") | `Const MAX = 10`, `Dim s$` valid |
| G40 | CLAIMED | minor | 301 | Exit Loop | none |
| G42 | CLAIMED | significant | 1-3, 133-136 | Alias `Type Name As type … End Type` ("owner-authorized native-value addition adopted on 2026-10-30") | none |
| G43 | CLAIMED | minor | 469-470 | `&&` suffix | none |
| G44 | TRACED | minor | 140, 445 | LongLong | none |
| G41 | LEGACY | significant | 305-348 | Open, Close, Input #, Line Input #, Get, Put, Seek, Lock, Unlock, Write #, Width #, Name…As | all VB6 |
| G45-G51 | LEGACY | minor | 81, 88, 91-97, 105, 224-227, 281-303, 354, 364, 421 | GoSub, Return, On…GoTo/GoSub; line numbers; Let, LSet, RSet, Mid(...)=; Rem; While/Wend; Stop, End, Error n; Global, DefXxx, Option Base, bang access | all VB6 |
| G52 | LEGACY/OVERREACH | minor | 30-63 | Designer file text (Begin, BeginProperty, Object, Reference, VERSION) in the language grammar | file format |
| G53 | MISSING | significant | 236-238 | `ByVal` at the call site (`SendMessage h, m, 0, ByVal 0&`) | very common in API code |
| G57 | MISSING | minor | — | Date =/Time = statements, graphics method syntax (Line, Circle, PSet), On Local Error, Declare CDecl, MidB | valid |
| G58 | OVERREACH | minor | GRAMMAR-WORDS.md | Mechanical dump (hex digits A-F listed as words); no reserved-word list exists anywhere | n/a |
| G59 | UNCLEAR | foundation | spec 81-87 | Which words are reserved is not stated: Name, Width, Load, Kill, Open, Close, Get, Put, Lock, Line, Input, Write, Error, Stop start statements; if reserved `Width = 100` and a method named `Close` break | fixed list |
| G60-G62 | UNCLEAR/OVERREACH | minor | spec 85, 93, 172 | "adds" WithEvents/Me; leftover Print mentions; #Const rules not confirmed | n/a |

Non-VB6 keywords in the grammar: CallNew, SyncLock, Asm, Bytecode, Exit While, Exit Loop, On Get/On Set/End Variable, Interface, Intrinsic, Export, Inline, ForceInline, Default, UBE SOURCE header, UBE_Name, Option Explicit On/Off, Option Compare Database, Enum…As, Type Name As, initializer, AndAlso, OrElse, IsNot, Is Not, LongLong, IntPtr, UIntPtr, declarable Decimal, `&&`.

VB6 forms present and correct in shape: Property Get/Let/Set, Enum, Implements, Event, RaiseEvent, With, Select Case, Declare (Lib, Alias, As Any), ReDim [Preserve], Erase, Static, Optional, ParamArray, ByVal/ByRef parameters, Like, Is, TypeOf…Is, named arguments, line continuation, AddressOf, Friend, For Each, Do loops, On Error/Resume, Imp/Eqv/Xor, `\`, Mod, bracketed identifiers, &H/&O, literal suffixes, #Const/#If.
