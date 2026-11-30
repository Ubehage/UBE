# Condensed findings: language-spec.md sections 10-16 and conversion-table.md (reviewer S3)

VB6 from knowledge, nothing compiled. 46 rules VB6-OK. 43 findings.
README/Project-Vision contain none of: CallNew, SyncLock, Asm, Bytecode, Export, AndAlso, IsNot, IntPtr, Decimal, Hook, CollectGarbage.

| ID | Class | Sev | Where (language-spec.md unless noted) | Finding | VB6 |
|---|---|---|---|---|---|
| S3-01 | INVENTION | significant | 1244-1285 | `Asm` statement and block; dialect and variable access undefined | none |
| S3-02 | INVENTION | significant | 1245, 1255, 1282 | `Bytecode "..."` statement with no defined meaning | none |
| S3-03 | INVENTION | minor | 1276, 1311 | "unsafe context" compiler setting, undefined | none |
| S3-04 | CONTRADICTION | minor | 1242-1285 | Low-level features scattered over sections 3, 6, 11 and the table | n/a |
| S3-05 | OVERREACH | minor | 1279, 1534; table 85 | Build-status disclaimers in normative text | n/a |
| S3-06 | LEGACY | foundation | 1296-1298, 42-43 | GoSub/Return, standalone End, "unstructured file I/O" declared accepted; contradicts Print removal | all VB6 |
| S3-07 | INVENTION | minor | 1297 | "opt-in modernization diagnostics" | none |
| S3-08 | TRACED | minor | 1299 | Untyped declarations and Option Explicit Off are errors | untyped = Variant |
| S3-09 | MISSING | significant | 1301-1306 | AddressOf narrower than VB6: cannot be stored (e.g. in a WNDCLASS field) | any Long parameter |
| S3-10 | INVENTION | significant | 1308-1310 | Inline, ForceInline, Intrinsic, Default modifiers; variable hooks (GetHook/SetHook) | none |
| S3-11 | TRACED | foundation | 1360-1365 | GC replaces counting; Class_Terminate "at most once", not immediate | immediate, exactly once |
| S3-12 | INVENTION | significant | 1355-1358 | `As New` eager, never re-creates | lazy, re-creates |
| S3-13 | INVENTION | foundation | 1375-1386 | Unload sets all references to Nothing; identity not revivable; default form not re-created | object survives, reloads |
| S3-14 | VB6-WRONG | minor | 1327 | Forms run Class_Initialize; Form_Initialize/QueryUnload/Terminate absent | Form_Initialize |
| S3-15 | MISSING | minor | 1340 | Dynamic control arrays (`Load Text1(1)`) excluded | common |
| S3-16 | INVENTION | minor | 1336 | `New ControlType` | not possible |
| S3-17 | OVERREACH | significant | 1316-1347, 1373-1386 | Form/control framework lifecycle in the core language; Load/Unload as statements | Load/Unload are VB6 statements |
| S3-18 | UNCLEAR | minor | 1346 | `Unload Nothing` "remains" a no-op | not confirmed |
| S3-19 | INVENTION | minor | 1362, 1411 | Long 1/0 status results | Boolean |
| S3-20 | INVENTION | foundation | 1390-1400 | CallNew thread-start expression; ByRef lifetime duty on programmer | none |
| S3-21 | INVENTION | foundation | 1405-1407 | SyncLock, atomics, thread events, semaphores, message queues | none (SyncLock is VB.NET) |
| S3-22 | INVENTION | significant | 1409-1424 | Thread stop/wait/failure transfer rules | none |
| S3-23 | INVENTION | foundation | 1402-1405 | Every shared access must be tear-free and memory-safe (cost against speed) | none |
| S3-24 | INVENTION | significant | 1430 | Transparent dispatch of UI calls to owning thread | single thread |
| S3-25 | INVENTION | minor | 1434-1442 | Event subscription snapshot/order rules | order undocumented |
| S3-26 | INVENTION | significant | 1444-1448 | Program stays alive after Main while threads, timers, listeners exist | ends unless a form is loaded |
| S3-27 | INVENTION | foundation | 1546-1549; table 39 | Date is not a number; no arithmetic | Double serial |
| S3-28 | INVENTION | significant | 1513 | `+` numeric only; "1" + "2" unclear (3 or error) | "12" |
| S3-29 | INVENTION | significant | 1461-1465; table 35-38 | Invariant text conversions; ISO date text | regional settings |
| S3-30 | CLAIMED | significant | 1467-1478; table 60 | Shortest round-trip formatting ("owner-approved", undated) | 7/15 digits |
| S3-31 | CLAIMED | minor | 1516-1536; table 66-86 | `\`/Mod in LongLong ("Owner-confirmed 2026-11-20, extended 2026-11-28"); stated three times | Long |
| S3-32 | CLAIMED | significant | table 14-26 | Unsuffixed integer literal typed from destination | Integer/Long/Double by size; 30000+30000 overflows |
| S3-33 | VB6-WRONG | significant | 1491-1497, 1505 | Result types differ: Byte+Byte = Integer (VB6 Byte); Double+Currency = Double (VB6 Currency); Currency/Currency = Decimal (VB6 Double); Single/Single = Double (VB6 Single) | as noted |
| S3-34 | INVENTION | significant | 1540, 1558 | AndAlso, OrElse, IsNot | VB.NET |
| S3-35 | LEGACY | minor | 1538 | Eqv, Imp | exist, rarely used |
| S3-36 | INVENTION | significant | 1480, 1499, 1544; table 46 | Declarable Decimal, IntPtr/UIntPtr, unsigned rules | LongPtr in VBA7 |
| S3-37 | INVENTION | minor | 1551 | Option Compare Text locale-independent | locale |
| S3-38 | MISSING | significant | table 33, 39-41, 109, 115 | Collected: VB6 allows / UBE forbids: Date<->number, `+` on strings, object default-property conversion, True to Byte, Byte array <-> String, locale-formatted text. UBE allows / VB6 forbids: Byte+Byte>255, `\` beyond Long, 30000+30000 into Long, Empty to reference, ISO dates | n/a |
| S3-39 | OVERREACH | minor | table 132; 1488, 1579 | Test obligations and history in rules | n/a |
| S3-40 | INVENTION | significant | 1569-1574 | Public Export, Library kind, "external lease" | ActiveX DLL |
| S3-41 | CONTRADICTION | significant | 1585 vs 48 | Section 16 admits UBE keywords break VB6 names; reserves nothing concrete | bracketed names exist |
| S3-42 | CONTRADICTION | minor | table 6 vs 27, 1452 | Which document is the authority for conversions | n/a |
| S3-43 | UNCLEAR | minor | 1323, 1385, 1410, 1441; table 32, 117 | "approved", "controlled manner" used with no approver or date | n/a |
