# dynamic-storage gate: arrays that change size

The contract is [DYNAMIC-STORAGE.md](../../DYNAMIC-STORAGE.md).

Run from the repository root:

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/dynamic-storage/check.ps1
```

`-BootstrapExe` supplies an existing bootstrap; without it the script builds
one with VB6. The script keeps all generated project files, LLVM IR, native
executables and process output in a new temporary folder.

## What the gate checks

The gate compiles UBE array code and UBECore declarations. It runs the
generated native code at O0 and O2, from the same IR, with an input that is
read at run time (a volatile load). A changed-input control must be rejected:
it alters the bounds the test captured.

The UBE sources in `fixtures/` exercise:

- Empty arrays, resize that preserves the elements whose index exists before
  and after, neutral new elements, copies between different bounds and into
  arrays of unknown shape, and independent records.
- Real UTF-8 bytes and token records, grown and read by source code.
- An element passed as an argument and the array replaced afterwards; the
  array replaced inside the called procedure; the target of an assignment
  taken before the index and the right-hand side are evaluated; and an array
  copied to itself while an element address is in use. Writes through the old
  address leave the replacement unchanged.
- Release of local arrays after a return and after `Err.Raise`, a later
  argument that fails, and release of module arrays when the context is
  disposed.
- Records and arrays passed `ByVal`: the copy is taken before later arguments
  are evaluated, the called procedure changes and resizes only its own copy,
  and the address of a record element stays valid after a replacement. When
  the first or the second copy cannot be allocated, when a later argument
  raises an error and when the call depth is refused, the caller's copies are
  released before execution goes on. The exact number of allocation attempts
  and zero live blocks after disposal are required at O0 and O2.
- A failed `Array.TryResize` or `Array.TryCopy` returns `False` with `Err` 7
  and does not enter a handler. A failed ordinary array assignment enters the
  enabled handler and leaves the old destination unchanged.

Binding checks: exact signatures and record identity are required. A
qualified and an unqualified name of the same record must both bind. An
invalid binding, and a missing or broken import tool, must leave an existing
output file unchanged.

## Injected allocation failures

The test replaces two functions in a copy of the emitted IR:
`ube.target.allocate(i64)->ptr` and `ube.target.release(ptr)->i1`. Only the
definitions are renamed. The replacements call the original functions on the
paths that succeed. The compiler and the bodies of the source procedures are
unchanged, and no failure switch exists in production code.
`ube.context.dispose(ptr)->i1` is observed directly. The shared helper
`../NativeMemory.ps1` supplies the Windows import archive for `VirtualAlloc`
and `VirtualFree`, without a C runtime.

The wrappers count live allocations and require zero after disposal. They
force:

- one allocation failure, where the retry succeeds;
- two failures, which give `Err` 7;
- a limit on live blocks that exists only in the test;
- failed releases, followed by a later disposal that succeeds;
- a test-only limit that accepts fifteen payloads, refuses the sixteenth on
  both allocation attempts, and accepts it after one owner has been released.

Every block must be released at the end.

## Recorded result

The ordinary ByVal extension passed all 55 groups on 2026-11-13, with evidence
in `ube dynamic storage 781e3c89-d268-4f66-b3d3-84f5f4902261`.

## The `-LoweredIR` parameter

`-LoweredIR <file>` makes the script test IR from another emitter instead of
emitting it with the bootstrap. The removed `native-lowering` gate used it to
run 54 execution and binding groups on the same five modules, in the same
order, against bodies written by the UBE emitter. In that mode the check that
the bootstrap emits the same IR twice is left out. The records of that gate
are in [RECORDS.md](../../RECORDS.md).
