# Decoding and encoding one Unicode scalar value

A *Unicode scalar value* is one character code: any value from U+0000 to
U+10FFFF except the surrogates U+D800 to U+DFFF. The module `Utf8` converts
one scalar value from and to UTF-8 bytes:

```vb
Public Function TryDecodeScalar(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Length As Long, ByRef Scalar As Long, ByRef ByteWidth As Long) As Boolean
Public Function TryEncodeScalar(ByVal Scalar As Long, ByRef Destination() As Byte, ByVal Offset As Long, ByRef ByteWidth As Long) As Boolean
```

Both are ordinary UBE functions. They return `True` on success and `False`
otherwise. `False` does not make the calling statement fail and does not jump
to an `On Error` handler.

## Common rules

- The arrays must have lower bound zero.
- Nothing is done implicitly: no `String`, no `Variant`, no regional setting,
  no removal of a byte-order mark, no terminator, no Unicode normalization.
- U+0000 is an ordinary scalar of one byte.
- Accepted: every scalar value, including noncharacters.
- Rejected: overlong encodings, invalid continuation bytes, surrogates,
  truncated sequences and values above U+10FFFF.
- Success leaves `Err` unchanged.
- The functions allocate nothing. They do not change the bounds of an array or
  any byte outside the sequence.

## `TryDecodeScalar`

Reads exactly one scalar at `Offset`. `Length` is the number of bytes of
`Bytes` that are in use; it may not be larger than the array. Checking is done
by `Utf8.TrySequenceWidth` (see [README.md](README.md)).

| Result | Effect |
|---|---|
| `True` | `Scalar` holds the value and `ByteWidth` its width, 1 to 4 |
| `False` | `Scalar` and `ByteWidth` are unchanged |

| Cause of `False` | `Err` |
|---|---|
| Malformed encoding, or `Offset`/`Length` outside the bytes in use | unchanged |
| Lower bound not zero, or an indexed access that failed | 9 |

`Scalar` and `ByteWidth` must be two different variables.

## `TryEncodeScalar`

Writes the shortest UTF-8 sequence for `Scalar` at `Offset`. It writes only
after it has checked the scalar, the whole destination span and the lower
bound.

| Result | Effect |
|---|---|
| `True` | `ByteWidth` holds the number of bytes written, 1 to 4 |
| `False` | `Destination` and `ByteWidth` are unchanged |

| Cause of `False` | `Err` |
|---|---|
| Invalid scalar, invalid offset, or not enough room | unchanged |
| Lower bound not zero, or an indexed access that failed | 9 |

## Threads

The functions hold no shared state. Calls that use different arrays and
different output variables may run at the same time. The caller must keep the
source bytes unchanged during decoding and must be the only user of the
destination span during encoding. Another thread that reads without a lock
may see the outputs of one call change one after the other.

## Records

The test and its results are in
[tests/unicode-scalars/README.md](tests/unicode-scalars/README.md).
