# file-io gate: counted file input and output

The contracts are [FILE-IO.md](../../FILE-IO.md) for the implementation and
`std-lib/FILE-BYTES-CONTRACT.md` for the primitives.

Run from the repository root:

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/file-io/check.ps1
```

`-BootstrapExe` selects an existing bootstrap; without it the script builds
one with VB6. The script keeps project files, LLVM IR, native executables,
the real files and the output of child processes in the temporary folder it
prints. All child processes have deadlines.

## What the gate checks

The `FilePrimitives` and `FileBytes` source of the standard library runs at
O0 and O2, from the same IR, with inputs that are read at run time. The test
reads the files again on its own and compares the bytes with the exact
expected sequences. A separate executable made with `--build` exercises the
real imports, entry code and disposal. Running it a second time must reject
the exclusive creation and leave the existing file unchanged.

Cases:

- Empty files, all 256 byte values, files of exactly 4096 bytes, UTF-8 paths
  with characters outside the Basic Multilingual Plane, arrays with a lower
  bound that is not zero, partial reads and writes, end of file, zero
  progress, malformed paths, invalid ranges and both wrong access modes.
- Success leaves `Err` unchanged and sets `Failure` again.
- A primitive that returns `False` inside an enabled handler does not enter
  the handler; the result is used as a value.
- A failed read leaves every destination byte unchanged, also after the
  target has written into its private scratch buffer.

Library policy (ordinary UBE source):

- A file that ends too early or has grown is rejected.
- The file is closed before the result is stored. A failure leaves the old
  result unchanged.
- When the result buffer cannot be allocated, `Err` is 7. When the clean-up
  close then fails too, `Err` is 57. The helper must put back the first
  failure (`Failure` 8, `Err` 7) and keep the live token. A caller in source
  tries the close again before it raises.
- A failed close after a rejected open also hands the token back to the
  caller. A later successful close clears it.

Ownership:

- Each scenario requires zero observed allocations and handles after the
  explicit close and the disposal.
- Disposing a context with open files must fail without closing them.
- Two contexts get different tokens and reject each other's tokens.
- A 65th owner is opened, one more than the registry starts with. All owners
  are then released, and a slot is used again with a new token. The block the
  registry grew by must be among the allocations that are gone after
  disposal.
- Calls made by the test harness pass scalar outputs that overlap an array
  descriptor or payload. Such an alias must not change storage or lose an
  owner.

Injected failures: test-only wrappers rename named target functions in a
copy of the emitted IR. On the paths that succeed they call the real
operating-system functions. They control short transfers, a read that fails
after progress, a write that fails after partial progress, zero-byte writes,
a size that changes between queries, allocation retry and exhaustion, and
flush and close failure. No production switch and no replaced source
procedure is used.

Copy cost: counters placed directly after the three volatile stores that move
bytes measure path packing, payload packing and unpacking. Each of the three
places must exist exactly once.

- A normal round trip of 256 bytes packs and unpacks 256 payload bytes.
- Short writes of 7 bytes pack 4810 bytes, because each retry supplies the
  rest of the data again.
- A transfer scenario requires one scratch allocation for each owner and none
  for each transfer.
- An allocation that succeeds on the retry requires two target attempts.
- A changed run-time offset must make the source checks and the counter
  checks fail.

Signatures: wrong signatures are rejected for all seven roles.
`Process.TryArgument` is rejected as unsupported. A declaration with the
arbitrary name `ReadChunk` exercises a role written in mixed case.

The gate does not use up the token counter of the process. It does not test
I/O from several threads, cancellation or atomic publication.

## Recorded result

All 56 groups passed on 2026-11-10 against the VB6-built executable in
`ube project loading 65843f86-7ee9-407b-8748-8d5ad6d40320/build`.
Final retained evidence: `ube file io 71990967-6774-46fe-a1a5-56978319903d`.

The case with the 65th owner was added on 2026-12-02, after that run. Its
runs are recorded in `runtime/tests/open-resources/README.md`.
