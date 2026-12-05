# Concurrent compilation

This is the record of how the compiler compiles on several threads, how
`CallNew` is carried out, and what verified both. The work was finished on
2026-11-13 for Windows x64 with one or two workers.

The acceptance gate is
[ACCEPTANCE.md](ACCEPTANCE.md#final-compiler-concurrency-gate). The language
rules for threads are in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md), section 3.2, and
the rules for errors in section 3.4.

Words used here: a *request* is one compilation of one project. A *worker* is
a thread that does part of a request. The *seed* is the VB6-built bootstrap
compiler. *O0* and *O2* are the unoptimized and the optimized build. A
*descriptor* is the four cells that describe an array. Evidence directories
are under the user's temporary folder
(`C:\Users\Ubehage\AppData\Local\Temp`).

## Requirements

- Independent work inside one project with several modules runs at the same
  time on native threads.
- Independent requests run at the same time in one compiler process.
- A run with one worker and a run with several workers give the same output
  and the same diagnostics in the same order.
- Cancellation is cooperative: the work is asked to stop and stops itself.
- Work that fails releases what it owns and does not disturb another request.
- Speed is measured as well as correctness.

## What the compiler does

### Workers of one request

- `CompilationRequest.TryCompile` takes the number of workers, one or two.
  `CompilerCommand` selects two.
- `NativeCompilation` prepares the semantic and layout facts once for a
  request. Workers read those facts and do not change them.
- Each worker owns its numbering, its traversal buffers, its writer buffers
  and its staged output.
- The private entry `EmitRange` takes the rendering catalog `ByVal`. The
  ordinary copy of an array then gives each worker its own descriptor and
  bytes. Only this small catalog is copied, not the project facts. The
  coordinator keeps its own catalog for the header and the footer. A call
  with one worker and the replay after a quota failure use the same rule.
- For `CallNew`, the copy of the catalog is made before the worker is
  started, and the worker's capture keeps it until the worker's source code
  has ended. When a later copy fails, the caller's statement fails; workers
  already started must finish before the request's staged files are removed.
- The copies come from the program's shared allocator. There is no separate
  allowance for a request. The allocator checks real failures of the system
  and of representation; it has no fixed byte or block quota.
- Diagnostics go back to the coordinator, which writes them. Messages of two
  requests therefore cannot mix on the standard streams.
- Staged files are created exclusively. No unfinished project facts and no
  partial output are visible to another request.

### `CallNew`

- `CallNew` has the syntax and the parameter rules of `Call`. It accepts a
  `Sub` or a `Function`.
- It is a statement (`CallNew Entry(arguments)`) or a value
  (`WorkerId = CallNew Entry(arguments)`). The value is the thread's
  identity, a `LongLong`. It is not the result of the called `Function`;
  that result is discarded.
- `Call` and `CallNew` both allow the parentheses to be left out when the
  target takes no arguments.
- `ByVal` passes an independent value. `ByRef` passes a reference, and the
  storage it refers to is kept alive while the thread can use it. A pointer
  into the caller's stack is never passed without this.
- The parser makes a thread-start node of its own. Arguments are bound as for
  an ordinary call. The node has type `LongLong` also when the target is a
  `Function`.

### Which storage is kept alive (capture)

`NativeEscapes`, and its counterpart in the seed, work out from the checked
source which storage a thread can reach.

- A `ByRef` argument of `CallNew` and a grouped temporary start the analysis.
  It follows parameters back to the arguments of ordinary calls, also through
  recursion, and marks each item once.
- An aggregate (array or record) passed `ByVal` to a thread is always an
  independent snapshot that the thread owns. An ordinary `ByVal` aggregate
  parameter that itself escapes makes its caller's snapshot owned too.
- A `ByVal` scalar parameter owns its own promoted local storage.
- Global storage belongs to the program.
- The analysis stays within the existing node and symbol limits and the work
  budget of native planning. It publishes one complete array of facts at
  once.
- Only local storage that escapes is boxed (moved to separately kept
  storage). An escaping fixed local array gets a boxed descriptor and a
  separately kept payload with its original bounds. An array of the program
  may stay inline.
- A reference to one element keeps the payload it selects. The analysis also
  promotes the local or parameter the element belongs to.
- Hidden owner pointers go with escaping `ByRef` parameters and with `ByVal`
  aggregates.
- Boxes for grouped and aggregate arguments are allocated each time the call
  is evaluated.

Each `CallNew` in the source has its own worker entry, chosen when the
program is built.

1. All arguments are evaluated and converted before the worker is admitted.
2. The capture holds two cells for each argument: the value or address, and
   its kept owner.
3. A successful start hands the capture to the runtime. A failed start
   releases the captured references and the capture.
4. The entry calls the ordinary procedure, discards a `Function`'s result,
   releases the captures and reports its outcome.
5. The runtime releases the capture and stores the outcome. An old value in
   `Err` does not count as a failure.

There is no interface for a program to register a callback.

### When a worker ends with an error

Decision register entry B6 (2026-11-13). The procedure in the library is
`ThreadPrimitives.Wait(Id, Timeout)`, which returns a `Boolean`.

- A new error that leaves the worker's entry procedure ends the worker
  through its normal clean-up. The outcome and the error are kept with the
  worker's record. An old value in `Err` at a normal return is success.
- `Wait` returns `True` when the worker ended normally.
- When the worker ended with an error, `Wait` puts that error into `Err` of
  the waiting thread and the waiting statement fails by the ordinary rules of
  that thread (section 3.4). No value is assigned. Each wait, also a repeated
  one, sees the error anew. The worker never runs another thread's handler.
  The record keeps a failure bit of its own, so a failure with `Err.Number`
  0 is still a failure.
- A time-out, or a request to stop the waiting thread, returns `False` and
  does not change `Err`. A worker that sees the request to stop and returns
  normally has ended normally.
- The record for a worker is reserved before the worker is started and is
  kept as long as the program runs. A worker is refused before it starts when
  no record can be reserved. Native handles, stacks and capture storage are
  released without waiting for the record.
- There is no separate procedure to ask how a thread ended.
- A resource the program opened itself still needs to be closed by the
  program.

### What threads share in the runtime

A running program has one *program* part and one *thread* part for each
thread.

| Part | Holds |
|---|---|
| Thread | `Err`, call depth, a pointer to the program, a pointer to the thread's control data |
| Program | Module start-up and module storage, allocation accounting, the resource registry, worker admission and worker records |

- The root context holds the first thread part and the program part. Each
  thread started with `CallNew` has its own thread part that points to the
  same program. Module variables are therefore shared, and `Err` is not.
- Two independent root invocations have separate programs.
- Requests inside one program share its runtime resources. Their source
  facts, diagnostics and output ownership stay separate.
- The interface for allocating, starting and disposing a root context is
  unchanged.

Locks:

- The program's *storage lock* protects the allocator's bookkeeping and the
  writers of descriptors.
- A snapshot of a descriptor takes a *descriptor lock*, reads all four cells
  and retains the payload before it releases the lock.
- Clear and install take the storage lock first, then the descriptor lock.
  The final release of a boxed array uses the same order. No code that holds
  a descriptor lock takes the storage lock.
- A copy of a byte range holds the storage lock, which keeps out every
  replacement of a published descriptor, and reads and writes payload cells
  atomically.
- Collection uses the storage lock and atomic reference counts.
- These locks are released before a UBE call, a wait or the start of a child
  process.
- An ordinary read or write of a shared scalar or element is an atomic
  operation that cannot tear. An update in several steps (`x = x + 1`) is not
  atomic unless the source locks it.

Layout: program field 13 is `[65 x [8 x i64]]`: one leading region of 64
bytes of padding and 64 lock words 64 bytes apart. Mixed bits of the
descriptor's address choose index 1 to 64. Two descriptors with the same
index wait for each other, which is safe. This adds 520 cells to the
context. The size used by the seed and the compiler is
`861 + 2 * ModuleCount + ContextCells` cells today
(`src/NativeContext.bas`; it was 853 when this work was finished), and the whole allocation is
set to zero at start, locks and padding included. The array descriptor of
four cells, the allocation header of three cells, the quotas and the imports
did not change.

### The resource registry

The registry of open resources has an owner protocol for each slot
(`bootstrap/src/NativeFileRuntime.bas`, generated into
`compiler/llvm/windows-runtime.ll`):

- Reserve and acquire claim the slot's busy flag with compare-and-exchange
  and check the token again after the claim.
- Forget clears handle, allocation and token before it releases the claim.
- Opening a file publishes under the reserved claim. Closing holds the claim
  through the release of the handle. Looking up the final path acquires the
  owner too.
- Starting a process claims its own slot, and claims the owner of the log
  while it duplicates the log's handle. Wait, terminate and close use the
  same protocol.
- The claim of one owner may last through input or output of the operating
  system. No lock of the whole registry and no storage lock is held during
  that time. Other owners stay usable. Two uses of one owner at the same time
  give the Busy failure.

This was read in the source; no missing lock was found and nothing was
changed. The execution evidence is under "Verification".

### Same-output ownership

Decision register entry B13 (2026-11-28). The decision and its reason are in
[Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#concurrent-output-ownership).

The rule:

- A build that overlaps another build to the same physical output file is
  refused with an output-conflict diagnostic.
- The first admitted request owns the destination until its successful commit
  and clean-up, or until the clean-up of its failure or cancellation is
  complete. Cancellation does not release ownership while workers or the
  backend can still touch the candidate file.
- Different destinations stay independent.
- A refused request leaves the existing output file as it was.
- The destination is identified by its physical identity, with the existing
  normalization and alias checks, not by the spelling of the path.
- The checks made immediately before the commit, and the replacement of the
  whole file at once, stay in place.
- The rule cannot stop a program that does not follow the protocol.

What is built, for Windows:

- A request holds handles of `LeasePrimitives`. It reserves three things:
  the physical identity of the parent folder plus the file name, the file
  identity of an output that already exists, and the file identity of the
  staged file before the replacement. All three are held through clean-up.
- The identities of the parent and of the original output are checked again
  before publication. A destination that appeared or changed is a controlled
  conflict. The checks for an input that is also the output still run.
- The seed's driver uses the same key and the same naming of operating-system
  objects as the native runtime. The protocol is in
  `../std-lib/LEASE-CONTRACT.md`.
- Ownership is the existence of a global event object. It is not recursive
  and leaves no lock file. A close that fails keeps the handle and the token
  for another try. The end of the process releases the ownership.
- Access denied, a foreign object with the same name and a name that is
  occupied on purpose give a refusal, never a second owner.
- This coordinates one Windows machine. It does not coordinate two machines
  that write to the same network share.
- A host that uses the request interface must keep the resources of a failed
  request and call `CompilationRequest.TryCleanup` again. Dropping the
  resource record does not close its handles.

`bootstrap/tests/output-publication/lease-check.ps1` checks the reservation
functions apart from the command line, including two processes. Not checked:
another user or session, and writers that do not follow the protocol.

**Not finished:** the gate with several requests for one output at the same
time has not been run on the whole compiler. The cases are listed in
Architecture-Decisions.md. A test that accepts either of two competing
outputs as the winner is not enough. The results under "Verification" show
only that a published file is always complete.

## Decisions and their reasons

### Emit procedures in parallel first

Two O2 self-builds with test-only timing took 66.191 and 69.120 seconds:

| Phase | Seconds |
|---|---|
| Body emission | 33.390 / 35.594 |
| Declaration, expression, primitive and layout validation | 16.657 / 17.250 |
| Other loading and publication | 5.266 / 5.426 |
| Native backend | 5.141 / 5.110 |
| Scanning | 3.356 / 3.387 |
| Parsing | 1.862 / 1.906 |

Emission after planning is the largest part, so it was made parallel first.
Parallel parsing alone would address about 5.3 seconds. The timing ran from
a separate copy of the source and compiled the unchanged 44-module compiler;
both executables matched the self-build apart from the PE time stamp.
Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube phase measurement 68e0a00c-507f-44f7-b803-9dabc97d8de9`.

Facts about the source found then:

- `ProjectSyntax.TryAppendModule` scans and parses into private arrays
  before it checks for a duplicate module name and commits. The private part
  can run in parallel; the commit stays in the order of the project file.
- `ProjectLoader` checks containment and identity against the open file
  before the bytes become input for a worker. A worker must not read the
  path again.
- The semantic passes of `NativeLowering` each work out what they need from
  unchanging project input. Diagnostics are chosen in the order of the
  passes.
- Procedure emission follows planning and restarts numbering for each
  function. Chunks are joined in symbol order, and the work, byte and line
  totals are checked for the whole request.

### Split thread state from program state

One context that held `Err`, call depth, module storage, the allocator and
the resource slots could not be shared between threads without races. A
whole new context for each thread would have copied module variables and
start-up, which breaks the rule that threads share module variables. So the
context was split as described above.

### Make two workers faster than one

The first measurement showed two workers about 25% slower than one. Each row
below is one step; all outputs within a row were identical.

| Step | One worker (ms) | Two workers (ms) | Evidence |
|---|---|---|---|
| Baseline, trials 1,2,2,1 workers: 120003, 151002, 152755, 123077 | 121,540 mean | 151,878.5 mean | `ube concurrent compilation 38e1d451-c37a-4bfb-94d5-f36e273423a9`, output SHA-256 `E04E6F1E1E189089040F4AD22798C56ADF4400C8F6EEED9927D6C1272682EBF2` |
| Collection scans skipped when no last reference was released (trials 4022, 4735, 5059, 4005) | 4013.5 mean | 4897 mean, 22.01% slower | `ube concurrent compilation ff13c308-eb90-4949-a5b6-73be79b53f00`, SHA256 `4574D383A868F2466636E2AE44EE815DBDBBB13C534ED2C91ACB87342FE4E91C` |
| Storage lock that polls less (test only, 16 trials): rejected | 3941.62 original, 4135.92 candidate | 4750.49 original, 4995.67 candidate | `ube storage lock experiment 61e10156-2514-40ba-82e7-5d46f920f69b` |
| Descriptor locks in stripes (test only, 16 trials) | 3990.03 original, 4057.98 striped | 4776.79 original, 3955.08 striped | `ube storage lock experiment acae37a1-1ca1-4395-b946-51c372fa7a00` |
| `ByteText.TryAppendInteger` reads each power once (trials 3928, 4666, 4455, 3880) | 3904 mean | 4560.5 mean, 16.82% slower | `ube concurrent compilation c3c831ff-cfdf-44d0-97d7-ec1959bfc100` |
| That change with stripes (test only, 16 trials) | 3823.29 original | 3984.40 striped, 4.21% slower | `ube storage lock experiment 4e20985f-737c-42f4-9e90-9ba371c0f659` |
| Private catalog for each worker with stripes (test only, 16 trials) | 3821.21 original (3798.00–3848.68); 3909.82 striped | 3499.33 striped (3438.13–3555.84), 8.42% faster | `ube storage lock experiment d0c867f0-c730-4381-907a-bde46136113a` |

What the profile showed
([`../runtime/tests/storage-profile/README.md`](../runtime/tests/storage-profile/README.md)
keeps the results; its scripts were removed on 2026-12-05):

- One worker: 1,038,729,983 collection requests and scans, 41,364,845,732
  inspected blocks and 20,550 freed blocks. 1,038,712,049 scans reclaimed
  nothing. The largest scan visited 55 blocks. No failed compare-and-exchange
  on the storage lock.
- Two workers: 1,039,292,363 scans, 46,502,386,317 inspected blocks, 20,608
  frees, 1,039,274,388 scans without reclamation. Taking the collection lock
  had 24,080,905,232 failed compare-and-exchange attempts and 227,624,655
  contended acquisitions; taking a snapshot had 6,394,679,941 and 55,511,125.
- Per procedure: 64,154,642 snapshots in 624,036 calls of
  `ByteText.TryAppendInteger`
  (`ube snapshot procedures acbc72c4-005c-4996-afa0-1501f19cb6f9`).

What was adopted:

1. A flag that says a last reference was released. Without it no collection
   scan runs. Record: `../runtime/tests/pending-retirement/README.md`.
2. `ByteText.TryAppendInteger` carries the current negative power of ten in
   one scalar and reads each entry of its private table once for each digit.
   The algorithm, the bounds and the publication of the output are unchanged.
3. A private rendering catalog for each worker (see "Workers of one
   request").
4. Descriptor locks in 64 stripes that belong to the program (see "What
   threads share in the runtime"). The experiment used one table for the
   whole process; the adopted form has one table for each program.

The final measurement of the adopted whole is under "Verification".

### A repeated declaration must not undo a worker's resize

`NativeStorage.NeutralStorage` cleared a dynamic array's descriptor with the
synchronized runtime helper and then also wrote an empty descriptor directly,
even when it was told to release what was there. A repeated declaration of a
captured dynamic local could so overwrite a resize that a worker made in
between. Now the procedure returns after the clear for an existing array
without bounds. The first initialization is unchanged. Record, commands and
evidence: `../runtime/tests/array-declaration/README.md`.

### Keep procedures below the frame limit

`NativeExpressions.EmitCall` had an O0 frame of 4,664 bytes and needed the
helper `__chkstk`, which the runtime does not have. Its preparation of
arguments moved to a procedure of its own. No limit was raised and no helper
was substituted. A replay-state assignment that passed the 128-cell frame
bound moved to `PrepareReplay` for the same reason.

### Build helper

`bootstrap/tools/build-compiler.ps1` takes `-TimeoutMilliseconds` (default
180,000) and prints the time the compiler process took. This does not change
the time limits of the compiler or of the backend.

## Verification

The results are from 2026-11-13. A later run of the concurrency gate on newer
sources is recorded in `../bootstrap/tests/concurrent-compilation/README.md`,
which also holds the exact commands of the gate and of the timing.
`Roadmap.md` lists the gate as failing at present, for a reason that is not
diagnosed.

The seed used was
`ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe`.
At that time the runtime text was 152116 bytes, and the template catalog had
170 templates of 23487 bytes (checksum 1843860). Objects used only the 42
reviewed Kernel32 imports.

### Acceptance

| Requirement | Passing evidence |
| --- | --- |
| Overlapping independent project work and simultaneous requests; exact single/two-worker IR and diagnostics | `ube concurrent compilation 30afd7ad-b7cf-4153-a352-0b8b29e31988`; both independent source baselines, repeated varied schedules, request isolation |
| Dependency/publication ordering, cancellation, worker failure and recovery | Same full gate; cancellation after real emission, simultaneous successful request, new failure with Err zero, copy-helper fault, retained-close retry, quotas, whole-artifact competing publication, native backend failure/timeout followed by recovery |
| Useful parallelism measured separately | `ube concurrent compilation 39e257c4-0c53-40d9-885a-7938c4adb51d`; idle uninstrumented trials 1/2/2/1 workers: 3939/3581/3517/3915 ms; means 3927/3549 ms, 9.63% reduction, nonoverlapping observed ranges, four identical outputs |
| Current UBE lowering and runtime dependencies | `ube native lowering 9532c629-4090-47d5-b971-a58723286aa4`; actual O0/O2 language execution, capture faults, compiler objects/imports and 54 dynamic-storage groups; focused reset/resource and runtime gates recorded below and in runtime test READMEs |
| Successive self-builds from current repository sources | `ube compiler rebuild 18c217dd-d417-4e79-b96a-198202d3613a`; both self-builds built by this run, source/asset bytes match repository, exact LLVM and timestamp-normalized native comparisons |
| Same positive, negative and recovery corpus | `ube compiler conformance 1a6736b3-f0fe-4d98-b9ad-fea398b150e6`: bootstrap plus the second self-build, 860 assertions; `ube compiler conformance 5551e6e4-582c-4ab1-a356-0e64ebae1360`: first self-build, 446 assertions |

The concurrency gate (first two rows) checks:

- Overlapping actual emission ranges and same-process requests, exact
  independent one/two-worker IR baselines and an O2 staggered schedule.
- Complete ordered diagnostics, work-boundary and footer byte/line quota
  replay, and atomic competing publication.
- Cancellation after both selected workers have emitted real symbols,
  request-selective worker failure alongside successful work, and fresh
  completion failure with Err.Number zero.
- All-worker observation before retained-close failure, successful cleanup
  retry, and synthetic second-catalog-copy failure after the first worker
  starts (it returns `Err` 8 from the second copy; the earlier output is kept
  and a later request works).
- Concurrent native backends with independent executable exit oracles,
  exit-7 failure and a 30-second timeout alongside successful work, prior-output
  preservation, and a subsequent usable request in the same process.

### Timing

The workload is a fixed package of 51 modules (the compiler and a probe),
722143 bytes of source, on an AMD Ryzen 9 3950X 16-Core Processor (AMD64, 32
logical processors), with no other build or test running. It measures the
request from source to LLVM. It leaves out the native backend and the
building of the driver.

| Trial | Workers | Milliseconds |
| --- | ---: | ---: |
| 1 | 1 | 3939 |
| 2 | 2 | 3581 |
| 3 | 2 | 3517 |
| 4 | 1 | 3915 |

Two workers averaged 3549 ms against 3927 ms with one worker: 9.63% less
time. The ranges did not overlap. All four outputs have SHA-256
`8D4021512E2C1F4F4DAE9D0B560DA3358D1D8B158E5F484C52AACF5D69B81115`.
Evidence: `ube concurrent compilation 39e257c4-0c53-40d9-885a-7938c4adb51d`.
This holds for this workload and this machine. It is not a fixed gain for
other input or hardware.

### Self-build and conformance

From the repository root:

```powershell
$seed = 'C:\Users\Ubehage\AppData\Local\Temp\ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe'
$initial = 'C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler bootstrap final'
$rebuilt = 'C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild 18c217dd-d417-4e79-b96a-198202d3613a'
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe $seed -Destination $initial -TimeoutMilliseconds 360000
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "$initial\UBE.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-2\UBE.exe" -BootstrapExe $seed
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-1\UBE.exe" -BootstrapExe $seed -CompilerOnly
```

Every command exited zero. The build by the seed took 13515 ms; the two
self-builds took 15185 and 15977 ms. Both self-built compilers emitted
identical LLVM, SHA256
`429C45BB4C65652DACFA3BE178E840061E82E83C86D52CB24ECA135610866DBE`. The
executables differed only in the four-byte COFF time stamp at offset 128.
Conformance ran all seven families at O0/O2, with deterministic and
changed-input checks, malformed-input and identity guards, and backends that
are missing, return non-zero, give no output or time out, each followed by
recovery.

### Lowering and runtime gates

With the same seed:

| Command | Result | Evidence |
|---|---|---|
| `bootstrap/tests/native-lowering/check.ps1 -BootstrapExe <that executable>` | Exit 0: actual UBE O0/O2 language, system, path and process observations, capture-failure recovery, compiler objects restricted to reviewed imports, all 54 dynamic-storage groups | `ube native lowering 9532c629-4090-47d5-b971-a58723286aa4`; `ube worker faults 777bebee-5f99-4ad5-9255-2176e9834f05`; `ube dynamic storage 43525408-1323-468f-a94a-288471296401` |
| The same with `-ArrayDeclarationOnly` | O0/O2 values, cleanup and zero-allocation assertions pass | `ube array declaration 3be0c844-270d-4f8c-b25c-2b6a206153dd` (driver `ube native lowering c1064a8d-75e7-4603-af25-812eea178479`) |
| The same with `-ResourceConcurrencyOnly` | All four eight-worker schedules pass at O0/O2 | `ube resource concurrency eb01d4ca-4290-418a-a6d8-bfedacb0d113` (driver `ube native lowering b8b3c429-3d39-4c00-9b1a-2da94777ab5a`) |

With the seed
`ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe`
(after the collector change):

| Command | Result | Evidence |
|---|---|---|
| `rtk proxy powershell -NoProfile -File runtime/tests/callnew/check.ps1 -BootstrapExe <that executable>` | O0/O2: worker ownership and fresh failure, changed caller-return scalar rejection, all 11 capture-allocation sites failing both attempts, native startup failure, recovery after every fault, zero live allocations | `ube native workers eaee691e-1862-4953-b7b8-3ac0f203b83a`; `ube worker faults 56a774c7-04db-4a14-ab18-f17d48e7de21` |
| `bootstrap/tests/native-lowering/allocation-check.ps1 -BootstrapExe <that executable>` | All 70 allocation sites at O0/O2 | `ube lowering failures 0e2c3775-4d7d-4873-830d-4c15f4143cdb` |
| The same with `-CallNew` | All 97 sites | `ube lowering failures 66358234-312f-4152-bbfb-3e00d4e83708` |

Both allocation variants include malformed input, input and output failures,
depth limits, independent recovery and zero live allocations at disposal.

The source assertions of the `CallNew` gate cover: a `ByRef` argument that
outlives the creator's return and several calls, an indexed fixed-array field
of a record, `ByVal` snapshots of records and arrays, grouped temporaries
reused across rounds of a loop, discarded `Function` results, `Err.Clear`,
and repeated waits that each fail anew with captured `Err.Number` zero.

Analysis of which storage escapes:

- The expression-binding gate: 70 cases and 26,561 assertions passed at
  O0/O2, with its changed-expression control detected at assertion 759
  (`ube expression binding 792736cc-6fcf-44ac-9ec9-901f089729d9`).
- The seed's ownership probe passed against the same fixture
  (`ube host escapes 3d16e5e9-8f4f-4f37-a34b-89eccc796f82`).
- The shared allocation gate with `-Analysis Escape` passed 30
  allocation/depth checks after measuring six allocations, including failed
  publication, retained old facts, retry and zero live owners after disposal
  (`ube escape allocation d27a313a-b4b2-411b-ae3d-495f2094e6b2`). Its ordinary
  expression regression passed 48 checks
  (`ube expression allocation f13a2c5c-25a2-454c-8f15-4fabcbe2b58a`).

Native planning:
`rtk proxy powershell -NoProfile -File bootstrap/tests/native-planning/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native workers 6e56a4fa-607e-4158-bbb8-444bb4d39224\UBE-Bootstrap.exe"`
passed 21 cases and 10,067 assertions at each of O0/O2, plus exact frame-input
mutation rejection at assertion 423. The cases tell an escaping fixed payload
from ordinary inline frame storage, charge the hidden array owner and the
indexed pin, and charge a boxed record snapshot and its clean-up. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube native planning d67f092d-33c1-4768-9ce2-436db7f55481`.

Resource registry, run directly against the runtime:
`runtime/tests/resource-concurrency/check.ps1 -BootstrapExe <qualified-host>`
passed O0/O2
(`ube resource concurrency b0bd98d8-7b0c-43ab-b892-297f6579c03c`).

- Four schedules, each in a fresh context, each with eight real `CallNew`
  workers, a barrier of eight open files, conditional yields, 128 files that
  are created, written, reopened, read and deleted, and 256 tokens that are
  positive and all different.
- Exact bytes, lengths, transfer counts, status values and cleared tokens.
- A slot held on purpose makes a worker's write with the same token return
  False, Failure 13 and `Err` 5 with nothing transferred.
- After the workers are done, disposal refuses while the owner is live. After
  the source's clean-up, disposal succeeds with an empty registry and zero
  native allocations.

Package sources:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passed 275 source-packaging assertions, including refusal of a junction
ancestor with the redirected target and sentinel unchanged. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube self-host sources 81fe7066-ac21-46d8-acf2-4b849178ee20`.

The byte-text, LLVM-format and LLVM-writing gates passed at O0/O2 with their
negative controls after the change to `ByteText.TryAppendInteger`.

The O0 and O2 objects of the compiler's LLVM were checked with
`llvm-nm --undefined-only`: exactly the 42 imports in
`compiler/llvm/kernel32.def`, and no other helper.

## What this does not show

- No race detector was run. Clang 23.1.3 rejects
  `--target=x86_64-pc-windows-msvc -fsanitize=thread -### -x c -c NUL`.
  A reading of the locks and tests with real threads on chosen schedules do
  not prove that no race exists.
- The number of workers is one or two. It does not follow the hardware.
- Not covered: updates of shared values in several steps, callbacks from
  foreign code, events and user-interface dispatch, disposal of a context
  while threads still use it, the full library for coordination between
  threads, other targets than Windows x64, objects and `Optional` arguments
  in `CallNew`, and a `Function` that returns an aggregate.
