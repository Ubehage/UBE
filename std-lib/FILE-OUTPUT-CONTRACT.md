# Writing files as bytes

This document covers creating, writing and flushing a file through the
intrinsic procedures of `FilePrimitives`. Tokens, paths, the common rules and
the `Failure` values are in
[FILE-BYTES-CONTRACT.md](FILE-BYTES-CONTRACT.md) and apply here too.

## Declarations

```vb
Public Intrinsic Function TryCreateNew(ByRef PathUtf8() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryCreateNew.UBE_Primitive = "File.TryCreateNew"

Public Intrinsic Function TryWrite(ByVal Token As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef WrittenCount As Long, ByRef Failure As Long) As Boolean
Attribute TryWrite.UBE_Primitive = "File.TryWrite"

Public Intrinsic Function TryFlush(ByVal Token As Long, ByRef Failure As Long) As Boolean
Attribute TryFlush.UBE_Primitive = "File.TryFlush"
```

A file opened with `TryOpen` can only be read: `TryWrite` and `TryFlush`
reject it. A file made with `TryCreateNew` can only be written: `TryRead`
rejects it.

## `TryCreateNew`

- `Token` must be zero and the path must be valid.
- It creates a new file. If the path already exists, the call fails and the
  existing file is not emptied or changed.
- A token is given only after the file was accepted.
- If the file was created, then rejected, and closing it failed, the call
  returns `False` with `Failure` 7 and stores the live token, as `TryOpen`
  does.
- If a later write fails, the new file can be left partly written. The
  operation does not promise an all-or-nothing result, replacement of another
  file, undoing, or deletion when the file is closed.

## `TryWrite`

- The whole source span is checked before the file is touched. `Start` and
  `Count` follow the rules of `TryRead`: `Start` counts from the first
  element, and `Count` is from 0 to 65,536.
- `Count` zero checks the token and the span and does not write.
- For a `Count` above zero the runtime makes one write call to the operating
  system.
- Success: `WrittenCount` is from 0 to `Count`. Fewer than `Count` but more
  than zero is progress; the caller must write the rest. Zero is reported as
  it is; a caller that writes a whole buffer must treat it as an error and
  not loop forever.
- Failure: `WrittenCount` holds only what is known to be written, zero when
  nothing is known. What reached the file is not undone.
- `Source` is never changed. No other code may change, resize or free it
  during the call.
- `TryWrite` adds nothing: no line end, no text conversion, no terminator.
  It does not loop over the whole buffer by itself.
- The bytes are packed through the temporary buffer described in
  FILE-BYTES-CONTRACT.md.

## `TryFlush`

- It makes one `FlushFileBuffers` call and does not close the file.
- It does not promise that a replacement is all-or-nothing or that the data
  survives a power loss.

## Failures

| `Failure` | Meaning | `Err` |
|---:|---|---:|
| 15 | Write failed | 57 |
| 16 | Flush failed | 57 |

Success sets `Failure` to zero and leaves `Err` unchanged. After a failed
write or flush the caller still holds the token and must close the file. A
failed close keeps the token (see `TryClose`).

## `FileBytes`: writing a whole buffer

```vb
Public Function TryWriteByteRange(ByVal Token As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef Failure As Long) As Boolean
Public Function TryWriteAllBytes(ByVal Token As Long, ByRef Source() As Byte, ByRef Failure As Long) As Boolean
```

`TryWriteByteRange` writes `Count` bytes from `Start` in requests of at most
65,536 bytes. It accepts partial progress. It does not flush and does not
close.

| Failure | `Failure` | `Err` | Note |
|---|---:|---:|---|
| Invalid `Start` or `Count` | 1 | 5 | Nothing is written. |
| A write made no progress | 15 | 57 | Bytes written before stay in the file. |

`TryWriteAllBytes` writes the whole array with `TryWriteByteRange` and then
flushes. It leaves the file open.

Both return `Boolean` and do not raise an error by themselves. The caller
keeps the token in every case and must close the file, also after a failure.

## Other ways to open a file for writing

`FilePrimitives.TryOpenForWriting` opens a file for writing and creates it
when it does not exist; `NumberedFiles` uses it. Its rules are in the comments
of `src/portable/FilePrimitives.bas`.

The compiler does not publish its executable with `TryCreateNew` alone. It
writes to a staging file and then replaces the destination
(`../bootstrap/tests/output-publication/README.md`).

## Records

`../bootstrap/tests/file-io/README.md` and
`../bootstrap/tests/byte-text/README.md`.
