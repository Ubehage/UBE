# Reading files as bytes

This document covers opening, reading and closing a file through the
intrinsic procedures of `FilePrimitives`, the `Failure` values of all file
operations, and the whole-file helpers of `FileBytes`. Creating, writing and
flushing are in [FILE-OUTPUT-CONTRACT.md](FILE-OUTPUT-CONTRACT.md).

A program normally uses the VB6 file statements instead (`Open`, `Get`,
`Print #` and so on). They are built on these procedures by the module
`NumberedFiles`.

## Declarations

```vb
Public Intrinsic Function TryOpen(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Token As Long, ByRef Length As Long, ByRef Failure As Long) As Boolean
Attribute TryOpen.UBE_Primitive = "File.TryOpen"

Public Intrinsic Function TryRead(ByVal Token As Long, ByRef Destination() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef ReadCount As Long, ByRef Failure As Long) As Boolean
Attribute TryRead.UBE_Primitive = "File.TryRead"

Public Intrinsic Function TryClose(ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryClose.UBE_Primitive = "File.TryClose"

Public Intrinsic Function SetError(ByVal Number As Long) As Boolean
Attribute SetError.UBE_Primitive = "Error.Set"
```

The role in the `Attribute` line selects the operation. The procedure name
does not.

## Common rules

- Every file procedure returns `Boolean`. `False` does not make the calling
  statement fail and does not jump to an `On Error` handler.
- Success sets `Failure` to zero and leaves `Err` unchanged.
- A failure sets `Failure` and records the `Err` number of the table below.
- A path is a `Byte` array of strict UTF-8 with no zero byte. It is not
  normalized and its case is not changed. A path may be at most 4,096 bytes.
- File contents are bytes. Nothing interprets them.
- On Windows the wide-character file functions are used, and only regular
  disk files are accepted.
- The output variables of one call must be different variables, and must not
  lie inside an array that the call uses. This is checked before any output
  is changed, so a wrong call cannot overwrite a live token.

## Tokens

A *token* is the number that stands for one open file. Whoever holds the
token owns the file and must close it.

- A token is positive. Tokens are given out in rising order and are never
  used twice. A token is not a memory address or an operating-system handle.
- A token is valid only in the execution context (the running program) that
  owns it.
- Copying the number does not make a second owner.
- The table of open files grows when it is full. The only limits are memory
  and the operating system. When the table cannot grow, the open fails with
  `Failure` 8 before a file is opened. See
  `../runtime/tests/open-resources/README.md`.
- Two calls that use the same token at the same time: one of them fails with
  `Failure` 13. Calls on different tokens do not wait for each other during
  file input and output.

## `TryOpen`

- `Token` must be zero and `MaximumBytes` must not be negative.
- The runtime reserves the entry in the table of open files, and allocates
  the packing block, before it asks the operating system for the file handle.
  A lease is reserved in the same order.
- The 64-bit size of the file is compared with `MaximumBytes` before a token
  is given.
- Success: `Token` is positive and `Length` is the size.
- Failure: `Length` is zero and `Token` is normally unchanged.
- One exception: the file was opened, then rejected, and closing it failed.
  The call then returns `False` with `Failure` 7 and stores the live token,
  so that the caller can try to close again. A rejected open never loses a
  handle.

## `TryRead`

- `Start` counts from the first element of `Destination`, whatever its lower
  bound is.
- `Count` must be from 0 to 65,536, and `Start` plus `Count` must fit in
  `Destination`. This is checked before the read.
- Success: `ReadCount` bytes were stored, from 0 to `Count`. Fewer than
  `Count` but more than zero is normal progress. Zero means end of file. The
  other bytes of `Destination` are unchanged.
- Failure: `Destination` is unchanged and `ReadCount` is zero.
- `Count` zero checks the token and the span and does not read.
- No other code may change `Destination` during the call.

## `TryClose`

- `Token` zero succeeds and does nothing.
- A token that is old or belongs to something else fails safely.
- Success sets `Token` to zero and frees the storage of the open file.
- If the operating system fails to close, the token stays valid and the
  caller still owns the file. The caller can try again.
- Open files are never closed silently. Disposing of the program's context
  fails (returns `False`) while a file is still open. See
  `../runtime/tests/open-resources/README.md`.
- Code that is going to call `Err.Raise` must close its files first.

## `SetError`

`SetError(Number)` records `Number` in `Err` and returns `False`. It does not
make the statement fail. A number that is not positive records `Err` 5.

Library code uses it to put the first error back after cleanup: it saves
`Err.Number`, closes the file, and calls `SetError` with the saved number.

## `Failure` values

The names are constants of the module `FileFailures`.

| `Failure` | Name | Meaning | `Err` |
|---:|---|---|---:|
| 0 | `Success` | Success | unchanged |
| 1 | `InvalidRequest` | Invalid argument, or an output that overlaps another argument | 5 |
| 2 | `InvalidPath` | Invalid path | 5 |
| 3 | `OpenFailed` | The file could not be opened, or its size could not be read | 57 |
| 4 | `TooLarge` | The file is larger than `MaximumBytes` | 6 |
| 5 | `ReadFailed` | A read failed | 57 |
| 6 | `PrematureEnd` | The file ended too early. Reported by `FileBytes`. | 57 |
| 7 | `CloseFailed` | The file could not be closed. The caller still owns it. | 57 |
| 8 | `AllocationFailed` | No memory, or the table of open files could not grow | 7 |
| 9 | `InvalidToken` | The token is invalid, old, or belongs to something else | 5 |
| 10 | `Cancelled` | Reserved for cancellation | 5 |
| 11 | `InputGrew` | The file grew while it was read. Reported by `FileBytes`. | 57 |
| 12 | `MissingArgument` | Reserved for a missing program argument (`Process.TryArgument`, not built) | 5 |
| 13 | `OwnerBusy` | The token is in use by another call | 5 |
| 15 | `WriteFailed` | A write failed | 57 |
| 16 | `FlushFailed` | A flush failed | 57 |
| 20 | `FileInUse` | The file is open somewhere else in a way that does not allow this use | 70 |

## Byte packing

A `Byte` element of an array takes one 64-bit cell in memory. The operating
system needs packed bytes. The runtime therefore copies through a temporary
buffer of 65,536 bytes per open file, charged as 69,632 bytes with header and
page rounding. The buffer is reused for every chunk. Bytes that were read are
copied into the caller's array only after the read succeeded.

## `FileBytes`: whole files

`FileBytes` is ordinary UBE code on top of the procedures above.

```vb
Public Function TryReadAllBytes(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Result() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
Public Function TryReadOpenBytes(ByVal Token As Long, ByVal Length As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean
Public Function TryReadOpenBytesCancellable(ByVal Token As Long, ByVal Length As Long, ByRef Result() As Byte, ByRef Failure As Long, ByRef WasCancelled As Boolean) As Boolean
Public Function TryClosePreservingError(ByRef Token As Long, ByRef Failure As Long) As Boolean
```

Limits:

| Limit | Value |
|---|---:|
| Largest file read | 1,048,576 bytes |
| Largest single read or write request | 65,536 bytes |
| Longest path | 4,096 bytes |

`TryReadAllBytes`:

1. Lowers `MaximumBytes` to 1,048,576 when it is larger, and opens the file.
   `Token` must be zero on entry.
2. Reads in requests of at most 65,536 bytes and accepts partial progress. A
   read that makes no progress is `Failure` 6 with `Err` 57.
3. Tries to read one more byte. If there is one, the file grew: `Failure` 11
   with `Err` 57.
4. Closes the file.
5. Only then stores the bytes in `Result`, as an independent array.

A failure leaves `Result` as it was. The first error stays in `Err` through
the close. If the close failed, `Token` still holds the open file and the
caller must close it.

This is not a snapshot of the file: another program can change bytes during
the read without changing the length, and that is not detected.

`TryReadOpenBytes` reads `Length` bytes from a file that is already open and
stores them in `Result` only when all were read. The caller keeps the token.
`TryReadOpenBytesCancellable` does the same and stops between requests when
the thread has been asked to stop; it then returns `False` with
`WasCancelled` set. A read that is waiting inside the operating system is not
interrupted.

`TryClosePreservingError` closes once. If `Failure` already held a failure,
that failure and the `Err` number from before the close are kept.

## Records

Scope and test records: [bootstrap/FILE-IO.md](../bootstrap/FILE-IO.md),
`../bootstrap/tests/file-io/README.md` and
`../bootstrap/tests/source-storage/README.md`.
