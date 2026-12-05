# Managed memory in the runtime

This document describes how the native runtime and the collector work
together. The rules they must keep are in
[`../lang-doc/managed-memory.md`](../lang-doc/managed-memory.md); they are
not repeated here.

What is not built yet is listed in the contract under "Not built yet".
Tests and results: [`tests/managed-text/README.md`](tests/managed-text/README.md).

## Terms

| Term | Meaning |
|---|---|
| Managed value | A value whose memory the runtime frees for the program |
| Identity | The number that stands for one managed value inside the runtime |
| Collector | The code that finds managed values nothing can reach, and frees them |
| Root | A place where the collector starts looking |
| Edge | A reference from one managed value to another |
| Snapshot | The fixed list of managed values and roots of one collection round |
| Round | One run of the collector |
| Coordinator | The thread that runs a round |
| Safe point | A place where a thread has told the runtime where all its roots are |
| Layout | Compiler data that says where the managed references are in a piece of storage |
| Candidate | A managed value that is being built and is not visible to the program yet |
| Cell | Eight bytes of storage |

## Who does what

The collector's algorithm is ordinary UBE code:
`std-lib/src/portable/ManagedMemory.bas`. It walks the values, keeps the
queue of found values and decides which values are unreachable.

The native runtime (`bootstrap/NativeManagedRuntime.bas`) supplies only what
UBE code cannot do: access to the metadata, allocation and release, stopping
the threads, and storing references.

The collector reaches the runtime through the intrinsic procedures declared
in `std-lib/src/portable/ManagedPrimitives.bas`. Each is bound by its role
and its complete signature, never by its name.

## Identities

- Zero is the empty identity. An identity is never a memory address.
- Identities other than zero are given out in rising order within a program
  and are never used again. When none are left, the allocation fails in the
  controlled way.
- An identity of another program is rejected.

## The collector's operations

```vb
BeginCollection(ByRef PriorWork As Long, ByRef PriorError As Long) As Boolean     ' Managed.BeginCollection
TrySnapshotCounts(ByRef AllocationCount As Long, ByRef RootCount As Long) As Boolean ' Managed.SnapshotCounts
TryResizeWork(ByRef Values() As LongLong, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean ' Managed.Workspace
TryAllocationAt(ByVal Index As Long, ByRef Handle As LongLong) As Boolean          ' Managed.AllocationAt
TryRootAt(ByVal Index As Long, ByRef Handle As LongLong) As Boolean                ' Managed.RootAt
TryMark(ByVal Handle As LongLong, ByRef Fresh As Boolean) As Boolean               ' Managed.Mark
TryMarked(ByVal Handle As LongLong, ByRef Marked As Boolean) As Boolean            ' Managed.Marked
TryEdgeCount(ByVal Handle As LongLong, ByRef Count As Long) As Boolean             ' Managed.EdgeCount
TryEdgeAt(ByVal Handle As LongLong, ByVal Index As Long, ByRef Edge As LongLong) As Boolean ' Managed.EdgeAt
SealCollection() As Boolean                                                        ' Managed.SealCollection
TryReclaim(ByVal Handle As LongLong) As Boolean                                    ' Managed.Reclaim
EndCollection(ByVal Work As Long, ByVal ErrorNumber As Long) As Boolean            ' Managed.EndCollection
RecordError(ByVal Number As Long) As Boolean                                       ' Error.Set
```

Rules for all `Try` operations:

- `False` leaves the output arguments unchanged.
- An invalid identity, index or state records `Err` 5.
- Success leaves `Err` unchanged.
- The calling thread must own the stopped snapshot.
- All indexes start at zero.
- An invalid index or identity is always an error. It is never mistaken for
  "no more values" or for the empty identity.

### One round

1. **`BeginCollection`** chooses a coordinator. It asks every registered UBE
   thread to publish its exact roots, and waits until every other thread is
   parked or is in a published transition to native code. While it waits it
   holds no heap lock, no descriptor lock and no lock of the thread registry.
   It does not allocate. It changes `Err` in one case only, given in the
   table.

   | Result | Meaning |
   |---|---|
   | `True` | The caller owns the stopped snapshot and must call `EndCollection` exactly once. Normally `PriorWork` and `PriorError` are zero and `Err` is unchanged. If the snapshot has a metadata error or a root error, `Err` holds the error (5 for a metadata error), `PriorError` holds the same number, and the result is still `True`. |
   | `False` | The caller joined a round that was already running; the outputs describe that finished round. `False` also comes when the program has no managed state, or when the coordinator calls `BeginCollection` again inside its own round; then `PriorWork` is zero and `PriorError` is 5. |

   Freeing native blocks that hold only numbers is not collection work, so it
   does not count in `PriorWork`. The coordinator must not start a second
   round inside its own round. An allocation inside the collector's callback
   takes the path that cannot start a collection.

2. **`TrySnapshotCounts`** gives the fixed numbers of managed values and of
   roots.

3. **`TryResizeWork`** lends the coordinator a `LongLong` array with at least
   `AllocationCount` entries. See "The work array" below.

4. **`TryRootAt`** gives each root. **`TryMark`** marks a value.
   `Fresh` is `True` only the first time a value is marked in this round.
   Marking zero succeeds with `Fresh` `False`. The collector puts each newly
   marked value in its queue.

5. For each queued value the collector reads **`TryEdgeCount`** and each
   **`TryEdgeAt`**, and marks the values it finds. These operations do not
   follow edges themselves. The empty identity has no edges. Every edge that
   is not zero must name a live value.

6. After the walk is complete the collector calls **`SealCollection`**. It
   allocates nothing. Only after it may unmarked values be freed. If an error
   happens before sealing, the round ends and frees nothing.

7. **`TryMarked`** tells whether a value is marked (`TryMarked(0)` succeeds
   with `False`). **`TryAllocationAt`** gives each value of the snapshot. A
   value keeps its index for the whole round; a slot whose value was freed
   reads as zero. **`TryReclaim`** frees one unmarked value. It rejects zero,
   a marked value, an unknown value and a value that is not part of the
   round. It needs no work array.

   If the release of the memory fails, `TryReclaim` records `Err` 57 and
   keeps the value and its accounting charge for a later try. Values freed
   before stay freed. The runtime never unlinks storage that it still owns.
   This case differs from incomplete marking, where nothing may be freed at
   all.

8. **`EndCollection`** clears all marks and the snapshot without allocating,
   stores `Work` and `ErrorNumber` for the threads that joined, lets threads
   run again and wakes the parked threads. It returns `False` only when the
   caller does not own the snapshot; for the owner it cannot fail. It leaves
   the caller's `Err` unchanged. The UBE entry point (`ManagedMemory.Collect`)
   decides whether to record the collection's error or to keep the old `Err`.

`Work` is 1 when at least one managed value was really freed, otherwise zero.
`Work` and `ErrorNumber` are independent of each other.

### The work array

`Managed.Workspace` lends the queue that the runtime state owns. The
collector sees it as an array that starts out empty.

- Only the coordinator may borrow it, once at a time. `Preserve` must be
  `False`.
- Borrowing allocates nothing during a round. Before a new managed value is
  made visible, the runtime reserves room for all live values in both the
  snapshot and the queue.
- Snapshot and queue are two parts of one checked block that the program
  owns. The block grows geometrically, outside collection. It is not replaced
  while a collection has been requested, a round is running or the array is
  lent out. If growth fails, the old block stays as it was.
- `Count` zero gives the array back and empties the collector's array. Giving
  back an empty array a second time is harmless.
- The collector gives the array back before `EndCollection` on every path,
  and never uses it afterwards.
- A request larger than the reserved room records `Err` 7. An invalid array
  or a second borrower records `Err` 5.
- The collector counts values in a `Long`. The count is checked before a new
  value is made visible.

## Roots

The roots of a round are:

- the exact slots of local, module and global variables that hold managed
  values;
- a returned value that the caller has not taken yet (the *return handoff*);
- candidates;
- the values captured for a thread;
- managed fields in native storage that an active outside owner or a
  reference into the storage (an element passed `ByRef`) keeps alive.

Not roots:

- A managed container that is only referred to from other managed
  containers. A reference count above zero alone never makes a root.
- Whole numbers and handles of operating-system resources. They are never
  listed as roots.

## Records and layouts

### Program and thread records

| Record | Field | Holds |
|---|---:|---|
| Program | 0 to 13 | Unchanged older fields |
| Program | 14 | The managed-memory state |
| Program | 15 | The head of the list of registered threads |
| Thread | 0 to 3 | Error, call depth, program, worker control |
| Thread | 4 | The chain of root frames |
| Thread | 5 | The chain of candidates |
| Thread | 6 | The next thread in the registry |
| Thread | 7 | The safe-point state |
| Thread | 8 | The identity of the return handoff. It is always a root. |

In the root context that encloses the thread record, the program field is
field 9 (it was field 4 before fields 4 to 8 were added), and the fixed size
is seven cells larger. All launchers, the sizes used to allocate workers, and
the generated calculations of the context size must use this one layout.

### Root frames and candidates

A root frame is `{ next, base, layout, repeatCount }`.

- Every procedure that can hold managed values has an empty *sentinel* frame,
  even when it has no managed slots. Candidates made in the procedure belong
  to that frame.
- A procedure can register more frames for other pieces of storage.
- Each candidate records the frame and the thread that made it.
- When a frame is left, its own unpublished candidates are unlinked. This
  allocates nothing and starts no collection. Candidates of other frames stay,
  also when a nested helper has already published a candidate of a frame
  above it.
- An intrinsic wrapper makes no ordinary source frame. Its candidates belong
  to the UBE frame that called it.

### Layouts

A layout is `{ strideCells, referenceCount, referenceOffsets, arrayCount,
arrayEntries, ownerCount, ownerOffsets }`. An array entry is
`{ descriptorOffsetCells, elementLayout }`.

- Offsets count cells. This does not mean that the bytes of a packed text are
  cells of the language.
- `referenceOffsets` list the managed slots directly.
- An array entry gives the exact element layout behind a live array
  descriptor. `repeatCount` describes arrays, so nothing is scanned by guess.
- Owner offsets occur in the metadata of capsules (the records that hold the
  values captured for a thread) and of leases. Each
  owner pointer is checked against the native blocks registered for the
  program before the layout of what it holds is read.
- Nesting of layouts is finite. The runtime decodes it with a walk limited to
  66 levels: the limit of 64 for nested aggregates, plus the indirection
  through an owner and through a capture. A missing list that should not be
  empty is rejected with `Err` 5 before it is read. This walk decodes
  metadata. It does not follow edges between managed values; the depth of the
  graph of values is handled by the collector's queue.
- Storage that an older reference still uses, including an ordinary `ByRef`
  reference, gets its own frame for the kept storage. Replacing an array
  descriptor therefore cannot make the old storage unreachable. Captures get
  the same treatment.

A native block header is `{ next, references, quotaCharge, layout,
repeatCount }` (40 bytes).

Layout addresses are compiler data that never changes and is trusted. Array
descriptors keep the `Long` bounds of the language. The native side checks
counts, offsets, missing lists and that owner blocks are registered. It is
not an interface for looking at arbitrary memory. Source code cannot forge a
layout pointer or an identity through `String` values.

## Allocation

- Managed values use the program's one allocator. There is no separate heap
  for strings.
- There is no fixed limit on bytes or on blocks. Allocation is limited by the
  system and by what addresses and counts can be represented.
- The registry metadata and the work storage are counted in the same exact
  accounting.
- The size of a packed UTF-8 text is counted in bytes. Array storage of the
  language keeps its representation in cells.
- The metadata of a managed value names a checked layout that never changes.
  Its reference offsets tell identities from ordinary cells.

When memory is short:

1. The runtime calls the collector (ordinary UBE code) outside all locks.
2. It tries the allocation once more.
3. If the operating system still refuses, or the size cannot be represented,
   the allocation fails in the controlled way and the destination is
   unchanged.

A successful second try restores the `Err` the caller had, even when the
collection in between could not get its work array. During the collector's
own callback an allocation of plain numbers cannot start another collection;
if it fails, the heap is kept and `EndCollection` clears the partial state.

A new managed value starts as a candidate:

- It is filled with zeros and attached to a root before its identity can be
  returned.
- It stays private until it is complete and is published through the store
  operation.
- Giving up a candidate removes its root. A value that is only partly built
  never becomes visible to the program.

### Why there is no fixed limit

An earlier limit of 64 MiB refused a real request of the compiler: its
measured peak was 71,426,048 bytes in 73 blocks. The tests with a graph of
5,000 records and with growth of the metadata cover collection beyond the
earlier limit of 4,096 blocks, with rollback, retry and complete release.

## Procedure storage

- A procedure's storage (its frame) of at most 128 cells is on the native
  stack.
- A larger frame is one checked allocation, with planned offsets for local
  variables, temporary values and roots. There is no upper limit of 128
  cells.
- Entering such a frame frees pending native blocks and allocates under the
  lock. It does not call the collector, because the collector's own frame
  might be the one being allocated.
- If the allocation fails, `Err` 7 is recorded before the body runs.
- Every exit restores the roots and releases the frame: normal exit, failure,
  and refusal because of call depth.
- The entry function that a managed worker thread runs (its *thunk*) has its
  own fixed root frame. That frame does not depend on the frames of the
  procedure that started the worker.
- The limit of 256 nested calls stays. The runtime does not promise recovery
  when the native stack itself runs out.

Tests: `tests/frame-storage/boundary-check.ps1` and `lifetime-check.ps1`
(large frames, failed allocation and retry, kept roots, depth failure and
recovery, at O0 and O2). Results:
[`../compiler/FLOATING-POINT.md`](../compiler/FLOATING-POINT.md).

## Moving references between roots

Generated code publishes the exact live managed slots of a frame before any
safe point. References move between roots only through these runtime
operations:

```
ube.managed.root.push(ctx, frame, base, layout, repeatCount) -> void
ube.managed.root.pop(ctx, frame) -> void
ube.managed.root.restore(ctx, sentinel) -> void
ube.managed.load(ctx, source, destinationRoot) -> identity
ube.managed.store(ctx, destinationRoot, identity) -> void
ube.managed.return(ctx, identity) -> void
ube.managed.take(ctx, destinationRoot) -> identity
ube.managed.discard(ctx) -> void
ube.managed.publish.range(ctx, destination, layout, count) -> void
```

| Operation | Does |
|---|---|
| `root.push`, `root.pop` | Register and remove one root frame |
| `root.restore` | Pops every frame down to the sentinel and gives up the private candidates of each. It allocates nothing. |
| `load` | Reads the identity with an atomic acquire load, then stores it with an atomic release store into a root that is already registered, before it returns |
| `store` | Stores an identity with a release barrier. The identity must already be rooted. |
| `return` | Puts the result in the thread's return handoff before the frame is cleaned up |
| `take` | Reads the handoff with an atomic acquire load, stores it with an atomic release store into the destination root, then clears the handoff |
| `discard` | Clears a result that the caller ignores |
| `publish.range` | Makes a finished range of values visible; see below |

None of these operations polls for a collection, allocates or calls UBE
code. A collection therefore cannot stop a thread in the middle of a
transfer.

- A callee's result stays in the return handoff until the caller has stored
  it in its own root. No poll may happen while a reference is in no root.
- A caller takes a successful `String` result at once, before any further
  call or safe point. A failed call clears the handoff.
- A result that is ignored still has to be discarded. This also holds for the
  result of a `Function` started as a worker.
- Every exit of a procedure removes its frame and its temporary roots:
  normal exit, failure, error handler and cancellation.

### Publishing arrays and records

- Resizing or copying a typed array first completes the private storage. It
  then calls `ube.managed.publish.range(ctx, destination, layout,
  elementCount)` and only then installs the descriptor. The operation gets
  the exact layout of the initialized storage and the element count, and
  runs a release fence. The layout tells managed cells from number cells.
- Arrays and copies that hold only numbers skip this step.
- Scalars and records are published with `ube.managed.store` for each exact
  managed offset.
- Managed loads, stores and copies of aggregates keep exact ownership across
  each step that cannot be interrupted.

Before the compiler chooses between a raw copy and a managed copy, it checks
the facts it uses: the type identity (scalar or named type), the element
width, the exact number of references, and that the offsets are in order and
inside the layout of the finished declaration. Facts that do not agree are
rejected. This is not a general LLVM parser and no proof against arbitrary
edits of the compiler source.

## Threads

- A thread registers with the runtime before it runs any UBE code.
- The roots of a new worker cover the whole time from before the native
  thread is created, through publication, until its frames are registered.
- A worker record holds a lasting root for the captured values. It is
  installed before `CreateThread` and removed after the worker's source
  frames.
- Before a native wait or a call into foreign code, the thread publishes the
  arguments it keeps and leaves the running state. On the way back it passes
  a gate before it reads managed memory.
- No thread parks at a safe point while it holds a heap lock, a stripe lock
  or a registry lock.

## The collector as a callback

- Each program that uses managed memory gets its checked collector entry
  before any initialization code runs. The allocation code calls it
  indirectly. The runtime contains no graph algorithm of its own.
- A program without managed support has no unresolved collector symbol.
- How the collector is found and linked: [support-linkage.md](support-linkage.md).
- The callback saves the caller's `Err` and source call depth and runs with
  its own limited call depth. When it returns, the call depth is always
  restored. `Err` is restored only when the caller did not ask for the
  collection's error to be reported (shutdown asks for it; a collection
  started because memory is short does not).
- The source frames that are paused stay exactly rooted the whole time.
- A used-up source call depth must not stop the collector from starting or
  from ending its round. The call-depth checks of ordinary private source
  procedures stay.
- The cleanup intrinsics never count against the source call depth.

## Shutdown

1. Shutdown is refused while owners, resources or workers are active.
2. The global roots are removed and the collector runs.
3. If freeing fails, the installed state stays, and shutdown can be tried
   again.
4. When no managed value is left, the state is detached and handed to the
   normal native release. If that release fails, its accounting charge is
   kept for a later try.

## Text storage operations

`std-lib/src/portable/TextPrimitives.bas` declares the operations that
library code uses on the storage of a `String`. How library code uses them is
in [`../std-lib/TEXT.md`](../std-lib/TEXT.md).

General rules:

- No operation gives out a pointer, and none decodes Unicode in native code.
- A `String` parameter or result stays exactly rooted for the whole
  operation.
- Success leaves `Err` unchanged.
- An operation that returns `Boolean` does not make the statement fail. The
  library wrapper around it raises the error where the language needs one.

| Role | Rule | On failure |
|---|---|---|
| `Text.ByteLength`, `Text.ScalarLength` | Read the two fixed lengths. Zero for the empty text. | |
| `Text.ReadByte` | The index is an offset in the packed bytes and starts at zero. | Invalid offset: `False`, `Err` 9, output unchanged |
| `Text.Create` | Takes the byte count and the scalar count that the UBE algorithm found by checking the whole text as UTF-8. Zero and zero succeeds with candidate 0. Storage that is not empty is filled with zeros, charged to the common allocator and attached to the roots of the current frame before the call returns. | Negative count, more scalars than bytes, or exactly one count zero: `False`, `Err` 5. No memory after collection and one more try: `False`, `Err` 7, output unchanged |
| `Text.WriteByte` | The owner of the candidate must write every byte before publishing. | Outside the bounds: `False`, `Err` 9. Wrong candidate, wrong thread or already published: `False`, `Err` 5 |
| `Text.CandidateInfo`, `Text.ReadCandidateByte` | Read the counts and one byte of a candidate that the calling thread owns. | |
| `Text.Publish` | Bound to the library procedure `TextPublication.Publish`, which checks the UTF-8 and the scalar count and then calls `Text.Commit`. | See `../std-lib/TEXT.md` |
| `Text.Commit` | Stores the finished candidate into the rooted destination through the store operation, then removes the candidate's root. It allocates nothing and starts no collection. Zero stores the empty text. It does not check the bytes; that is the duty of the UBE code that built them. Only installed managed support may bind it. | Destination and candidate unchanged |
| `Text.Abandon` | Removes the root of an owned, unpublished candidate. Succeeds for zero. A later collection frees the storage. | |

Leaving a frame in the ordinary way also gives up the candidates that are
still private, so a helper that failed cannot leak roots.
