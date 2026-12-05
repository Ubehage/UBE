# Storage contention experiment

This is the record of a one-off experiment. It measured how much the storage
locks of the runtime slow the compiler down when two workers compile at the
same time, and it tried two changes to the locks.

No gate exists in this folder. The seven scripts of the experiment
(`prepare.ps1`, `run.ps1`, `read.ps1`, `descriptor-check.ps1`,
`descriptor-stripes.ps1`, `lock-experiment.ps1` and `procedure-counts.ps1`)
were removed on 2026-12-05. They are in the Git history before that date. The
text below describes the scripts as they were and what they measured.

None of the experiments changed production source. What followed from them:

| Finding | Result in production |
|---|---|
| Almost every locked scan freed nothing | The pending-retirement flag; its gate is [pending-retirement](../pending-retirement/README.md) |
| Relaxed polling made the lock slower | Not adopted |
| A lock per descriptor stripe removed most of the two-worker penalty | Descriptor locks that belong to a program; their gate is [descriptor-locks](../descriptor-locks/README.md) |

The times in this document are diagnostic. They are not a measure of compiler
performance. The timings of the stripe experiment do not replace a measurement
of the production implementation.

Terms: a **driver** is a native program that runs the compiler on a fixed
input. A **frozen** driver or input is a retained copy that does not change
between runs. A **snapshot** is a consistent copy of an array descriptor (the
record with the bounds of an array and the address of its elements). **CAS**
is an atomic compare-and-exchange.

## Lock and scan counters

How it worked:

- `prepare.ps1 -InputIR <driver.ll> -Destination <new-directory>` took a
  retained driver. It redirected only the output paths and added counters.
  Production source and the frozen input package were not changed.
- The resulting `profile.ll` was compiled with the same target, O2, no CRT,
  the reviewed Kernel32 import archive and the same stack setting as the
  original driver.
- `run.ps1 -Directory <directory> -Baseline <expected-output.ll>` required
  native exit 0 and an exact SHA-256 match of the output.
- `read.ps1 -Counts <counts.bin>` read the 72 native 64-bit counters.

Each category of lock operation had its own 64-byte counter group. The scanner
added up its block and release totals locally and published them once per
scan, so there was no atomic counter per block. The counters change the cost
of the runtime, which is why the times are only diagnostic.

The frozen baseline was `%TEMP%\ube concurrent compilation 38e1d451-c37a-4bfb-94d5-f36e273423a9`, containing 51 compiler modules (722143 bytes), the actual UBE compiler driver, input hashes, and retained benchmark results. On 2026-11-13 profiles of `compiler sources trial 1.ll` and `compiler sources trial 2.ll` passed native execution and exact output comparison in `%TEMP%\ube storage profile one` and `%TEMP%\ube storage profile two` respectively.

| Observation | One worker | Two workers |
|---|---:|---:|
| Collection requests / locked scans | 1,038,729,983 | 1,039,292,363 |
| Blocks scanned | 41,364,845,732 | 46,502,386,317 |
| Blocks freed | 20,550 | 20,608 |
| Scans reclaiming nothing | 1,038,712,049 | 1,039,274,388 |
| Collection lock failed CAS | 0 | 24,080,905,232 |
| Contended collection acquisitions | 0 | 227,624,655 |
| Snapshot lock failed CAS | 0 | 6,394,679,941 |
| Contended snapshot acquisitions | 0 | 55,511,125 |

Both outputs had SHA-256 `E04E6F1E1E189089040F4AD22798C56ADF4400C8F6EEED9927D6C1272682EBF2`, identical to the frozen uninstrumented outputs.

The scans that reclaimed nothing led to the pending-retirement flag. This
experiment did not measure the effect of that flag on speed; that needs an
idle benchmark without counters.

## Relaxed-poll lock experiment

`lock-experiment.ps1 -BaselineDirectory <frozen-benchmark-directory>` copied
the frozen drivers and installed assets, redirected their outputs, and changed
only the loop that acquires the storage lock.

- Original: the loop tries a compare/exchange each time.
- Candidate: while the lock is held, the loop polls with relaxed atomic loads.
  It tries an acquire compare/exchange only after it has seen zero. The
  release is unchanged. No pause intrinsic and no counters were added.

Four O2 executables (original and candidate, one and two workers) ran one
after the other in reversed, interleaved blocks, four trials for each
combination. Every run had to exit 0 and reproduce the hash of the frozen
output.

On 2026-11-13, using the post-retirement baseline `ube concurrent compilation ff13c308-eb90-4949-a5b6-73be79b53f00`, all 16 trials passed those correctness checks. Evidence is `%TEMP%\ube storage lock experiment 61e10156-2514-40ba-82e7-5d46f920f69b`, including `measurements.csv` and all executable/IR inputs.

| Loop | Workers | Mean milliseconds |
|---|---:|---:|
| Original compare/exchange | 1 | 3941.62 |
| Relaxed poll then compare/exchange | 1 | 4135.92 |
| Original compare/exchange | 2 | 4750.49 |
| Relaxed poll then compare/exchange | 2 | 4995.67 |

The candidate was 4.93% slower with one worker and 5.16% slower with two
workers. Its two-worker result was 26.74% slower than the original with one
worker. The candidate was not adopted.

## Descriptor stripe experiment

`lock-experiment.ps1 -BaselineDirectory <frozen-benchmark-directory> -DescriptorStripes`
tested another scope of locking and kept the original compare/exchange loop.
`descriptor-stripes.ps1` changed only three runtime definitions in the copied
driver:

- `ube.array.snapshot` takes a descriptor stripe while reading all four descriptor cells and retaining the backing block. It does not take the heap lock.
- `ube.array.clear.locked` takes the same stripe while emptying the descriptor and dropping its old backing owner. Both callers (`array.clear` and final-owner `box.drop`) already hold the heap lock.
- `ube.array.install` retains its heap lock, then takes the stripe for descriptor replacement and the old-owner drop; it releases the stripe before the heap lock.

The table of the experiment existed only in the test. It had 64 locks, each on
its own cache line. The hash of a descriptor address XORs shifts by 3, 12, 16,
22 and 32 bits. It includes high bits of the stack base, so that equal frame
offsets do not always choose the same stripe. A collision only makes two
independent descriptors wait for each other. The layout of arrays and blocks
was not changed.

### Why the locking was safe

- The lock order is heap, then stripe. A snapshot holds only a stripe. No
  operation takes the heap lock while it holds a stripe.
- `memory.copybytes` stays protected by the heap lock, which still excludes
  every writer of a published descriptor. Its accesses to the elements are
  atomic.
- Resize and copy read through snapshots and publish through install and
  clear.
- The `.pinned` routines for I/O, paths and processes read private stack
  copies made by snapshot wrappers. They retain backing blocks across
  operating-system calls without holding either lock.
- Checks for scalar overlap look at addresses, not at the contents of a
  descriptor.
- The collector holds the heap lock and reads atomic reference counts. A
  published descriptor owns a live reference to its block until a replacement
  under the stripe. So a snapshot can safely retain the block under its stripe
  before the owner is removed.
- The caller must still keep the storage of the descriptor itself alive,
  through a frame, a global or a box that owns it.
- Where the emitter stores a descriptor directly, it initializes a stack
  temporary that is not published, a newly allocated box, or module storage
  before publication. A reset of a fixed array that can be seen by others uses
  install.

The review for this experiment found one fault in the UBE emitter: a reset of
a dynamic array wrote empty cells again after the locked clear. That race
existed before the experiment. Unlocked changes to a published descriptor are
not allowed, so it was reported for a separate correction.
[array-declaration](../array-declaration/README.md) records a correction of a
dynamic array reset after the locked clear.

### Correctness check before timing

`descriptor-check.ps1 -SharedStorageEvidence <retained-shared-storage-directory>` patched and reran the existing real-thread shared-descriptor probes at O0/O2, including retained pins, boxed cleanup, injected allocation failures and expected-value negative controls. All four images passed their required exits (0/99), with evidence `%TEMP%\ube descriptor stripes 0c2d4aad-2f87-4afb-9eb1-40294fd59c3d`.

### Timings

Three sets of 16 interleaved trials were run with the same unchanged
experiment. In every set all 16 runs passed the checks of native exit and
exact output hash.

First set, on the frozen drivers. Evidence: `%TEMP%\ube storage lock experiment acae37a1-1ca1-4395-b946-51c372fa7a00`.

| Descriptor synchronization | Workers | Mean milliseconds |
|---|---:|---:|
| Whole-program heap lock | 1 | 3990.03 |
| Descriptor stripe | 1 | 4057.98 |
| Whole-program heap lock | 2 | 4776.79 |
| Descriptor stripe | 2 | 3955.08 |

The stripes reduced the two-worker time by 17.20%. So the serialized snapshots
were a large part of the two-worker penalty. But the two-worker mean with
stripes was only 0.88% faster than the original one-worker mean, and the
observed ranges overlapped. This set did not show a useful gain from the
second worker.

Second set, on the ByteText scalar-cache compiler snapshot `ube concurrent compilation c3c831ff-cfdf-44d0-97d7-ec1959bfc100`. All outputs matched SHA-256 `248EB3EC0345A117B6AFF7674AF279F7A8AC426908506D5A9A3D5F015F5C072D`. Raw trials and copied executables are in `%TEMP%\ube storage lock experiment 4e20985f-737c-42f4-9e90-9ba371c0f659`.

| Descriptor synchronization | Workers | Mean ms | Observed range ms |
|---|---:|---:|---:|
| Whole-program heap lock | 1 | 3823.29 | 3791.52–3850.21 |
| Descriptor stripe | 1 | 3837.74 | 3809.76–3869.99 |
| Whole-program heap lock | 2 | 4519.32 | 4396.78–4641.73 |
| Descriptor stripe | 2 | 3984.40 | 3913.69–4116.87 |

Here the two-worker mean with stripes was 4.21% slower than the original
one-worker mean and 3.82% slower than the one-worker mean with stripes. The
stripes reduced the original two-worker penalty by 11.83%. This set did not
show a useful gain from the second worker either.

Third set, with each emission worker receiving a private ByVal catalog snapshot, on frozen drivers `ube concurrent compilation 7e39ecb5-8a71-4d8d-8a1e-5f1946027fa4`. All 16 executions passed and reproduced the same `248EB3EC...F5C072D` output hash above. Evidence: `%TEMP%\ube storage lock experiment d0c867f0-c730-4381-907a-bde46136113a`.

| Private-catalog compiler variant | Workers | Mean ms | Observed range ms |
|---|---:|---:|---:|
| Whole-program heap lock | 1 | 3821.21 | 3798.00–3848.68 |
| Descriptor stripe | 1 | 3909.82 | 3828.19–4085.07 |
| Whole-program heap lock | 2 | 4383.53 | 4350.31–4451.02 |
| Descriptor stripe | 2 | 3499.33 | 3438.13–3555.84 |

The two-worker mean with stripes was 8.42% faster than the original one-worker
mean, 10.50% faster than the one-worker mean with stripes, and 20.17% faster
than the original two-worker mean. Even the slowest two-worker trial with
stripes was 6.38% faster than the fastest original one-worker trial. This
combination gave a repeatable gain on this frozen workload.

## Executed snapshots by procedure

`procedure-counts.ps1 -BaselineDirectory <frozen-benchmark-directory>` counted
the direct calls to `ube.array.snapshot` inside each generated procedure and
runtime helper, and how often each procedure was entered. The names of modules
and procedures came from the bound symbol records. It also counted the calls
from `LLVMFormat.TryFormat` to `LLVMWriter.TryAppendInteger`, to size one
proposed cache for a repeated index. The one-worker driver wrote the counters
after normal completion. It had to exit 0 and reproduce the frozen output
exactly. The numbers are counts of executions. They are not counts of call
sites in the code and not times.

Using the same `ff13c308` frozen driver, this passed with output SHA-256 `4574D383A868F2466636E2AE44EE815DBDBBB13C534ED2C91ACB87342FE4E91C`. Evidence and complete `counts.csv`: `%TEMP%\ube snapshot procedures acbc72c4-005c-4996-afa0-1501f19cb6f9`.

| Procedure | Entries | Direct snapshots |
|---|---:|---:|
| ProjectSyntax.ValidModule | 1530 | 90,798,910 |
| ByteText.TryAppendInteger | 624036 | 64,154,642 |
| SyntaxTokens.SpellingByte | 5542278 | 49,763,957 |
| LLVMWriter.TryAppendSpan | 1841761 | 21,476,207 |
| LLVMFormat.ValidSpan | 304547 | 15,329,143 |
| LLVMFormat.TryFormat | 304547 | 14,126,863 |
| Runtime array.length | 6524639 | 6,524,639 |

`TryFormat` made 624017 calls to append an integer. Removing two repeated
catalog reads for each call would avoid 1,248,034 snapshots in this workload.
That is a small, local saving; the larger paths in the table matter more for
the total cost. This experiment changed no compiler source.
