# `String` values and managed memory

This is the record of the work that gave the compiler real `String` values
and the automatic memory management they need. It was finished in November
2026 (the work was approved on 2026-11-13; one part is dated 2026-11-20).

Related records: the text library is described in `../std-lib/TEXT.md`, the
runtime side of managed memory in `../runtime/managed-memory.md`, and the
runtime's text gates in `../runtime/tests/managed-text/README.md`.

**Open:** `../lang-doc/language-spec.md` (sections 2 and 6) says a `String`
behaves as in VB6: it can be changed in place with `Mid(...) =`, and VB6 code
measures and indexes it as VB6 does. The storage described here is UTF-8
that cannot be changed in place, and `Text.Length` counts Unicode scalar
values. Bringing the two together is the roadmap item "VB6 strings" in
`Roadmap.md`. Object lifetime as in VB6 (section 7) against the tracing
collector described here is the roadmap item "VB6 object lifetime".

Words used here: a *root* is a place the collector starts from (a variable, a
parameter, a temporary). A *layout* says which cells of a block are
references. The *seed* is the VB6-built bootstrap compiler. *O0* and *O2* are
the unoptimized and the optimized build.

## What the compiler does

`String` values work everywhere in the profile the compiler admitted at that
time: literals, empty start values, assignment, parameters and results,
`ByVal` copies, `ByRef` aliases, values captured by a worker thread, and
fields and elements of records and arrays. `&` joins two texts. Comparison
is binary. The order of evaluation as written, the passing on of failures
and the keeping of a destination after a failure hold for text as for
numbers.

A program does not allocate or free text. A copy behaves as a value. An
operation that fails leaves earlier values as they were. Nothing extra has
to be installed to run a program.

The compiler's own source still keeps its text in counted `Byte` arrays (see
`text/README.md`).

### Storage

- The bytes of a text are UTF-8 and are never changed after they are made. A
  text has a byte length and a count of Unicode scalar values.
- A `String` variable holds an opaque identity of managed storage. Zero is
  the empty text. Two variables may share the same bytes; a program cannot
  see that.
- The address of the bytes is never a value of the language, and the
  identity of live storage is never used again for other storage.
- Two records are equal when their text has the same content, not when the
  identities are the same.

### Roots and layouts

- The compiler emits exact roots and layouts for `String` locals, globals,
  parameters, results, temporaries, fields of arrays and records, and worker
  captures.
- Roots are registered before any call that can allocate and before a thread
  is published. They are released on every way out: ordinary, through a
  handler, on failure and on cancellation.
- A result is handed from the called procedure to the caller as a root,
  with no moment in between where a collection could miss it. The handoff is
  consumed also when `CallNew` discards a `Function`'s result.
- Roots of a worker's captures are registered before the worker is
  published. Keeping the native capture alive is not enough: it does not
  trace the managed values in it.
- An old array payload that an element reference or a capture still owns
  stays scannable with its exact layout after the array's descriptor was
  replaced.
- Not every allocated block is a root, and a numeric cell is never taken
  for a reference.
- A grouped `ByRef` argument that was converted (text to number) is boxed
  with the type of the parameter, so that a number is not read as a root
  (`NativeOwnership`).

### The collector

- It is a tracing collector that stops the program's threads in a
  coordinated way and does not move storage.
- Each program owns its collection state. Threads publish their roots at
  safe points.
- The traversal and the text algorithms are ordinary UBE code
  (`std-lib/src/portable/ManagedMemory.bas`, `Text.bas`). The marking is
  iterative and safe for cycles. It queues each block once when it is first
  found. The same workspace is used for the blocks to free, but only after
  all roots, edges and allocation data were read without failure.
- Only what cannot be written in UBE is behind intrinsic roles: native
  allocation, exact access to metadata and roots, atomic publication, and
  the meeting point of threads.
- The collector works with the existing ownership of blocks. There is no
  separate heap for text. Arrays of numbers and native resources (files,
  processes, thread records, `Err`) keep their own rules.
- A write of a managed reference goes through a versioned publication
  barrier. This includes copies of aggregates and captured values.
- A wait that blocks, and a call of the operating system, first publish a
  safe state. A thread never parks while it holds a storage, descriptor or
  worker-registry lock that another thread or the collector needs.
- New storage is allocated privately, all its managed fields are set to
  neutral values, and it is published only when it is complete.
- When an allocation fails, a collection runs and the allocation is tried
  once more.
- When the collector cannot get its workspace, marking stops and nothing is
  swept. The collector's own bookkeeping never starts another collection.

### The text library

Module `Text` of UBECore (`std-lib/src/portable/Text.bas`) has these typed
procedures:

```vb
Public Function Length(ByRef Value As String) As LongLong
Public Function FromUtf8(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long) As String
Public Sub ToUtf8(ByRef Value As String, ByRef Result() As Byte)
```

- `Length` counts Unicode scalar values. A zero inside the text counts.
- `FromUtf8` takes a checked offset and count in bytes and refuses a wrong
  encoding. It does not remove a byte-order mark or an end mark. It copies
  the input bytes before it checks them.
- `ToUtf8` gives an independent byte array that starts at index zero, and
  only when it succeeded.
- Empty input gives an empty `String` or array.
- Success does not change `Err`.

| Failure | `Err` |
|---|---|
| A span outside the bytes | 9 |
| A negative count | 5 |
| Wrong UTF-8 | 13 |
| No memory | 7 |

These procedures do not replace or narrow `Len`, `CStr`, `Left` and the
other VB6 functions.

Joining and comparing text are ordinary routines of the same module
(`Concat`, `CompareBinary`). The compiler finds them by checked support
identities and keeps the order of evaluation and of failures itself.
`NativeText` emits a literal as counted bytes that are not changed, and
calls these routines. `Boolean` text is formatted by
`ByteText.TryAppendBoolean`, which the compiler's constant conversion uses
too.

How text becomes a number and a number text is recorded in
`tests/text-number/README.md`, `tests/number-text/README.md` and
`tests/conversion-functions/README.md`.

### Publishing text made by other code

- The public `Text.Publish` goes to the installed UBE procedure
  `TextPublication.Publish`.
- Storage access that checks the owner supplies the candidate's bytes and
  sizes. `Utf8` checks each scalar value.
- Only checked support code may call the raw `Text.Commit`.
- On failure the destination and the root of the construction are unchanged.

`compiler/tests/primitive-authority/check.ps1` passes the complete public
UBECore source package at O0/O2, with malformed and wrong-count input,
ownership, custom construction, copied or redeclared authority, installed
identity and negative controls. The binder's authority and the atomic
publication of the role map have their own O0/O2 gate,
`runtime/tests/managed-text/managed-roles-check.ps1`.

### Other points of the implementation

- `If` and `Do` conditions on a `String` use the ordinary conversion to
  `Boolean` (`NativeControl`). A `String` as an array index uses the ordinary
  conversion to `LongLong` (`NativeStorage`).
- Space for text temporaries in a frame is reused from statement to
  statement, so a long expression of `&` does not pass the frame limit.
- Frames are allocated in the entry block of a procedure. When a managed
  procedure is refused at entry (call depth), its roots are cleaned up
  explicitly.
- `CopyEmissionState` keeps the snapshots of the emission state in a small
  frame of its own.
- The metadata constant for the owner layout is named
  `@ube.managed.owner.root.layout`.

## Decisions

- **One collector for everything managed.** Text is its first user. Counting
  references alone is not the collector. Reason: objects and other managed
  graphs must be able to use the same collector later.
- **Algorithms in UBE.** No text algorithm is hidden in the compiler behind
  a familiar function name. Reason: the rule in `LANGUAGE-SURFACE.md` and
  `CLAUDE.md` that the compiler stays minimal.
- **No new dependency.** No external runtime, package or downloaded build
  tool was added.
- **Limits were not raised to make text fit.** At that time the frame of a
  source procedure was limited to 128 cells and the program heap to 64 MiB,
  and neither was enlarged. The limit for an emitted file was set to 32 MiB
  with exact overflow tests; it was replaced later by checked `LongLong`
  totals (`../bootstrap/tests/concurrent-compilation/README.md`).
- **No stack probe.** Small helper procedures in planning keep frames below
  the size that needs `__chkstk`.
- **Prepared layout reuses checked expression facts**, to save an
  allocation.

## Verification

Evidence directories are under `%TEMP%`.

Final compiler: `%TEMP%\ube compiler rebuild 2a484f43-e11e-4490-8436-686fe60cb92a\generation-2\UBE.exe`.
The seed is in `%TEMP%\ube native intrinsics f844bb77-293e-4c69-af9f-cdb03f67bbb6\build\UBE-Bootstrap.exe`.
Runtime asset at that time: 225602 bytes, byte sum 18378661.

### Text

`rtk proxy powershell -NoProfile -File runtime/tests/managed-text/text-check.ps1 -CompilerExe <final compiler>`
passed O0/O2 with its changed-result negative control in
`ube managed text 299a500f-fb4c-41fe-a5fa-3af04a7db266`. This includes Unicode,
values, conversions, failure ordering, 5000 allocations requiring collection,
retained-value quota exhaustion, unchanged failed destinations and recovery.
The same command with these switches also passed O0/O2 and negative controls:

| Switch | Assertions | Evidence suffix |
| --- | --- | --- |
| `-Simple` | Literal, ByVal, result handoff and comparison | `a6271c60-763d-4b23-be3e-6ea3562f19ec` |
| `-Conditions` | String If/Do conditions, array indexes and invalid conversions | `b972f7b8-435f-47ef-b9ae-bca740ce12b7` |
| `-Threads` | Retained old array payloads, simultaneous allocating workers, grouped ByRef conversions in both directions | `7144e855-6f8c-4e4e-833e-dfb92f84ce2b` |

### The collector under faults

`rtk proxy powershell -NoProfile -File runtime/tests/managed-text/fault-check.ps1 -ProgramIR <final emitted Collector.ll>`
passed O0/O2 and its negative control in `ube managed faults b1c128e1-3921-4bcd-972c-45f57ed80bbe`.
The same command with `-Rendezvous` passed in `afbc26b8-341c-4190-8c44-3db782e9baf4`,
and with `-Graph` in `51be44cd-6f31-44ea-9db7-3fd1c55f4914`.
The IR was emitted by the final compiler from the positive SimpleString client
and retained as `%TEMP%\ube managed text a6271c60-763d-4b23-be3e-6ea3562f19ec\Collector.ll`.

These gates run the real collector with test-only hooks for faults and
graphs: one retry, failed workspace or marking without a sweep, release
failure and recovery, `Err` of each thread, coordination of owner and
joiner, a cycle of 3000 records, whole numbers that are not roots, and an
empty state at the final disposal.

`Roadmap.md` notes that no script runs `fault-check.ps1` today, because it
needs an emitted program that no script gives it.

### The collector's algorithm alone

`rtk proxy powershell -NoProfile -File runtime/tests/managed-text/collector-check.ps1 -CompilerExe <30c8f236 second self-build UBE.exe>`
passed in `ube collector algorithm 80fbfd8d-4336-4e4d-9c25-13201e10ec4d`:
traversal, failure and recovery, and negative controls at O0/O2, including a
failed opportunistic collection, refusal of a wrong edge before the sweep,
and the retiring of the workspace before each owned snapshot is released
(removing that call makes a control fail, as it must). The gate runs the
production collector source against a deterministic test adapter. What it
checks is in `../runtime/tests/managed-text/COLLECTOR.md`.

### Library helpers

- `rtk proxy powershell -NoProfile -File std-lib/tests/invariant-numbers/check.ps1 -CompilerExe <30c8f236 second self-build UBE.exe>`
  passed 163 exact conversion cases at O0 and O2, including the changed expected
  numeric result negative control at both optimization levels. Evidence:
  `%TEMP%\ube invariant numbers 9182211a-4310-4404-87a5-196c380836ac`.
  It covers exact rounding, ranges, white space, outputs unchanged after a
  failure, and an `Err` that stays.
- `rtk proxy powershell -NoProfile -File bootstrap/tests/byte-text/check.ps1 -BootstrapExe <bafe0549 UBE-Bootstrap.exe> -CompilerExe <ube managed runtime compiler/UBE.exe>`
  passed at O0/O2 in `ube byte text 21f890b0-c1d9-4da2-8cee-a407822aa306`:
  16 integer vectors, exact Boolean bytes, sticky Err, unchanged failed output,
  bounds, changed Boolean inputs, the integer negative control, and the existing
  seven file-range cases with exact progress and balanced resource checks.
- `rtk proxy powershell -NoProfile -File bootstrap/tests/integer-operations/check.ps1 -CompilerExe <TEMP/ube text emitter compiler roots/UBE.exe>`
  passed the complete integer gate at O0/O2, with evaluation/new-failure,
  changed-input, exact IR recovery and all sixteen rejected-source preservation
  cases. Evidence: `ube integer operations 0b81fd8b-b692-4303-9050-82dbe731ac38`.
  That compiler was built with
  `rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe <bafe0549 UBE-Bootstrap.exe> -Destination <TEMP/ube text emitter compiler roots>`,
  which completed in 16645 ms against the captured source ledger and the
  reviewed 170926-byte runtime asset.

### Before the work

Before `String` existed, the compiler (the 30c8f236 second self-build)
refused `String` local and result declarations with exact E_LOAD 8/3/4, and
a literal expression with 8/3/11. A failed emission or build kept the hashes
of the earlier IR and EXE. The gate that recorded this,
`runtime/tests/managed-text/admission-check.ps1`, was removed on 2026-12-05
because the compiler now accepts `String`.

### Regression gates

The final self-builds took 19633/20167 ms and emitted identical 18,788,096-byte
LLVM; native images differed only in the COFF timestamp. The canonical common
CLI gate passed 1004 assertions (`d5054852-f940-4786-aa2d-c6f43fd1834e`), and
the renewed concurrent gate passed (`a97c54ed-1eb3-4731-b6c5-7cc61e5eb347`).

## Not covered by this work

Objects, events, finalizers, callbacks from foreign code and pinned storage,
forms, `Variant`, fixed-length `String`, `Like` and folding of Unicode text,
and the VB6 text functions (`Len`, `Left`, `Mid` and the rest). Records of
what was built later are named in `Roadmap.md`.
