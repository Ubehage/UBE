# path-primitives gate: three path operations of the operating system

The loader of the compiler needs three operations from the operating system.
Joining paths, normalizing prefixes, deciding whether a path lies inside a
folder and validating source paths are ordinary UBE code in `WindowsPaths`
(see [windows-paths](../windows-paths/README.md)). The primitives here decide
nothing about containment or publication.

```vb
File.TryFinalPath(ByVal Token As Long, ByRef Destination() As Byte,
                 ByRef Count As Long, ByRef Failure As Long) As Boolean
Path.TryFullPath(ByRef PathUtf8() As Byte, ByRef Destination() As Byte,
                 ByRef Count As Long, ByRef Failure As Long) As Boolean
Path.TryCompareOrdinal(ByRef First() As Byte, ByRef Second() As Byte,
                       ByRef Ordering As Long, ByRef Failure As Long) As Boolean
```

## Inputs

- An input is the complete array, whatever its lower bound is.
- It has at most 4,096 bytes, is strict UTF-8 and contains no NUL.
- `TryFullPath` rejects an empty input. `TryCompareOrdinal` accepts empty
  inputs.

## What each primitive does

| Primitive | Behaviour on Windows |
|---|---|
| `Path.TryCompareOrdinal` | Returns -1, 0 or 1. Uses `CompareStringOrdinal` with case ignored, independent of the user's locale. This is path comparison, not the case folding of UBE identifiers. |
| `Path.TryFullPath` | Lets `GetFullPathNameW` resolve the text of the path. It does not change the current directory. It does not test that the file exists and does not give the physical path. |
| `File.TryFinalPath` | Takes the open file owner `Token`, asks `GetFinalPathNameByHandleW` about that same handle and releases its claim. It does not close, seek or reopen the file. Windows extended prefixes (`\\?\`) are returned as they are; library code normalizes them. |

## Outputs

- A returned path has at most 4,096 UTF-8 bytes, including an extended
  prefix.
- A controlled failure results when the path would be longer, when the
  Windows result needs more than 4,096 UTF-16 units, or when the destination
  array of the caller is too small. A destination array is never resized.
- The first returned byte is stored at the lower bound of the destination.
- On failure the path bytes and `Count`, or `Ordering`, keep their old values.
- A scalar output that overlaps another output, or the descriptor or payload
  of an input or output array, is rejected before anything is changed.
- `TryFullPath` may use the same array as input and output when its capacity
  is enough. Decoding is finished before the result is stored.

## Results

A successful call returns `True`, sets `Failure` to zero and leaves `Err`
unchanged. A call that cannot do its work returns `False`; the statement does
not fail.

| `Failure` | `Err` | Meaning |
|---|---|---|
| 1 | 5 | Invalid input, encoding or capacity |
| 3 | 7 | Allocation failure |
| 5 | 57 | The operating system or the second conversion failed |
| 9 | 5 | `TryFinalPath`: the token is invalid or stale |
| 13 | 5 | `TryFinalPath`: the owner is busy |

An invalid output alias records `Err` 5 without writing through the aliased
`Failure`.

## Memory

Shared target helpers pack and decode counted UTF-8, encode the finished
UTF-16 result before it is stored, and release the scratch buffer and the
claim on the owner. One scratch payload of 36,864 bytes is charged as 40,960
bytes, through the ordinary allocation and retry path. No large stack buffer
is used. All state belongs to the calling context.

The imports `GetFullPathNameW`, `GetFinalPathNameByHandleW` and
`CompareStringOrdinal` are in the import list of the bootstrap. The
compiler's runtime has been separate from the seed's since 2026-12-05
(`std-lib/src/win-lib/runtime/`, assembled by
`std-lib/tools/build-runtime.ps1`).

## Running the gates

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/path-primitives/check.ps1 -BootstrapExe <binary>
rtk proxy powershell -NoProfile -File bootstrap/tests/path-primitives/fault-check.ps1 -BootstrapExe <binary>
rtk proxy powershell -NoProfile -File bootstrap/tests/semantic-storage/check.ps1 -BootstrapExe <binary>
rtk proxy powershell -NoProfile -File bootstrap/tests/llvm-format/check.ps1 -BootstrapExe <binary>
```

`check.ps1` (the source gate) runs at O0 and O2. It compares the exact Unicode
full-path output with an expectation worked out separately on the host. It
checks lower bounds that are not zero, names that differ only in Unicode
case, empty comparisons, malformed UTF-8, unchanged outputs after capacity
and alias failures, the physical spelling of the path of an open owner, and a
later read and close on that same owner with an unchanged file position.

`fault-check.ps1` runs 29 scenarios at both optimization levels, 58 cases.
They check the exact 4,096 input and output limits, rejection of UTF-8 that
grows too long, invalid encoding and NUL, empty and short output capacity,
scalar and array aliases, a failed operating-system call and a failed second
conversion, surrogate output, allocation with retry and quota, identity of
the handle, stale and busy file owners, and a failed comparison and an
invalid comparison result. Each case checks the result, the unchanged source,
destination and count, `Failure`, `Err`, the number of allocations and the
state of the owner. It then repairs the injected condition and requires a
successful second try that leaves the earlier `Err` unchanged. The final
clean-up must dispose the context and leave zero live allocation blocks.

The semantic-storage gate checks all sixteen exact role identities and the
rejected result types, passing modes and element shapes. The llvm-format gate
checks all 119 exact templates and that the generated text is identical.

## Recorded results

Recorded evidence, 2026-11-13 (directories under the user's Local Temp):

- Source gate and bootstrap build: `ube path primitives 0d868d63-27a3-45a4-9e74-2f8aa888b7cd`; binary `build/UBE-Bootstrap.exe`.
- All 58 fault/recovery cases: `ube path primitives 37a15f4d-a9ed-4699-be28-a8b63abf383f`.
- Semantic gate: `ube semantic storage 0648921c-27e1-4117-9d4d-a9390e62d072`; 60 cases and 19,315 assertions at each level, exact negative control 432.
- Formatter gate: `ube llvm format 31281b53-d73d-40e4-a53e-28c8343ecddb`.

The removed `native-lowering` gate ran the same source probe through the UBE
emitter and required that a changed file input fails at exactly assertion 32.
Its records are in [RECORDS.md](../../RECORDS.md).
