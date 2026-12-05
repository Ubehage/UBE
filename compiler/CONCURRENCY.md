# Concurrent compiler implementation assessment

Status: integrated source CallNew/runtime qualification, actual UBE lowering,
concurrent compiler correctness and useful parallelism measurements have passed
their scoped gates. Successive self-build comparison and final common
conformance have passed. See the final qualification below and Progress.md.
The governing gate is [ACCEPTANCE.md](ACCEPTANCE.md#final-compiler-concurrency-gate).
The owner's 2026-11-28 same-output conflict-refusal decision below adds an
unqualified publication requirement. Earlier competing-publication results prove
atomic complete output only, not conformance to that new ownership rule.

## Established requirements

Independent work inside one multi-module project must overlap on native
threads. Independent requests must also overlap in one compiler process.
Single-worker and multi-worker runs must agree on artifacts and ordered
diagnostics. Cancellation is cooperative; failed work must release its owners
without contaminating another request. Performance measurements accompany
correctness and overlap evidence.

Owner clarification, 2026-11-13: `CallNew` uses the same procedure-call syntax
and parameter semantics as `Call`, and accepts Subs and Functions. Both
`CallNew EntrySub(params)` and `WorkerId = CallNew EntrySub(params)` are valid;
the expression supplies a LongLong thread ID, not the called Function's return
value. ByVal retains ordinary independent value semantics and ByRef retains
ordinary reference semantics. Thread capture must keep referenced storage alive;
passing a caller stack pointer without lifetime protection is not admissible.
The grammar and both frontends now follow this decision. Explicit Call and
CallNew both allow omitted parentheses for a zero-argument target. A distinct
thread-start node retains ordinary argument binding and has LongLong result
type even when its target is a Function.

Shared ordinary module visibility, per-thread Err, cooperative stop, stable
thread identity and the approved waiting failure behavior remain required.
The bounded source worker gate below qualifies only its stated cases. A
compiler-specific callback-ID mechanism or separate compiler processes would
not establish the required source facilities.

## Measured source boundaries

- ProjectSyntax.TryAppendModule scans and parses into private candidate arrays
  before it checks duplicate module names, rebases and commits retained arenas.
  Candidate construction can execute independently; commit remains in manifest
  order. Refactor the existing implementation rather than duplicate it.
- ProjectLoader must continue validating containment and identity against the
  same open file owner before bytes become worker inputs. An unchecked worker
  reread of a pathname would weaken that guarantee.
- NativeLowering's public semantic passes independently rederive prerequisites.
  They can use immutable project inputs and separate scratch, with diagnostics
  selected in existing pass order. Their additional live memory must be measured.
- Procedure emission follows planning and resets numbering per function.
  Independent chunks could be combined in symbol order, while enforcing byte,
  line and work quotas for the whole request.

Two O2 diagnostic self-builds measured 66.191 and 69.120 seconds. Body emission
took 33.390/35.594 seconds, scanning 3.356/3.387, parsing 1.862/1.906, other
loading/publication 5.266/5.426, and native backend 5.141/5.110. Declaration,
expression, primitive and layout validation together took 16.657/17.250 seconds.
Therefore independent emission after immutable planning is the first measured
parallelization target. Parser-only parallelism would address about 5.3 seconds.

These are sequential measurements, not speedup claims. Test-only instrumentation
ran from an isolated source copy and compiled the unchanged 44-module compiler.
Both output executables matched the qualified self-build after only PE timestamp
normalization. Evidence, measurement scripts and results:
`C:\Users\Ubehage\AppData\Local\Temp\ube phase measurement 68e0a00c-507f-44f7-b803-9dabc97d8de9`.

### Emission worker ownership

`NativeCompilation` prepares authoritative semantic and layout facts once per
request. Workers borrow those immutable facts and own separate numbering,
traversal buffers, writer buffers and staged chunks. The private `EmitRange`
entry accepts the validated rendering catalog ByVal, using ordinary array
snapshot semantics to give each renderer its own descriptor and backing bytes.
This copies the small rendering asset, not project facts. The coordinator keeps
its original catalog for the header and footer. Single-worker calls and quota
replay use the same ordinary ByVal rule.

For CallNew, the catalog snapshot is prepared before worker publication and
retained by the typed capture until source execution ends. A failure preparing
a later snapshot enters the caller's failure path; previously started workers
must still finish before request-owned stages can be discarded. The additional
copies use the existing shared program allocator and introduce no separate
request allowance. The allocator now checks representation and actual system
resource failures instead of imposing a fixed byte or block quota.

The complete coordinator gate passed in
`ube concurrent compilation 95205396-5aaf-4636-b717-0b1298181b0b`. Its added O0/O2
cases return a synthetic new failure with Err 8 from the second catalog copy-helper
call only after the first source worker enters. They assert completion/cleanup,
preservation of prior output and a usable subsequent request. This qualifies
copy-call failure handling, not the allocator's internal retry mechanism;
allocator fault qualification is separate.

The private-catalog and descriptor-stripe combination subsequently passed a
16-trial test-only experiment with identical outputs. Two striped workers
averaged 3499.33 ms versus 3821.21 ms for one worker with the original runtime;
the observed ranges did not overlap. Evidence is
`ube storage lock experiment d0c867f0-c730-4381-907a-bde46136113a`. The per-program
stripe state is now integrated. The final integrated correctness and idle timing
reruns described below qualify this combination; the earlier experimental
result alone was not sufficient for acceptance.

## Runtime and publication dependencies

The sequential context originally combined Err, call depth, module initialization,
module storage, allocator ownership and resource slots. Sharing it between
native threads would race. Giving each CallNew thread a fresh entire context
would instead duplicate module globals and initialization, violating the
approved visibility contract. Thread-local execution state and shared program
state therefore require distinct ownership; that partition is now implemented.

Array descriptors and block reference counts originally required exclusive
context ownership. The original atomic resource-slot busy flag did not protect
the allocator, Err or concurrent descriptor replacement. Both capture and
shared-storage access require explicit safety and failure tests; raw descriptor
or owner-token handoff is not a substitute.

Compiler work remains request-owned. Diagnostics should be returned to a
coordinator before rendering, so concurrent standard-stream writes cannot mix
messages. Private stages already use exclusive creation; competing publication
must follow the owner-approved conflict-refusal rule below. No unfinished
project facts or partial output may become visible to another request.

### Same-output ownership — owner approved 2026-11-28

An overlapping build targeting the same resolved physical output is rejected with
an actionable output-conflict diagnostic. The first admitted request owns that
destination until successful commit and cleanup, or completed failure/cancellation
cleanup. Cancellation does not release ownership while its workers or backend can
still touch the candidate. Different output destinations remain independently
usable. Failed competing requests preserve the existing public artifact.

Ownership uses physical destination identity and existing normalization/alias
protection, not the caller's spelling alone. Qualify same-process requests and
separate cooperating compiler processes; release native ownership on process exit
without persistent stale locks. Existing immediate-before-commit alias checks and
atomic complete replacement remain required. This is not a guarantee against
arbitrary external writers that ignore the protocol.

The Windows implementation uses request-owned `LeasePrimitives` handles. It
reserves the physical parent identity plus destination leaf, an existing output's
file identity, and the staged file identity before replacement. All three remain
held through cleanup. The parent and original output identities are rechecked
before publication; a newly appearing or changed destination is a controlled
conflict. Existing input-alias checks still run independently.

The bootstrap driver uses the same key serialization and OS naming algorithm as
the native runtime. The fixed protocol and its conservative case/collision policy
are specified in `../std-lib/LEASE-CONTRACT.md`. Global event-object existence
provides nonrecursive ownership without persistent lockfiles; failed close keeps
the handle/token for retry, and process teardown releases OS ownership. Access
denial, foreign named-object collisions and deliberate name occupation produce
refusal, never a second owner. This coordinates one Windows machine; it does not
coordinate different hosts writing the same network share.

`bootstrap/tests/output-publication/lease-check.ps1` exercises the reservation
functions separately from command rendering, including mixed-process admission.
These gates do not establish different-user/session behavior or protection from
noncooperating external writers. A host must preserve failed request resources
and call `CompilationRequest.TryCleanup` again; dropping the resource record
does not close its retained handles.

Tests must assert deterministic conflict refusal when the first request is held
before commit, including supported path aliases; independent-output success;
failure/cancellation and failed-cleanup retry; abrupt process exit; and a fresh
successful request after release. A test accepting either competing artifact as
the winner is insufficient. Implementation and these new assertions remain pending.
The concrete decision and alternatives are recorded in
[Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#concurrent-output-ownership).

### Approved runtime ownership change

Keep the existing root context allocation/init/dispose interface. Introduce a
small execution-thread header containing Err, call depth, program pointer and
thread-control pointer. A root context embeds that header and the program's
shared storage; each child thread has its own header pointing at the same
program. Independent root invocations have separate programs. Simultaneous
compiler requests within one program share its runtime resources while retaining
separate source facts, diagnostics and publication ownership.

The shared program owns module initialization/storage, allocation accounting,
resource registry, worker admission and completion records. Its storage lock
protects allocator bookkeeping and descriptor writers. Descriptor snapshots
instead take one program-owned descriptor lock, read all four descriptor cells
and retain the payload before releasing that lock. Clear and install take the
storage lock first, then the descriptor lock; final boxed-array release follows
the same order. No descriptor-lock path takes the storage lock. Byte-range copy
still holds the storage lock, excluding all published descriptor replacement,
and reads/writes payload cells atomically. Collection uses the storage lock and
atomic reference counts. Release these locks before a UBE call, wait or
child-process invocation. Existing original-storage alias semantics remain
protected by retaining storage before releasing the descriptor lock. Ordinary
shared scalar/element accesses require non-tearing atomic operations; volatile
alone does not prevent LLVM data-race undefined behavior. Compound source
updates remain non-atomic unless explicitly synchronized.

Program field 13 contains `[65 x [8 x i64]]`: one leading 64-byte padding region
and 64 lock words spaced 64 bytes apart. Mixed descriptor-address bits choose
indices 1 through 64. Colliding descriptors serialize safely; lock addresses
remain scoped to their owning program. This adds 520 cells to the context;
host and UBE sizing use `853 + 2 * ModuleCount + ContextCells` cells, and context
initialization zeros the entire allocation, including locks and padding.
The four-cell array descriptor, three-cell allocation header, quotas and imports
are unchanged. Canonical integration has runtime text of 152116 bytes and 170
templates totaling 23487 bytes (sum 1843860). Read-only review confirms the
implemented lock order and layout; refreshed context, contention, ownership and
compiler gates provide execution evidence separately.

The owner explicitly approved this necessary runtime ownership change on
2026-11-13 after the distinction between per-thread errors/call state and shared
program memory was explained. The partition, shared storage locking, owner
references and native lifecycle code are implemented. Qualification must still
be reported by the exact gates exercised; the assessment and phase measurements
do not qualify concurrent compiler execution.

### Source capture implementation and evidence

`NativeEscapes` and its host counterpart derive ownership from checked source
facts. Direct asynchronous ByRef aliases and grouped temporaries seed a bounded
reverse parameter-to-actual graph. A mark-once worklist propagates ownership
through ordinary calls, including recursive chains. ByVal aggregate thread
arguments always own independent snapshots; an ordinary aggregate ByVal parameter
that itself escapes also propagates ownership to its caller's snapshot. Scalar
ByVal parameters own their own promoted local storage. Global storage remains
program-owned. The analyzer uses existing node/symbol limits and the native
planning work budget, and publishes one complete fact array atomically.

Only escaping local storage is boxed. An escaping fixed local array uses a
boxed descriptor and a separately retained payload with its original bounds.
An indexed alias retains the selected payload; analysis also promotes its
underlying local/parameter path so inline fixed storage cannot escape. Hidden
owner pointers accompany escaping ByRef and aggregate ByVal parameters. Grouped
and aggregate argument boxes are allocated per evaluation, including repeated
execution of the same call site.

Each CallNew site has a statically selected worker thunk. Its capture contains
two cells per actual argument: the value/address and its retained owner. All
ordinary argument evaluation and conversion finishes before worker admission.
Successful start transfers the capsule to the runtime; failed start releases
its captured references and capsule. The thunk invokes the ordinary procedure,
discards a Function's own result, releases typed captures, and reports its fresh
outcome. The runtime releases the capsule and stores completion independently
of stale Err. No source callback registration API is introduced.

The host command
`rtk proxy powershell -NoProfile -File runtime/tests/callnew/check.ps1`
passed at O0/O2 using the freshly built host retained in
`ube native workers 6e56a4fa-607e-4158-bbb8-444bb4d39224`. Its source assertions
cover creator-return/multiple-call ByRef lifetime, an indexed fixed-array record
field, ByVal record/array snapshots, grouped temporary reuse across iterations,
discarded Function results, trusted Err.Clear, and repeated fresh failed waits
with captured Err.Number zero. This was an earlier host-only recording. The
integrated actual-UBE lowering gate subsequently passed at O0/O2 in
`ube native lowering 9532c629-4090-47d5-b971-a58723286aa4`, including capture-failure
recovery (`ube worker faults 777bebee-5f99-4ad5-9255-2176e9834f05`).

Static ownership qualification uses the expression-binding gate: 70 cases and
26,561 assertions passed at O0/O2, with its changed-expression control detected
at assertion 759 (`ube expression binding
792736cc-6fcf-44ac-9ec9-901f089729d9`). The host ownership probe passed against
the same fixture (`ube host escapes 3d16e5e9-8f4f-4f37-a34b-89eccc796f82`).
The shared allocation gate with `-Analysis Escape` passed 30 allocation/depth
checks after measuring six allocations, including failed publication, retained
old facts, retry and zero live owners after disposal (`ube escape allocation
d27a313a-b4b2-411b-ae3d-495f2094e6b2`). Its ordinary expression regression passed
48 checks (`ube expression allocation f13a2c5c-25a2-454c-8f15-4fabcbe2b58a`).

These results do not establish concurrent compiler requests, parallel emission,
schedule-independent compiler artifacts or performance gains. The ordinary
admitted datatype/call profile still applies; this work does not claim arbitrary
objects, optional arguments or aggregate Function results. The low-level source
library currently exposes `ThreadPrimitives.Wait` with an explicit timeout;
the complete public convenience interface requires its own qualification.

## Resource registry review and contention qualification

The shared resource registry already has a per-slot ownership protocol in
`bootstrap/src/NativeFileRuntime.bas`: reserve (line 108) and acquire (line 171)
claim the busy flag with compare/exchange and recheck the token after claiming.
The generated `compiler/llvm/windows-runtime.ll` implements these at lines 623
and 680. Forget (line 715) clears handle, allocation and token before releasing
the claim. File open publishes under the reserved claim (lines 847–964); close
holds it through handle release (lines 1134–1158). Final-path lookup also acquires
the owner (line 1586). Process start claims its own slot and claims the log owner
while duplicating its handle (lines 2675–2691); wait/terminate/close use the same
acquisition protocol. These are reviewed source locations, not execution proof.
No missing registry synchronization was found and no production patch was made.
The per-owner claim may span OS I/O; no shared registry or storage lock spans that
wait. Independent owners remain usable while concurrent use of one owner returns
the already specified Busy failure.

`runtime/tests/resource-concurrency/check.ps1 -BootstrapExe <qualified-host>`
passed O0/O2 (`ube resource concurrency
b0bd98d8-7b0c-43ab-b892-297f6579c03c`). Four fresh-context schedules each run eight
real source CallNew workers, with an eight-open barrier, conditional yields,
128 created/written/reopened/read/deleted files and 256 pairwise-distinct positive
tokens. Exact byte, length, transfer-count, status and cleared-token assertions
pass. A separate deliberately held slot makes a source worker's same-token write
return False/Failure 13/Err 5 with zero transfer. After worker drain, disposal
refuses the live owner; source cleanup then permits disposal with an empty
registry and zero native allocations. The same source corpus subsequently
passed through actual UBE lowering at O0/O2 via the native-lowering gate's
`-ResourceConcurrencyOnly` bridge: compiler-driver evidence
`ube native lowering 069314ae-ecd7-4a35-81ba-bdee112d0b18` and complete resource evidence
`ube resource concurrency a4ade310-e47f-4349-9062-dcbb496fd69b` under the system
temporary directory. These are bounded reviewed schedules. Process-owner
contention and full concurrent compiler execution were separate obligations;
the final integrated coordinator qualification below covers their stated cases.

After the pending-retirement context/drop update, the actual UBE bridge passed
again with bootstrap `ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e/build/UBE-Bootstrap.exe`:
`bootstrap/tests/native-lowering/check.ps1 -BootstrapExe <that executable> -ResourceConcurrencyOnly`.
O0/O2 each passed all four eight-worker schedules, 128 files and 256 unique
tokens per schedule, exact bytes, same-owner Busy, empty registry and zero
allocations after disposal. Driver evidence is
`ube native lowering 4d0448ef-3621-4c30-8c38-e16f43eff5ca`; resource evidence is
`ube resource concurrency de301f68-b1b8-4661-82a5-be42b3b2344d`.

## Approved worker completion failure

Owner clarification, 2026-11-13: an error ending the entry procedure allows the
worker to end normally; the statement of a caller waiting for its result fails.

- A new failure escaping the worker's entry procedure ends that worker through its
  normal lifetime cleanup. Preserve the fresh outcome and error information
  in completion metadata. A stale Err on normal return remains success.
- ThreadWait returns True for normal completion. Observing failed completion
  instead publishes the captured error on the waiting thread and makes the
  waiting statement fail, following that waiter's ordinary statement/handler rules. No
  usable return value is assigned. Each waiter, including a repeated wait,
  observes a fresh failure independently; the worker never executes another
  thread's handler. Preserve an explicit failure bit even when Err.Number is 0.
- Timeout or cooperative interruption returns normal False without modifying Err.
  A worker that observes cancellation and returns normally completes normally.
- Reserve bounded completion metadata before exposing a new worker and retain
  its outcome for that ID's program lifetime. Refuse creation before starting
  if the documented quota cannot admit another record. Release native handles,
  stacks and transient capture storage independently of retained metadata.

No separate ThreadCompletion query is introduced. Explicit user resources
still need explicit cleanup; compiler-owned locals follow normal cleanup.
Foreign callbacks, event/UI dispatch and other lifecycle boundaries remain
separate decisions.

## Acceptance and publication

### Performance baseline before collector optimization

The uninstrumented O2 source-to-LLVM request benchmark ran the same immutable
51-module compiler-plus-probe package (722,143 source bytes) in the order
1, 2, 2, 1 workers, while other agent build/test jobs were idle. This measures
the complete compilation request through the UBE-written routines; it excludes
the native backend and construction of the benchmark driver. Machine identity:
AMD Ryzen 9 3950X 16-Core Processor, AMD64, 32 logical processors. The sandbox
did not permit the CIM physical-core query.

| Trial | Workers | Milliseconds |
| --- | ---: | ---: |
| 1 | 1 | 120003 |
| 2 | 2 | 151002 |
| 3 | 2 | 152755 |
| 4 | 1 | 123077 |

All four outputs have SHA-256
`E04E6F1E1E189089040F4AD22798C56ADF4400C8F6EEED9927D6C1272682EBF2`.
The two-worker mean was 151,878.5 ms versus 121,540 ms for one worker, about
25% slower. This historical baseline did not establish useful parallelism;
overlap/correctness observations alone were insufficient.
Raw measurements, executable hashes and hardware metadata are retained in `ube concurrent compilation
38e1d451-c37a-4bfb-94d5-f36e273423a9` under the system temporary directory.

The subsequent [runtime profile](../runtime/tests/storage-profile/README.md)
recorded over one billion collection scans per request. Almost all reclaimed
nothing; two-worker collection lock acquisition recorded over 24 billion failed
CAS attempts. The implemented pending-retirement flag skips scans when no final
reference has been released. Its [focused regression gate](../runtime/tests/pending-retirement/README.md)
checks scan ordering, failed-release retry, forced allocation scans and context
reuse, including a deliberately incorrect clear-at-end negative control.
The subsequent idle comparison reused the original checked source ledger:
one-worker trials took 4022 and 4005 ms, and two-worker trials took 4735 and
5059 ms. That two-worker mean was still 22.01% slower (4897 versus 4013.5 ms).
All outputs matched SHA256
`4574D383A868F2466636E2AE44EE815DBDBBB13C534ED2C91ACB87342FE4E91C`.
Evidence is `ube concurrent compilation ff13c308-eb90-4949-a5b6-73be79b53f00`.
That absolute improvement did not establish useful parallelism. The later
private rendering catalogs, scalar formatting cache and per-program descriptor
stripes were qualified separately before the final integrated measurements.

### Final integrated qualification

The complete coordinator correctness command passed with exit zero in
`ube concurrent compilation 30afd7ad-b7cf-4153-a352-0b8b29e31988`, using the
compatible bootstrap
`ube native context 5b726a73-2fe7-48a4-865b-887e684959b6/build/UBE-Bootstrap.exe`.
The [gate command and source mapping](../bootstrap/tests/concurrent-compilation/README.md)
record the exact invocation and retained evidence. Assertions cover:

- Overlapping actual emission ranges and same-process requests, exact
  independent one/two-worker IR baselines and an O2 staggered schedule.
- Complete ordered diagnostics, work-boundary and footer byte/line quota
  replay, and atomic competing publication.
- Cancellation after both selected workers have emitted real symbols,
  request-selective worker failure alongside successful work, and fresh
  completion failure with Err.Number zero.
- All-worker observation before retained-close failure, successful cleanup
  retry, and synthetic second-catalog-copy failure after the first worker starts.
- Concurrent native backends with independent executable exit oracles,
  exit-7 failure and a 30-second timeout alongside successful work, prior-output
  preservation, and a subsequent usable request in the same process.

The final idle timing reran the same checked 51-module, 722143-byte frozen
workload on the same machine, with scheduling observers disabled. The exact
command is recorded in the linked gate README. Evidence is
`ube concurrent compilation 39e257c4-0c53-40d9-885a-7938c4adb51d`.

| Trial | Workers | Milliseconds |
| --- | ---: | ---: |
| 1 | 1 | 3939 |
| 2 | 2 | 3581 |
| 3 | 2 | 3517 |
| 4 | 1 | 3915 |

Two workers averaged 3549 ms versus 3927 ms with one worker: 9.63% less elapsed
time. The observed ranges did not overlap. All four output SHA-256 values were
`8D4021512E2C1F4F4DAE9D0B560DA3358D1D8B158E5F484C52AACF5D69B81115`.
The evidence retains raw times, the validated source ledger, hardware identity
and driver/runtime hashes. This establishes useful parallelism for the tested
workload and machine, not a fixed speedup for other inputs or hardware. It
measures source-to-LLVM requests and excludes driver construction and native
backend execution. Worker counts are explicitly bounded to one or two, and
simultaneous requests share the existing program allocator and system resources.

The scoped synchronization review and contention/fault assertions complement
these measurements; neither stress schedules nor overlap alone prove absence
of all races. No race-detector result is claimed. Final successive self-build
comparison and common conformance have passed; exact commands and final
artifacts are recorded in Progress.md.

Qualify the admitted thread/capture/storage dependencies at O0/O2, with exact
fault, ownership, visibility and recovery assertions. Then exercise the real
compiler with single/multiple workers, repeated varied schedules, concurrent
requests, dependency and output contention, cancellation and worker failure.
Record overlap and phase/performance evidence without promising a fixed speedup.
Re-run self-hosting and common conformance after production changes.

Only after those gates pass, update the root README and completion checkboxes,
then commit and push to GitHub main under the owner's current authorization.

## Records moved from compiler/Progress.md on 2026-11-30

These sections were moved here unchanged when `Progress.md` was reduced to the
active task.

### Completed qualification: concurrent compilation — 2026-11-13

The final Windows x64 one/two-worker implementation passes the concurrency
gate, successive self-build comparison and common conformance. The next existing roadmap
area is complete language and product support; no additional language feature
or architecture is selected by this handoff.

#### Final acceptance evidence

All artifact directories below are under `C:\Users\Ubehage\AppData\Local\Temp`.
The final bootstrap is `ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe`.
Production runtime parity is 152116 bytes; 170 templates occupy 23487 bytes
(checksum 1843860); objects use only the 42 reviewed Kernel32 imports.

| Requirement | Passing evidence |
| --- | --- |
| Overlapping independent project work and simultaneous requests; exact single/two-worker IR and diagnostics | `ube concurrent compilation 30afd7ad-b7cf-4153-a352-0b8b29e31988`; both independent source baselines, repeated varied schedules, request isolation |
| Dependency/publication ordering, cancellation, worker failure and recovery | Same full gate; cancellation after real emission, simultaneous successful request, new failure with Err zero, copy-helper fault, retained-close retry, quotas, whole-artifact competing publication, native backend failure/timeout followed by recovery |
| Useful parallelism measured separately | `ube concurrent compilation 39e257c4-0c53-40d9-885a-7938c4adb51d`; idle uninstrumented trials 1/2/2/1 workers: 3939/3581/3517/3915 ms; means 3927/3549 ms, 9.63% reduction, nonoverlapping observed ranges, four identical outputs |
| Current UBE lowering and runtime dependencies | `ube native lowering 9532c629-4090-47d5-b971-a58723286aa4`; actual O0/O2 language execution, capture faults, compiler objects/imports and 54 dynamic-storage groups; focused reset/resource and runtime gates recorded below and in runtime test READMEs |
| Successive self-builds from current repository sources | `ube compiler rebuild 18c217dd-d417-4e79-b96a-198202d3613a`; both self-builds built by this run, source/asset bytes match repository, exact LLVM and timestamp-normalized native comparisons |
| Same positive, negative and recovery corpus | `ube compiler conformance 1a6736b3-f0fe-4d98-b9ad-fea398b150e6`: bootstrap plus the second self-build, 860 assertions; `ube compiler conformance 5551e6e4-582c-4ab1-a356-0e64ebae1360`: first self-build, 446 assertions |

The measurement uses the checked frozen 51-module/722143-byte package on an
AMD Ryzen 9 3950X (32 logical processors). It includes source-to-LLVM request
work, excluding driver construction and the native backend. Output SHA256:
`8D4021512E2C1F4F4DAE9D0B560DA3358D1D8B158E5F484C52AACF5D69B81115`.
Exact measurement/correctness commands and raw-evidence locations are in
`../bootstrap/tests/concurrent-compilation/README.md`.

Final self-build and conformance commands (from the repository root):

```powershell
$seed = 'C:\Users\Ubehage\AppData\Local\Temp\ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe'
$initial = 'C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler bootstrap final'
$rebuilt = 'C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild 18c217dd-d417-4e79-b96a-198202d3613a'
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe $seed -Destination $initial -TimeoutMilliseconds 360000
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "$initial\UBE.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-2\UBE.exe" -BootstrapExe $seed
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-1\UBE.exe" -BootstrapExe $seed -CompilerOnly
```

Every command exited zero. Host build: 13515 ms; successive self-builds:
15185 and 15977 ms. These are observed whole compiler-process times, not an
idle performance comparison. Both self-built compilers emitted exact LLVM
SHA256 `429C45BB4C65652DACFA3BE178E840061E82E83C86D52CB24ECA135610866DBE`.
Native images differed only in the four-byte COFF timestamp at offset 128;
normalizing that field alone yielded exact bytes. Conformance executed all
seven families at O0/O2, deterministic/changed-input checks, malformed/identity
guards and missing/nonzero/no-output/timeout backend preservation and recovery.

Independent final reviews covered request-private facts, immutable publication,
per-thread error/call state, heap/reference ownership, descriptor lock ordering,
resource claims, worker completion/handle ownership and backend boundaries.
Clang 23.1.3 rejects `--target=x86_64-pc-windows-msvc -fsanitize=thread -### -x c -c NUL`;
no race-detector execution is claimed. Reviewed synchronization plus bounded
real-thread tests do not establish absence of every possible race. Compound
shared updates, foreign callbacks, arbitrary concurrent context destruction,
the full coordination library and additional targets remain outside this gate.

### Historical concurrent-compilation checkpoints

The following records preserve intermediate findings and failed experiments.
Their pending-status statements describe those earlier checkpoints; the final
acceptance table above supersedes them.

Current integrated runtime identity: 152116 bytes, template catalog 170 entries /
23487 bytes / checksum 1843860. The fresh bootstrap is
`C:\Users\Ubehage\AppData\Local\Temp\ube native context 5b726a73-2fe7-48a4-865b-887e684959b6\build\UBE-Bootstrap.exe`.
Using `bootstrap/tests/native-lowering/check.ps1 -BootstrapExe <that executable>`,
the complete gate passed with exit 0 in
`ube native lowering 9532c629-4090-47d5-b971-a58723286aa4`: actual UBE O0/O2
language/system/path/process observations, capture-failure recovery, compiler
objects restricted to reviewed imports, and all 54 dynamic-storage groups.
Its worker-fault and dynamic-storage evidence are
`ube worker faults 777bebee-5f99-4ad5-9255-2176e9834f05` and
`ube dynamic storage 43525408-1323-468f-a94a-288471296401`.
The same command with `-ArrayDeclarationOnly` passed O0/O2 values, cleanup and
zero-allocation assertions in `ube array declaration 3be0c844-270d-4f8c-b25c-2b6a206153dd`
(driver `ube native lowering c1064a8d-75e7-4603-af25-812eea178479`). With
`-ResourceConcurrencyOnly`, all four eight-worker schedules passed at O0/O2 in
`ube resource concurrency eb01d4ca-4290-418a-a6d8-bfedacb0d113`
(driver `ube native lowering b8b3c429-3d39-4c00-9b1a-2da94777ab5a`).
The full integrated compiler concurrency correctness gate also passed in
`ube concurrent compilation 30afd7ad-b7cf-4153-a352-0b8b29e31988`.
All evidence directories above are under the user's temporary directory.
Final idle measurements, refreshed successive self-build/common conformance,
completion documentation and GitHub publication remain pending.

The complete corrected concurrency correctness gate now passes (exit 0), with
evidence in `ube concurrent compilation 41f66ece-9d0b-4398-81c0-dc927ebab23d`.
It includes the previously missing active-emitter cancellation, simultaneous
worker failure and successful request, independent second-source artifact
baseline, complete structured diagnostics, cleanup retry, footer quotas,
concurrent native backends and timeout followed by same-process recovery.
The command and tested limits are in
`../bootstrap/tests/concurrent-compilation/README.md`.

Performance remains an unmet acceptance requirement. The idle post-collector
run reused the checked original 51-module/722143-byte source ledger. Trials
with 1, 2, 2, 1 workers took 4022, 4735, 5059 and 4005 ms; means are 4013.5 ms
and 4897 ms, so two workers remain 22.01% slower. All four IR hashes match
`4574D383A868F2466636E2AE44EE815DBDBBB13C534ED2C91ACB87342FE4E91C`.
Evidence: `ube concurrent compilation ff13c308-eb90-4949-a5b6-73be79b53f00`.
A test-only relaxed-poll storage-lock experiment then rejected that candidate:
16 exact-output trials averaged 3941.62/4750.49 ms for original one/two-worker
drivers and 4135.92/4995.67 ms for the candidate. Evidence is
`ube storage lock experiment 61e10156-2514-40ba-82e7-5d46f920f69b`; commands and
limits are in `../runtime/tests/storage-profile/README.md`. That experiment did
not change production locking. A subsequent test-only descriptor-stripe experiment kept
heap-to-stripe lock ordering and passed focused same-descriptor contention
checks plus all 16 exact-output trials. Means were 3990.03/4776.79 ms for
original one/two-worker drivers and 4057.98/3955.08 ms for striped drivers.
Evidence: `ube storage lock experiment acae37a1-1ca1-4395-b946-51c372fa7a00`.
This removes much of the parallel penalty, but the 0.88% advantage over the
original single-worker baseline is too small to establish useful speedup.
Striping remains experimental. Per-procedure profiling reproduced the frozen
output exactly and identified 64,154,642 snapshots in 624,036 calls to
`ByteText.TryAppendInteger`; full counts are in
`ube snapshot procedures acbc72c4-005c-4996-afa0-1501f19cb6f9`.
The measured narrow optimization now carries the current negative decimal power
in one scalar and reads each private Powers entry once per digit position.
It preserves the algorithm, bounds and atomic output publication. The existing
byte-text, LLVM-format and LLVM-writing gates passed at O0/O2 with their negative
controls. Frozen-workload trials took 3928, 4666, 4455 and 3880 ms (1,2,2,1),
means 3904/4560.5 ms: two workers remained 16.82% slower. Evidence:
`ube concurrent compilation c3c831ff-cfdf-44d0-97d7-ec1959bfc100`.
Combining the cached formatter with test-only descriptor stripes also failed to
establish useful speedup: original one-worker mean 3823.29 ms versus striped
two-worker mean 3984.40 ms, 4.21% slower, across 16 exact-output trials in
`ube storage lock experiment 4e20985f-737c-42f4-9e90-9ba371c0f659`.
A candidate now passes the private
`NativeCompilation.EmitRange` catalog as ByVal, using the already qualified
array snapshot/capture semantics to give each worker an independent rendering
buffer while keeping authoritative program facts ByRef. The full correctness
gate passed again in `ube concurrent compilation 95205396-5aaf-4636-b717-0b1298181b0b`,
including O0/O2 synthetic failure of the second catalog-copy
helper after the first real worker enters. This asserts caller/capture cleanup,
preserved output and independent recovery; it does not inject native allocation
retries, which remain covered by the separate allocator gates. Comparative
timing is in progress before adoption.
The current 50-module source package, including this candidate, the ByteText
cache and the array-reset fix, passed actual UBE `--emit-llvm` through retained
the second self-build into `%TEMP%\ube private catalog planning\compiler.ll` (exit 0,
EMIT OK). Clang compiled that IR at O0/O2; `llvm-nm --undefined-only` for both
objects reported exactly the 42 imports in `compiler/llvm/kernel32.def`, with
no other helper dependency. Existing planning/frame bounds were not increased.

The private-catalog plus descriptor-stripe combination subsequently passed all
16 interleaved exact-output trials. Original one-worker mean was 3821.21 ms
(3798.00–3848.68); striped two-worker mean was 3499.33 ms (3438.13–3555.84),
8.42% faster with nonoverlapping observed ranges. Striped one-worker mean was
3909.82 ms. Root independently read the raw CSV in
`ube storage lock experiment d0c867f0-c730-4381-907a-bde46136113a`.
This justifies integration, not final acceptance: production descriptor locks
are now being placed in each program's own padded 64-stripe table, preserving
heap-before-stripe ordering and existing array/block layouts. The root context
grows by 520 cells, including a leading cache-line gap. Final regression and
uninstrumented timing must qualify this integrated runtime, which differs from
the experiment's process-global test table.
Root README/completion status and GitHub publication remain pending the full
objective.

The descriptor-lock audit also found an uncovered correctness issue:
`NativeStorage.NeutralStorage` clears a dynamic descriptor with the synchronized
runtime helper, then emits raw empty-descriptor initialization even when
`ReleaseExisting=True`. A repeated declaration of a captured dynamic local can
therefore overwrite a worker's intervening resize after the clear has unlocked.
The host boxed-array path already clears without the extra raw stores. The
focused regression reproduced failure with the old actual UBE compiler at
O0/O2: lost installed values, failed disposal and a retained allocation (exit 7).
The one-line correction returns success after ClearArray for an existing
unbounded descriptor; unpublished initialization remains unchanged. Actual UBE
lowering of the corrected source passed O0/O2, checking values 42/99, explicit
release, drain, empty registry, successful disposal and zero allocations.
The regression, exact commands and old/fixed evidence are recorded in
`../runtime/tests/array-declaration/README.md`. Full final compiler rebuild and
regression evidence must be refreshed after the remaining performance work.

The performance investigation now has a focused runtime profile. (Its scripts,
including `read.ps1` named below, were removed on 2026-12-05 as a one-off
experiment; `../runtime/tests/storage-profile/README.md` keeps the results.)
Reading
`runtime/tests/storage-profile/read.ps1 -Counts "C:\Users\Ubehage\AppData\Local\Temp\ube storage profile one\counts.bin"`
reported 1,038,729,983 collection requests and scans, 41,364,845,732 inspected
blocks, and 20,550 freed blocks. Of those scans, 1,038,712,049 reclaimed nothing;
the maximum scan visited 55 blocks. The single-worker run recorded no failed
storage-lock CAS operations. These diagnostic counters justify avoiding scans
when no block has lost its final reference; they do not establish a parallel
speedup. Instrumented elapsed times are not performance acceptance evidence.
An independent `Get-FileHash` comparison of the profile's `output-2.ll` with
the four baseline rows in `measurements.csv` confirmed the same SHA256:
`E04E6F1E1E189089040F4AD22798C56ADF4400C8F6EEED9927D6C1272682EBF2`.
The baseline evidence directory is
`C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compilation 38e1d451-c37a-4bfb-94d5-f36e273423a9`.

The two-worker profile completed with exit 0 and the same output hash. Reading
`runtime/tests/storage-profile/read.ps1 -Counts "C:\Users\Ubehage\AppData\Local\Temp\ube storage profile two\counts.bin"`
confirmed 1,039,292,363 scans, 46,502,386,317 inspected blocks, 20,608 frees,
and 1,039,274,388 scans without reclamation. Collection lock acquisition had
24,080,905,232 failed CAS attempts and 227,624,655 contended acquisitions;
snapshot acquisition had 6,394,679,941 failed CAS attempts and 55,511,125
contended acquisitions. These instrumented counts support the focused change
to avoid collection scans until a final reference is released. Its source has
been reviewed and its focused/runtime regression gates passed; exact commands
and evidence are in `../runtime/tests/pending-retirement/README.md` and the
lowering results below. The subsequent uninstrumented measurements are recorded
above and still show a two-worker slowdown.

The acceptance review identified test coverage that was subsequently added: cancellation
after request emitters have demonstrably started, an injected worker failure
alongside a concurrently successful request, an independent second-request
artifact baseline, and comparison of RequestDiagnostic.Operation. Those cases
passed in the complete correctness run recorded above.

The current source closure passed
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`:
275 source-packaging assertions, including refusal of a junction ancestor with
the redirected target and sentinel unchanged. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube self-host sources 81fe7066-ac21-46d8-acf2-4b849178ee20`.
This checks the updated package; executable self-hosting still requires the
final rebuilt compiler and common conformance corpus.

After the collector change, the fresh bootstrap at
`C:\Users\Ubehage\AppData\Local\Temp\ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe`
passed `rtk proxy powershell -NoProfile -File runtime/tests/callnew/check.ps1 -BootstrapExe <that executable>`.
O0/O2 assertions cover worker ownership and fresh failure, changed caller-return
scalar rejection, all 11 capture-allocation sites failing both attempts, native
startup failure, recovery after every fault, and zero live allocations.
Source evidence: `ube native workers eaee691e-1862-4953-b7b8-3ac0f203b83a`;
fault evidence: `ube worker faults 56a774c7-04db-4a14-ab18-f17d48e7de21`, both
under the user's temporary directory. Independent read-only tools passed:
`bootstrap/tools/runtime-text.ps1` (150717 bytes) and
`bootstrap/tools/llvm-templates.ps1` (170 templates, 23451 ASCII bytes,
checksum 1841488).

The complete rerun
`rtk proxy powershell -NoProfile -File bootstrap/tests/native-lowering/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe"`
finished with exit 0 in
`ube native lowering 740621aa-d145-4021-aecd-59f4ddbdaeeb`.
It passed actual UBE-generated O0/O2 language and changed-input observations,
entry/initialization/recursion checks, system/path/namespace/process wrappers,
source CallNew capture faults and recovery, and compiler/library object checks
against the reviewed native imports with no unavailable helper dependencies.
Its final actual UBE-emitted ownership gate passed all 54 dynamic-storage groups
with zero live allocations at disposal; evidence:
`ube dynamic storage b1ee98ca-eab0-4e3b-b4b0-b9b1765a486f`.
The included worker-fault evidence is
`ube worker faults a7b734a2-a88a-4fc3-b866-a59a52d6d67d`.
These directories are under the user's temporary directory. This establishes
the updated lowering/runtime regression gate, not final compiler concurrency
or self-hosting conformance.

The compiler-emission allocation gate also passed both variants on bootstrap
49f0f01f: `bootstrap/tests/native-lowering/allocation-check.ps1 -BootstrapExe <that executable>`
qualified all 70 allocation sites at O0/O2, and the same command with `-CallNew`
qualified all 97 sites. Both include malformed-input, I/O, depth, independent
recovery and zero-live-allocation assertions. Evidence directories are
`ube lowering failures 0e2c3775-4d7d-4873-830d-4c15f4143cdb` and
`ube lowering failures 66358234-312f-4152-bbfb-3e00d4e83708` under the user's
temporary directory; full commands are recorded in the gate README.

The updated compiler built from bootstrap 49f0f01f into
`C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler bootstrap 2\UBE.exe`
in 12749 ms. The command
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler bootstrap 2\UBE.exe"`
then passed with exit 0. Both self-builds were built by that invocation, with
compiler-process times of 16438 and 16371 ms. Their manifests, verified source
ledgers and native assets match one another and current repository bytes.
Generated compiler LLVM is byte-identical, SHA256
`6A74E8612F33FE66B57B175F0A193EDFD20A8D339E5359569DC05074C7FB2E16`.
Native images differ only at byte 128 within the COFF TimeDateStamp field;
zeroing only that documented four-byte field produces identical images.
Evidence and both self-build packages:
`C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild ee02eff8-ab8e-476f-83e3-5f7d9e2e0e0f`.
These build timings are observations during regression work, not the idle
one-versus-two-worker performance measurement. The shared seed/compiler CLI
conformance command
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild ee02eff8-ab8e-476f-83e3-5f7d9e2e0e0f\generation-2\UBE.exe" -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native context 49f0f01f-46f9-41d6-ae3e-610eb5293a0e\build\UBE-Bootstrap.exe"`
passed all 860 assertions with exit 0. It ran the same seven source families
against both compilers at O0/O2, including CallNew, deterministic IR, native
results, malformed input/identity guards and prior-output preservation after
missing, nonzero, no-output and timed-out backends. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube compiler conformance be739a8d-325e-48ca-b3f2-6055d22342d5`.

The owner requested the next roadmap item and authorized updating the root
README and pushing the completed work to GitHub. The goal is the full existing
concurrency gate, including overlapping intra-project work and same-process
independent requests, deterministic output, failure/cancellation isolation and
performance evidence. [CONCURRENCY.md](CONCURRENCY.md) records the source/runtime
assessment and the owner's worker-completion decision: escaping worker-entry
failure ends that worker normally, while ThreadWait delivers a new failure on the
waiting thread. Timeout/cancellation remain normal status. The runtime and source
thread implementations are undergoing qualification. The full compiler
concurrency gate remains pending; self-hosting remains the passing baseline.

The owner subsequently clarified CallNew: ordinary Call syntax and parameter
semantics, Subs or Functions, usable both as a statement and as a LongLong
thread-ID expression. Parser/binding and documentation are being reconciled;
native thread-start emission now has capture ownership and entry-thunk
implementations in both emitters. Source-level lifetime and fault qualification
is in progress; this is not yet a completed compiler concurrency gate.

Native planning now carries request-owned escape facts and a per-symbol storage
escape flag, derived from the checked syntax/binding graph. NativeOwnership and
NativeThreads implement retained local/temporary boxes, hidden owner arguments,
typed capture cleanup and statically bound worker entry thunks. The native guard
was removed for qualification after that implementation was connected.
The command
`rtk proxy powershell -NoProfile -File bootstrap/tests/native-planning/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native context 20f3aadd-b9bf-4494-b699-de49dc2d5d79\build\UBE-Bootstrap.exe"`
passed 18 cases and 9,153 assertions at each of O0/O2; the changed frame input
was rejected at exact assertion 423 at both levels. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube native planning 7aac5e13-2c3e-4df9-b973-a793a8fd4378`.
This checks the planning integration on the admitted serial profile, not worker
capture execution. An earlier attempt failed to link because the shared test
import helper omitted CreateThread; that explicit import is now included.

Self-host source packaging includes NativeEscapes. The command
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passed 250 assertions, including the junction-ancestor refusal and unchanged
sentinel, with evidence in
`C:\Users\Ubehage\AppData\Local\Temp\ube self-host sources 1fcdf8db-b42f-44df-b268-6736abd56b2b`.
This is packaging evidence only; the updated compiler has not yet passed a new
self-hosting or concurrency gate.

Capture implementation must account for fixed local arrays: their existing
inline payload has no retainable block. The selected implementation gives
escaping fixed local arrays a separately owned payload, retaining the original
bounds. Indexed escape requirements must propagate back through ByRef array
parameters so the originating local receives that storage. Program-owned fixed
arrays may retain inline storage. Both emitters now implement this lifetime case,
with complete execution/fault qualification still in progress.

After integrating the ownership-aware frame accounting, the command
`rtk proxy powershell -NoProfile -File bootstrap/tests/native-planning/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native workers 6e56a4fa-607e-4158-bbb8-444bb4d39224\UBE-Bootstrap.exe"`
passed 21 cases and 10,067 assertions at each of O0/O2, plus exact frame-input
mutation rejection at assertion 423. New cases distinguish escaping fixed
payloads from ordinary inline frame storage, charge the hidden array owner and
indexed pin, and charge a boxed record snapshot and its cleanup. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube native planning d67f092d-33c1-4768-9ce2-436db7f55481`.

The initial integrated native-lowering run passed the existing executable,
control/error and system/path/file/process observations at O0/O2, then exposed
an unavailable `__chkstk` dependency in NativeExpressions.EmitCall: its O0 frame
was 4,664 bytes. Argument preparation was extracted into a separate procedure;
the complete rerun, including source CallNew execution and fault cases, remains
in progress. The failed run's evidence is
`C:\Users\Ubehage\AppData\Local\Temp\ube native lowering 59e05d8f-0e37-4905-a201-c2679a37712d`.
No bound increase or runtime helper substitution was made.

The complete native-lowering gate subsequently passed with exit 0:
`rtk proxy powershell -NoProfile -File bootstrap/tests/native-lowering/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube native workers 6e56a4fa-607e-4158-bbb8-444bb4d39224\UBE-Bootstrap.exe"`.
Evidence is `ube native lowering 2e395f76-a7d8-4e9c-9ccc-0afc04a87e14` under
the system temporary directory. This includes the source CallNew cases at
O0/O2, capture allocation/startup failures with recovery, the existing runtime
observations, actual compiler objects without forbidden helpers or unreviewed
imports, and all 54 UBE-emitted dynamic-storage groups. The compiler-source
driver alone now has a measured 120-second test deadline: its preserved
60-second timeout case completed in 63.68 seconds on a controlled rerun.
Other emission-driver deadlines remain 60 seconds. The final aggregate command
passed without relying on manual continuation.

The compiler-side fault gates now pass with the current owner-aware emitter:
`bootstrap/tests/native-lowering/allocation-check.ps1` with bootstrap
`C:\Users\Ubehage\AppData\Local\Temp\ube native workers 6e56a4fa-607e-4158-bbb8-444bb4d39224\UBE-Bootstrap.exe`
passed all 70 observed allocation sites at O0/O2. The same command with
`-CallNew` passed all 97 observed sites while emitting local boxes, hidden
owners, record/array snapshots, indexed fixed-array captures, grouped
temporaries and nested worker thunks. Each variant also passed malformed input,
write/flush failures, depth boundaries, exact recovered-output hashes and zero
live allocations at disposal. Evidence directories are respectively
`ube lowering failures 4909a005-0893-4fd2-85db-5989798b19f5` and
`ube lowering failures 836f3156-cb37-4ab7-9800-856d3c3b0698` under the system
temporary directory. Runtime capture-allocation checks are separate.

An initial native compiler build at
`C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler bootstrap 1\UBE.exe`
successfully rebuilt the 50-module compiler package into
`C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler self 1\UBE.exe`.
The first attempt hit the build helper's 180-second deadline; both emission
chunks had completed and concatenation had begun. After that process was
confirmed terminated, rerunning the same compiler/package completed with
`BUILD OK`. This is an intermediate self-build, not fixed-point or conformance
qualification. Coordinator cleanup/diagnostic review fixes and removal of
duplicate private-chunk validation require another current-source build.
The build helper now accepts an explicit bounded `-TimeoutMilliseconds`
override (its default remains 180,000) and reports elapsed compiler-process
time; this does not change compiler/backend timeouts.

The reviewed current package subsequently built through the UBE-built compiler
at `C:\Users\Ubehage\AppData\Local\Temp\ube concurrent compiler self 3\UBE.exe`.
The exact command used `bootstrap/tools/build-compiler.ps1` with compiler
`ube concurrent compiler self 1\UBE.exe`, destination `ube concurrent compiler
self 3`, and `-TimeoutMilliseconds 360000`; it completed with `BUILD` after
182,905 milliseconds of compiler-process time. This measurement includes the
older input compiler's chunk assembly and is not the final parallel speedup
measurement. A prior `self 2` snapshot was cleanly rejected at the unchanged
128-cell frame bound after an extra replay-state assignment; extracting
PrepareReplay removed that aggregate temporary. The `self 3` source ledger
includes this correction and the private-chunk direct-copy optimization.
Current-source conformance and repeated self-build artifact comparison remain
pending. Performance trials reserve an otherwise idle window before those
heavy checks resume.

The reserved idle benchmark completed with identical IR across all four trials,
but two workers were about 25% slower than one worker on the full 51-module
compiler-plus-probe workload. Raw results are in `ube concurrent compilation
38e1d451-c37a-4bfb-94d5-f36e273423a9`; CONCURRENCY.md records the exact times,
hash and measurement scope. Useful parallelism is therefore not qualified.
A separate test-only profile is counting collection scans, reclaim work,
descriptor snapshots and storage-lock contention before any runtime optimization.
Current-source CLI conformance and final reproducible rebuilds are held while
this performance issue is resolved. Do not mark the roadmap complete or push
based only on overlap and passing correctness cases.

