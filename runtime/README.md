# The native runtime

Every compiled UBE program links a small native runtime. It supplies what
cannot be written as ordinary UBE code: memory allocation, threads, the
low-level parts of automatic memory management, object locks, and the calls
to the operating system for files, paths and processes.

Everything that can be ordinary UBE code is in the standard library
(`../std-lib/`), including the collector's own algorithm.

The contracts that the runtime must keep are in
[`../lang-doc/managed-memory.md`](../lang-doc/managed-memory.md) and
[`../lang-doc/threading.md`](../lang-doc/threading.md). The documents in this
folder describe how the runtime keeps them.

## Where the runtime comes from

The runtime is part of UBECore. Its source is plain LLVM text in
[`../std-lib/src/win-lib/runtime/`](../std-lib/src/win-lib/runtime/):

| Part | Contains |
|---|---|
| `01-memory.ll` | Memory blocks, arrays and their descriptors, the allocation counters |
| `02-files.ll` | Files, standard streams, paths, directories, numbered files, named leases |
| `03-process.ll` | Child processes, the IDE session, library entry |
| `04-managed.ll` | Managed memory: roots, registration of threads, the stopped snapshot, marks, edges, text candidates, allocation retry, shutdown |
| `05-threads.ll` | Threads: start, wait, stop request, completion, disposal |
| `06-objects.ll` | Objects and object locks |

`../std-lib/tools/build-runtime.ps1 -Write` joins them into
`../compiler/llvm/windows-runtime.ll`, which the UBE-written compiler links
into every program. Do not edit that file by hand.

The seed (the VB6 bootstrap) carries its own, older copy of the runtime as VB6
modules: [bootstrap/](bootstrap/) here, and the memory, file and process parts
in `../bootstrap/src/`. That copy serves only to build the first compiler. It
is frozen and is not compared with the compiler's runtime. The two were
separated on 2026-12-05.

## Documents

| Document | Subject |
|---|---|
| [managed-memory.md](managed-memory.md) | How the runtime and the collector work together: the intrinsic operations, the layouts, the root records |
| [support-linkage.md](support-linkage.md) | How the compiler adds the library modules it calls by itself ("managed support") to a program |

## Memory in short

- There is no fixed limit on bytes or blocks. Allocation is limited by the
  operating system and by what sizes and counts can be represented.
- The tables the collector needs grow together with the number of managed
  values, before a new value becomes visible.
- A procedure's storage is on the native stack when it is small and in one
  checked heap block when it is large.
- A failed allocation is a controlled error (`Err` 7), not a crash.

Details: [managed-memory.md](managed-memory.md).

## Threads on Windows

- A thread is started with `CreateThread` and a reserved stack of 8 MiB.
- A new thread waits at a gate until its creator has finished publishing the
  values captured for it. Only then does it read them.
- Several waiters can wait for one thread. They borrow the same handle. The
  handle is closed only when no waiter borrows it and the thread has been
  seen to finish.
- No registry lock and no storage lock is held while UBE code runs or while
  the runtime waits for or closes a native handle.

Background: the Microsoft documentation of the
[CreateThread flags](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createthread),
of [handle lifetime during a wait](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-waitforsingleobject)
and of [CloseHandle](https://learn.microsoft.com/en-us/windows/win32/api/handleapi/nf-handleapi-closehandle).

When `Main` returns, the program waits for its worker threads. While workers
are still running it keeps observing them. It keeps the `Err` of the main
thread, and reports a cleanup failure that remained after the workers
finished.

## Tests

Each folder under `tests/` is one test gate. Its `README.md`, where one
exists, is the record of the feature: how to run the gate, what it checks and
the recorded results.

| Folder | Checks |
|---|---|
| [tests/allocation-accounting](tests/allocation-accounting/README.md) | How memory is counted and how a request that cannot be met is refused |
| [tests/array-declaration](tests/array-declaration/README.md) | A local dynamic array that is declared again while a thread uses it |
| [tests/array-move](tests/array-move/README.md) | `Array.Move` |
| [tests/callnew](tests/callnew/README.md) | `CallNew` from source code |
| [tests/descriptor-locks](tests/descriptor-locks/README.md) | The locks that protect array descriptors |
| [tests/file-numbers](tests/file-numbers/README.md) | File numbers and file position |
| `tests/floating-point` | Floating-point conversion and text; records in `../compiler/FLOATING-POINT.md` |
| `tests/frame-storage` | Large procedure storage; records in `../compiler/FLOATING-POINT.md` |
| `tests/ide-context` | The host-session guard; records in `../compiler/IDE-CONTEXT.md` |
| [tests/managed-text](tests/managed-text/README.md) | `String` values, the collector and managed support |
| [tests/object-monitors](tests/object-monitors/README.md) | Object locks |
| [tests/open-resources](tests/open-resources/README.md) | The growing table of open files, folders and processes |
| [tests/pending-retirement](tests/pending-retirement/README.md) | Skipping a heap scan that can find nothing |
| [tests/resource-concurrency](tests/resource-concurrency/README.md) | Files used by several threads |
| [tests/storage-profile](tests/storage-profile/README.md) | Record of one experiment on lock contention |
| `tests/threads` | The thread runtime; see below |
| `tests/variant` | `Variant` storage |

### `tests/threads`

```powershell
powershell -NoProfile -File runtime/tests/threads/check.ps1
```

The gate links the production runtime, unoptimized (O0) and optimized (O2),
and runs it with real threads. It checks:

- several waiters at the same time;
- failures per thread, including a failure with `Err` zero;
- a wait that ends because the waiting thread was asked to stop;
- nested workers whose thread numbers are ignored;
- completion of the main thread;
- refusal to dispose of a program while threads are active;
- a new attempt with a handle that was kept after a failure;
- injected failures of allocation, thread start, wait and close;
- a negative control: a changed expected value must make the gate fail.

The results are kept in the temporary directory that the script prints.

Further probes use a generated program launcher. They cover:

- `Main` returning normally with an old `Err` value;
- a new failure, with `Err` nonzero and with `Err` zero;
- a failing native wait while a worker is held behind a barrier.

Negative control: with the older code that returned early from the wait, the
regression check fails; the harness then joins and releases the remaining
worker safely.

### Checks of the managed-memory mechanics

`tests/managed-text/metadata-check.ps1` runs the managed-memory part of the
runtime alone, at O0 and O2. It checks:

- exact counts and identities of the snapshot;
- outputs stay unchanged after a rejected call;
- the first mark of a value against a repeated mark;
- rejection of a wrong seal;
- cleanup of root frames and candidates;
- a rooted transfer and a return value that is taken over;
- registration of a thread and re-entry from native code;
- the life of a packed text;
- shutdown that may be called twice.

A missing metadata list is rejected in a controlled way; with the guard
removed, the access violation is reproduced. A changed first-mark result is
rejected. Evidence `d4e1f0c4-5bb9-4566-9950-06776655953b` passed. This gate
alone does not show that collection stops all threads or that `String` works
from source code.

`tests/managed-text/fault-check.ps1 -ProgramIR <positive emitted program.ll>`
links its assertions to the collector that the compiler really produced from
UBE source, and requires the current runtime file unchanged. It never puts
another tracing algorithm in the collector's place. Hooks that exist only in
the test make allocation, the workspace and release fail. It checks:

| Option | Checks |
|---|---|
| (none) | One callback and one retry; `Err` is kept; a used-up source call depth; a failed workspace and partial marking without a sweep; charges kept after a failed release; recovery afterwards; refusal at startup; no owned blocks after disposal |
| `-Rendezvous` | Two callers own or join one collection round; each keeps its own `Err`; a `String` that only a worker's capture keeps alive |
| `-Graph` | A cycle of 5000 records with exact native metadata: whole numbers that look like identities are not roots, reachable cycles survive, unreachable cycles are freed |
| `-Growth` | Growth of the metadata, a refused allocation with the old buffers unchanged, and recovery |

The results of these and of the other managed-text scripts are in
[tests/managed-text/README.md](tests/managed-text/README.md).

What `CallNew` from source code and compiling on several threads must pass is
in [compiler/CONCURRENCY.md](../compiler/CONCURRENCY.md). The thread gate
above does not show either.
