# Native lowering written in UBE

This document describes the lowering code of the UBE-written compiler, in
`../compiler/src/`. It is the UBE counterpart of the VB6 emitter that
[LOWERING.md](LOWERING.md) describes, and it must give the same observable
behaviour: the values, call form, error flow and limits there apply here
unless this document says otherwise. Only the behaviour must match, not the
IR text: the two emitters may number and structure their output differently.
Procedure bodies written by the VB6 emitter are never copied into the output
of this one. Where the VB6 emitter differs from the language definition, the
language definition wins.

The language rules are in `../lang-doc/language-spec.md`. Source-level
debugging is not built: the source comments in the IR are not LLVM debug
metadata.

## The emission boundary

```vb
NativeCompilation.TryEmit(Bytes, Tokens, Nodes, Modules, Counts, PackageName,
    IsExecutable, Catalog, RuntimeText, Stage, WorkerCount, Token, Ranges,
    State, Diagnostic) As Boolean
```

The compiler's driver (`CompilationRequest`) calls this function.

- The project arrays use the `ProjectSyntax` records.
- `State` is a `NativeEmission.EmissionState`.
- `Diagnostic` is a `DeclarationBinder.BindingDiagnostic`.
- `IsExecutable`, `WorkerCount` and `Token` are passed `ByVal`. All other
  arguments are `ByRef`.
- `Catalog` and `RuntimeText` are the template catalog and the runtime text.
  The caller supplies them.
- `Stage` is the path of the private stage folder. Each worker writes its
  part of the output to its own file there.
- `WorkerCount` is the number of workers, from 1 to
  `NativeCompilation.MaximumWorkers` (2).
- `Ranges` holds one `NativeCompilation.RangeResult` for each worker.
- `Token` is an open, private output file. The caller owns it.

What `TryEmit` does:

1. `NativeLowering.TryInitialize` sets up the writer.
2. `NativeLowering.TryPrepare` works out the declarations, expressions,
   primitive roles, layouts and plans again, into private arrays. It does not
   trust symbols or role numbers handed in by a caller.
3. `NativeLowering.TryBegin` writes the start of the output. The constant
   texts and the library declarations follow.
4. Each worker emits its range of symbols with `NativeLowering.TryEmitRange`.
   With one worker this runs in the calling thread. With more, each worker is
   a thread started with `CallNew`. The parts are then appended to `Token` in
   symbol order.
5. `NativeLowering.TryEndWithContext` writes the end of the output. On
   success the writer has finished and flushed.

`NativeLowering.TryEmit` does the same steps in one thread, without `Stage`,
`WorkerCount` and `Ranges`. Nothing in `../compiler/src/` calls it.

What `TryEmit` does not do: it does not close the token, compile the IR or
publish a file.

On failure the diagnostic and the writer's failure state say what went wrong.
The owner of the token must discard the partly written output. If closing the
token fails, the owner keeps it, so that the close can be tried again without
losing the first error.

Each compilation owns its work arrays, planner state and output counters.
There is no global "current project", "current procedure" or "current output".

## Modules

| Module | Responsibility |
| --- | --- |
| `NativePlanning` | Context offsets, frame admission, result identities, scope links in source order, pin slots and initialization dependencies. |
| `NativeEmission` | Work budget of the compilation, SSA and block counters of each procedure, failure sites and the guards on call results. |
| `NativeValues` | Checked scalar conversions, arithmetic and normalized `Boolean` results. |
| `NativeStorage` | Addresses, descriptor capture, pin lifetime, record snapshots and storage clean-up. |
| `NativeExpressions` | References, arguments, calls and operators in source order, and the trusted `Err` operations. |
| `NativeControl` | Statements, labels, `If` and `Do` flow, and where a failed construct continues. |
| `NativeFrames` | Signatures, entry allocations, handler state of each call, recursion guard, dispatch, returns and module initialization wrappers. |
| `NativeContext` / `NativeIntrinsics` | Context and entry definitions of the project, and the wrappers selected by checked primitive identity. |
| `LLVMWriter` / `LLVMFormat` / `LLVMTemplates` | Bounded streaming, number formatting and the fixed ASCII fragments. |

These modules work on the private facts of `TryEmit`. They are not checked
interfaces for plans built somewhere else.

- `BeginFunction` resets the counters and control state of a procedure. It
  keeps the work budget of the compilation.
- A source statement has the label `b<node-id>`. `b0` is the successful
  return. Other labels are numbered above the node count of the project.
- For each node, arrays record the procedure that owns it and where execution
  continues after a failure. The error number is never used to find that.
- All handler cells and all temporary cells for `ByRef` expressions are
  allocated in the entry block of the procedure.
- Each statement writes an IR comment with its module, node, line and column.
  Compiler diagnostics keep the original source position.

## Writing the output

- `LLVMWriter` streams through a 65,536-byte buffer into the caller's token,
  with `FileBytes.TryWriteByteRange`. That helper handles partial writes
  without flushing after every fragment. The writer flushes once, at the end.
- `ByteText` formats exact signed decimal numbers, including the smallest
  `LongLong`.
- The writer counts bytes and lines in checked `LongLong` values. Both bytes
  of a CRLF count as bytes, and each line feed ends one line. There is no
  fixed size limit on the output.
- The writer checks a complete fragment before it takes any of it. After a
  failure it stays failed.
- The fragment being written and the writer's buffer must be two separate
  arrays of the caller.
- The writer never owns or closes the token and never publishes a file.
- Output from a failed run is not usable. The driver closes and discards it,
  keeps the first diagnostic, and publishes only after emission is complete
  and the native result has been checked. An output file from an earlier build
  stays unchanged on any failure.

## Runtime text

The fixed Windows support code is `../compiler/llvm/windows-runtime.ll`.
It is assembled from `../std-lib/src/win-lib/runtime/` by
`../std-lib/tools/build-runtime.ps1` and is no longer compared with the seed's
own copy (separated on 2026-12-05). Everything
else is generated from the project: the context definitions and helpers,
module initialization, the primitive wrappers, the source procedures and the
entry code.

## Planning

`NativePlanning` works on facts that `TryEmit` has already checked. Its result
arrays are work space. The summary counts are valid only after planning has
finished.

A plan holds the context offsets of each module, the frame cell total, the
pin capacity and the result identity. Each node has a pin slot that keeps the
original payload of an indexed element (see [AGGREGATES.md](AGGREGATES.md)).

Dependency analysis starts at the initializers of module variables. It
follows the calls and variable reads they can reach. A possible initialization
cycle between modules is rejected. Recursion inside one module is bounded by
marking what has been visited.

| Limit | Value |
|---|---|
| Work steps of dependency visits | 10,000,000 |
| Work steps of aggregate emission scans | 10,000,000 |
| Parameters of one procedure | 64 |
| Storage cells in one context | 65,536 |
| Active source calls | 256 |

A frame of at most 128 cells is bounded stack storage. A larger frame is
checked heap storage, so 128 cells is not a limit here as it is in the VB6
emitter. The temporaries, snapshot storage and borrow slots of a frame are
counted before emission. The record of this frame storage and its gates is in
[`../compiler/FLOATING-POINT.md`](../compiler/FLOATING-POINT.md).

## Verification

The gate `tests/native-lowering` ran this emitter over the fixtures of the
native, integer, failure-flow, aggregate, dynamic-storage, counted-buffer and
file-I/O gates at O0 and O2. It covered real compiler and library modules,
several source modules, scalar widths and overflow, calls and `ByRef`, `If`
and `Do` flow, every handler and failure case, module initialization, records,
arrays (copy, resize, pins), primitive status results, file progress and
ownership, the frame, parameter and output limits and the recursion guard. Its
controls were changed input, malformed input, allocation, I/O and depth
failures, an unchanged earlier output file, identical output on a second run
and separate contexts.

The gate folder has since been removed. Its commands and results are in
[RECORDS.md](RECORDS.md). The emitter runs in every `--emit-llvm` and
`--build` command of the UBE compiler. The
[self-hosting gate](tests/self-hosting/README.md) gives those commands to the
UBE compiler, and `tools/build-compiler.ps1` runs `--build` on the compiler's
own source.
