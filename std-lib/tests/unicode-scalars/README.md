# Unicode scalar codec gate

This gate checks `Utf8.TryEncodeScalar` and `Utf8.TryDecodeScalar` in
UBECore. They turn one Unicode scalar value (a character number from 0 to
U+10FFFF, without the surrogates U+D800 to U+DFFF) into its UTF-8 bytes and
back. Their signatures and their rules for ownership and errors are in
[UNICODE-SCALARS.md](../../UNICODE-SCALARS.md).

The gate checks these two procedures on bytes only. It does not check
`String` storage or the freeing of memory.

## Test

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File std-lib/tests/unicode-scalars/check.ps1 -CompilerExe <compiler.exe>
```

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`.

Run it once with the seed (the bootstrap executable built by VB6) and once
with a UBE-written compiler that has its LLVM files beside it. Each run does
the following, unoptimized (O0) and optimized (O2):

1. It compiles the `Utf8` module and the program `Probe.bas`, and requires
   that two emissions give the same LLVM text.
2. The program runs 35 groups of checks: known scalars with their expected
   bytes, byte sequences that are not valid, positions outside the array,
   and what a call leaves behind.
   - A failed call leaves its result variables and the bytes around the
     destination unchanged.
   - An error recorded in `Err` before the call is still there after a
     successful call, and after a call that returns `False` for input that
     is not valid.
   - A byte array that does not start at index 0 gives error 9.
3. The program encodes and decodes all 1,112,064 scalar values and writes
   the bytes to a file, a part at a time.
4. The script makes the expected file with the .NET class `UTF8Encoding`,
   which shares no code with UBE, and compares the two files byte for byte.
5. The script changes one input scalar and keeps its expected bytes. The
   changed program must fail in exactly check 3.

The scalars include U+0000 and the noncharacters. No regional settings and
no Unicode normalization take part.

The script prints the temporary folder where it keeps its evidence: a list
of the source files with their hashes, the hash of the compiler, the LLVM
text, the built programs and the output of every process.

## Record

| Compiler | Evidence |
|---|---|
| Bootstrap cf7c9be7 | `ube unicode scalars f621e0e5-196e-4e61-9ac2-adfa0456a7da` |
| The final UBE compiler | `ube unicode scalars 93bbd1ea-ca54-4058-9257-dd3572c2800e` |

Both runs passed at O0 and O2. Later runs of this gate together with the
other gates are recorded in
[`../../../compiler/RECORDS.md`](../../../compiler/RECORDS.md).
