# Condensed findings: language-definition.md 5-7, threading.md, managed-memory.md (reviewer D3)

VB6 statements from knowledge, nothing compiled. 33 findings, 14 rules VB6-OK.
Owner's own words on this topic: only "native threads, managed memory" (README line 14). No owner sentence quoted for CallNew, SyncLock, atomics, sync classes, thread functions, CollectGarbage, tracing collection or delayed Class_Terminate. Only dated claims: two 2026-11-28 Static-local paragraphs (paraphrase).
About 60% of threading.md and 85% of managed-memory.md is runtime/collector design, not language.
New names: 2 keywords (CallNew, SyncLock), 7 library classes (AtomicBoolean/Long/LongLong/Object, ThreadEvent, Semaphore, MessageQueue), 9 functions (CreateThreadEvent, CreateSemaphore, CurrentThreadId, ThreadIsAlive, ThreadWait, ThreadRequestStop, ThreadStopRequested, ThreadYield, CollectGarbage).

| ID | Class | Sev | Where | Finding | VB6 |
|---|---|---|---|---|---|
| D3-01 | CONTRADICTION | foundation | def 650-664; spec 1360-1365; mm 85-96 | Deterministic Class_Terminate dropped; three documents say "exactly once", "at most once", "leaves scope" | runs immediately at last release |
| D3-02 | INVENTION | foundation | mm 5-7; def 604-607 | Mandatory tracing (moving, stop-the-world) collector taken as meaning of "managed memory"; counting + cycle collector would keep VB6 timing | reference counting |
| D3-03 | UNCLEAR | significant | mm 85-90, 100-101; def 639-641 | Which thread/statement runs Class_Terminate is not stated; may run inside another thread's allocation | releasing thread |
| D3-04 | UNCLEAR | minor | mm 86-87; spec 1364; def 739 | "Resurrection is a controlled error": no source-level meaning | not confirmed |
| D3-05 | INVENTION | significant | mm 74-77 | Collector may move allocations; no stable addresses for API calls | VarPtr/StrPtr/Declare rely on stable addresses |
| D3-06 | INVENTION | foundation | def 1088-1104; spec 1390; ebnf 434 | CallNew keyword (expression and statement, LongLong id); small and VB-like; unclear whether object methods allowed | none |
| D3-07 | INVENTION | significant | def 1217, 1237-1239, 1257, 1276; thr 72-87 | Yes/no results as Long 1/0, inconsistently mixed with Boolean | Boolean |
| D3-08 | INVENTION | significant | def 1163-1186 | SyncLock accepts only an object; a shared Long needs a dummy object | none (VB.NET same) |
| D3-09 | INVENTION | significant | def 1194-1227; thr 59-87 | Seven sync classes and C++-style atomics in the 1.0 language definition | none |
| D3-10 | CONTRADICTION | foundation | def 1126-1135 vs 611-614; thr 21-22; spec 1399 vs 1360 | ByRef argument to CallNew must stay valid for the worker, but locals end at scope exit; ByRef is the default | n/a |
| D3-11 | CONTRADICTION | significant | def 1284-1288; thr 192-200 | Completion records bounded and never discarded: a long-running program runs out of threads forever | n/a |
| D3-12 | CONTRADICTION | minor | def 1108-1111 vs 1276-1280; thr 192 | Old thread id: error in one place, zero in another; zero both invalid and in range | n/a |
| D3-13 | INVENTION | significant | def 1149-1161; spec 1430; thr 177 | Forms usable from any thread through transparent dispatch; "where practical" deadlock detection | single UI thread |
| D3-14 | VB6-WRONG | significant | mm 49-50; spec 1376-1381 | Unload sets every reference to the form to Nothing | form object survives |
| D3-15 | VB6-WRONG | significant | def 1302; mm 39-43 | WithEvents allowed in standard module; source keeps receiver alive | object modules only |
| D3-16 | CONTRADICTION | significant | def 3, 1377 vs 1348; thr 3 vs 119, 149, 209 | "Frozen" contract lists its own open decisions | n/a |
| D3-17 | CLAIMED | foundation | def 1404-1420 | Section 7 asserts blanket owner approval and admits historical evidence is missing | n/a |
| D3-18 | CLAIMED | significant | thr 12-13, 43-45, 122-151; mm 30-37 | Static-local initializers with cross-thread waiting/retry: thirty lines of machinery for a form VB6 lacks | Static has no initializer |
| D3-19 | MISSING | significant | def 1262-1267; thr 100-103; spec 1413 | A worker's failure is silently lost unless someone calls ThreadWait | unhandled error ends program |
| D3-20..28 | OVERREACH | sig/minor | thr 36-57, 162-214; mm 9-28, 52-72, 105-129; def 1137, 1284, 1353, 1383-1420 | Happens-before formalism, roots, safe points, barriers, low-memory internals, test lists, internal locks, limits, backend guarantees, architecture/status sections | n/a |
| D3-29 | CONTRADICTION | minor | def 1331-1340 vs spec 1426 | Events always synchronous vs "unless an API documents otherwise" | synchronous |
| D3-30 | CONTRADICTION | minor | def 623 vs 639-648; mm 82; spec 1362 | "Collection time not observable" vs CollectGarbage result | none |
| D3-31 | UNCLEAR | minor | def 1160, 1178, 1225; thr 80 | Sentences without determinable meaning | n/a |
| D3-32 | UNCLEAR | minor | def 1290-1351 | Section 5.4 title hides 60 lines of event rules | n/a |
| D3-33 | TRACED | minor | def 1118, 1231, 1244, 1343; thr 98 | Thread creation failure is FAIL; per-thread Err; cooperative stop only | n/a |

What a VB6 programmer must learn for one thread and one shared variable: CallNew (one word); result is a LongLong id; globals are shared; `Counter = Counter + 1` can lose updates without crashing; to make it safe choose among SyncLock on an object (dummy object needed for a Long), AtomicLong, or MessageQueue, with nothing saying which is normal; ThreadWait returns Long 1/0; program continues while a worker runs; Err is per thread.

Managed memory, gains: cycles collected, no dangling objects. Losses: Class_Terminate no longer the moment the object dies (file-closing classes, hourglass/guard objects break), unknown thread for termination code, no stable addresses for API calls.
