# Condensed findings: language-definition.md section 4 (lines 470-1083), reviewer D2

VB6 statements from knowledge, nothing compiled. ~44 rules VB6-OK. 35 findings.
Only ~140 of 614 lines are about custom types; the rest is GC, forms, modules, interfaces, properties, modifiers, Exit Loop.
Dependency on recursive Types elsewhere is small: language-spec.md 298-307, managed-memory.md 13, Architecture-Decisions.md 432; bootstrap/compiler only parse and name-resolve it, layout rejects it (Code 8 Reason 40). No runtime exists for it.

| ID | Class | Sev | Where (language-definition.md) | Finding | VB6 |
|---|---|---|---|---|---|
| D2-01 | CLAIMED | foundation | 32, 470-479; spec 298 | Recursive Type; only backing is heading "Confirmed design principles", no date, no owner words | VB6 rejects a Type containing itself |
| D2-02 | INVENTION | foundation | 493-506 | Reading a recursive field allocates a zeroed child; a read changes the variable | never allocates on read |
| D2-03 | INVENTION | foundation | 483-484, 504-510 | No Nothing/Is/exists test on the field; cannot find end of a list; walking deep-copies each step | classes with Is Nothing and Set |
| D2-04 | INVENTION | significant | 531-547; spec 304-307 | `=`/`<>` compare whole Type values field by field | compile error |
| D2-05 | CONTRADICTION | foundation | 604-607 | Tracing GC justified by "recursive graphs may contain cycles", but recursive Types are deep-copied values and cannot form cycles. README says "managed memory", not tracing GC | reference counting |
| D2-06 | UNCLEAR | minor | 498-500 | Example uses undeclared `Value` (left from Print removal) | Variable not defined |
| D2-07 | OVERREACH | minor | 486-491, 511-514, 536-538, 599-602 | Hidden storage, layout metadata: compiler design in language text | n/a |
| D2-08 | INVENTION+OVERREACH | significant | 565-597 | Foreign opaque handle and lease scheme for exported libraries | COM references |
| D2-09 | TRACED | minor | 516-529, 611-620 | Scope release; object fields share reference on copy: sound | same |
| D2-10 | INVENTION | foundation | 622-625, 650-664 | Class_Terminate delayed, timing not guaranteed | runs immediately on last release |
| D2-11 | INVENTION | minor | 633-648 | CollectGarbage() As Long returning 1/0 | none |
| D2-12 | CONTRADICTION | minor | 666-674 vs 728-729 | Unload example unloads an ordinary class, which the section forbids | Unload is for forms |
| D2-13 | INVENTION | significant | 695-697, 713-714, 725-726, 868-870 | After Unload every referring variable becomes Nothing; identity cannot be revived | form object survives Unload and can reload |
| D2-14 | INVENTION | significant | 850-854 | Default form instance not recreated after Unload | Form1 reloads on next reference |
| D2-15 | CONTRADICTION | minor | 699-701, 891-892 | "Frozen" text says rules are still needed before it is normative | n/a |
| D2-16 | INVENTION | minor | 716-726 | Control_Unload(Cancel) event; Unload on any control | none |
| D2-17 | CLAIMED | significant | 810-834; spec 1355-1357 | `Dim A As New` constructs immediately, never re-creates; owner-confirmed claim covers only Static retry (2026-11-28) | created on first use, re-created after Nothing |
| D2-18 | INVENTION | significant | 872-899, 910-914 | Module_Initialize / Module_Terminate run before/after Main | none |
| D2-19 | CONTRADICTION | significant | 887-891 | Circular module initialization may wait forever, warning only | n/a |
| D2-20 | INVENTION | significant | 901-908 | StartupForm loads a form before Main | startup is Sub Main or a form, not both |
| D2-21 | INVENTION | foundation | 924-937, 977-982; ebnf 147 | `Interface ... End Interface` (VB.NET); VB6 IWriter_Write naming does not compile as written | interface is a class module + Implements |
| D2-22 | MISSING | significant | 971-975 | Parameterless default properties removed (`Text1 = "abc"`); new `Default` modifier | pervasive in VB6 |
| D2-23 | VB6-WRONG | minor | 967-969 | Property accessors must share one visibility | Public Get with Friend/Private Let is legal |
| D2-24 | UNCLEAR | minor | 844-845 | `UBE_Name` attribute undefined here | VB_Name |
| D2-25 | TRACED | minor | 993-994 | CallNew starts a thread | no threads |
| D2-26 | UNCLEAR | minor | 999-1000 | Left-to-right argument evaluation stated as VB; VB6 order not confirmed | not confirmed |
| D2-27 | VB6-WRONG | minor | 1025-1044 | AddressOf only as argument to external Declare | any Long parameter |
| D2-28 | INVENTION | significant | 1064-1069 | New modifiers Inline, ForceInline, Intrinsic, Export, Default | none |
| D2-29 | CLAIMED | significant | 1073-1082 | Exit Loop leaves the OUTERMOST enclosing loop ("Owner-approved 2026-11-20", not quoted) | Exit For/Do leave innermost |
| D2-30 | CLAIMED | minor | 743-749, 1056-1062 | Static locals with initializers, retry, sharing | zero-initialised, no initializer |
| D2-31 | TRACED | minor | 767-788 | No Try/Finally/Using; resources are the programmer's job | same |
| D2-32 | OVERREACH | minor | 790-793 | "The compiler is held to the same rule" | n/a |
| D2-33 | CONTRADICTION | significant | 470-1083 | Section title hides unrelated inventions | n/a |
| D2-34 | MISSING(note) | minor | 549-555, 841-842 | Reserves weak references, value equality for later; nobody recorded as asking | none |
| D2-35 | VB6-WRONG | minor | 837-839, 883 | Class_Initialize cannot be called directly | callable inside the class |
