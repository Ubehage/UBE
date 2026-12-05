# File input and output in the bootstrap

This document describes how the bootstrap implements the file primitives of
the standard library on Windows. The contract of the primitives themselves
(signatures, results, failure codes, ownership) is in
`../std-lib/FILE-BYTES-CONTRACT.md` and `../std-lib/FILE-OUTPUT-CONTRACT.md`.
The gate is [`tests/file-io`](tests/file-io/README.md).

The code is in `src/NativeFileRuntime.bas`. It writes the LLVM IR of the file
support code into every generated program. `src/SourceEmitter.bas` connects
each declared file intrinsic to that code.

The bootstrap reads its own input in a different way: `HostFiles.ReadUtf8File`
opens a source file, checks its size, reads the bytes and decodes them as
UTF-8, and `NativeBackend` writes and publishes the output
([LOWERING.md](LOWERING.md)). Generated programs do not use that code.

## Division of work

- The bootstrap supplies the calls to the operating system and the admission
  of resources.
- Loops that continue after a partial read or write, and the decision when to
  publish a file, are ordinary UBE source in the standard library.

## Opening and creating

- `File.TryCreateNew` creates a new file for writing from a counted UTF-8
  path. It fails when the file exists. The opener for reading never gives a
  token that can be written to.
- A path has at most 4,096 UTF-8 bytes.

## Tokens and the registry

A token is the number a program holds for an open file.

- Each execution context has a registry of file owners. It starts with 64
  slots and grows by blocks of 64 as they fill, for as long as there is
  memory (`../runtime/tests/open-resources/README.md`).
- Token numbers come from one counter for the whole process. The counter only
  goes up, and it is changed atomically.
- A token never shows a native address. A token whose file was closed can
  never reach a file opened later.
- A token is valid only in the context that owns it.
- Disposing a context that still has open files fails and does not close
  them.

## Byte transfer

A `Byte` array holds each value in one 64-bit cell
([AGGREGATES.md](AGGREGATES.md)), so it cannot be handed to `ReadFile` or
`WriteFile` directly. Each owner therefore has one scratch buffer of packed
bytes.

| Item | Value |
|---|---|
| Scratch buffer of one owner | 65,536 bytes, allocated once, when the file is opened |
| Charge for its block | 69,632 bytes, with the block header and the rounding to pages |
| One read or write request | At most 65,536 bytes |
| A whole file read at once | At most 1,048,576 bytes |

- The scratch buffer is allocated through the ordinary allocation and retry
  path ([DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md)).
- Opening uses it to convert the path from UTF-8 to UTF-16.
- Reads and writes reuse it. A transfer allocates nothing more.
- The `FileBytes` loops of the library split their work into requests of at
  most 65,536 bytes. This includes the request that follows a short transfer.

## Rules the implementation keeps

- The role signatures and passing modes are checked exactly.
- Each primitive returns a `Boolean` that is usable. `False` does not make
  the statement fail.
- Success leaves `Err` unchanged.
- When clean-up fails after a first failure, the first failure is the one
  reported.
- After a failed close the token still owns the file, so the close can be
  tried again.
- Scalar outputs that overlap each other or an array argument are rejected
  before anything is changed.
- Counts are bounded and every range is checked completely.
- A failed read leaves the destination array unchanged.

## Verification

The [file-io gate](tests/file-io/README.md) counts the real allocations,
native calls and packing and unpacking stores; it does not derive the cost
from file lengths. The 16-check
[source-storage gate](tests/source-storage/README.md) covers, at O0 and O2,
round trips up to 1 MiB, exact chunk boundaries, short progress, rejection of
an oversized request, quota rejection and balanced owners.

Windows API references:
[CreateFileW](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-createfilew),
[ReadFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-readfile),
[WriteFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-writefile).
