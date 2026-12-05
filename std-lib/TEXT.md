# String values and the `Text` module

This document describes how the library stores and handles `String` values
today. What a `String` means in the language is defined by
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md): as in VB6.

## Storage

- A `String` is stored as UTF-8 bytes together with two counts: the number of
  bytes and the number of Unicode scalar values (character codes).
- Stored text is never changed in place. An operation that gives a different
  text makes new storage.
- Assignment and `ByVal` passing give the receiver its own value. A program
  does not allocate or free the storage of a `String`.
- The empty text has no storage.
- Comparison looks at the text, not at where it is stored.
- The compiler links the collector into every program that uses managed
  values. Nothing has to be installed separately. See
  [`../runtime/managed-memory.md`](../runtime/managed-memory.md).

Strings can be literals, variables, fields of a `Type`, array elements,
parameters, results, and values captured for a new thread.

## Public procedures of `Text`

```vb
Public Function Length(ByRef Value As String) As LongLong
Public Function FromUtf8(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Count As Long) As String
Public Sub ToUtf8(ByRef Value As String, ByRef Result() As Byte)
```

| Procedure | Does |
|---|---|
| `Length` | Returns the number of Unicode scalar values. A zero character counts as one. |
| `FromUtf8` | Makes a `String` from `Count` bytes starting at `Offset`. It copies the bytes first and then checks them as strict UTF-8. Zero characters and a byte-order mark are kept. Malformed UTF-8 is rejected. |
| `ToUtf8` | Stores the UTF-8 bytes in `Result` as an independent array with lower bound zero. `Result` is replaced only after everything succeeded. |

| Failure | `Err` |
|---|---:|
| Negative count | 5 |
| No memory | 7 |
| Span outside the array | 9 |
| Malformed UTF-8 | 13 |

Success leaves `Err` unchanged. A failed call returns nothing, so the variable
that was being assigned keeps its old value
(`../lang-doc/language-spec.md` section 3.4).

## Procedures the compiler calls

The compiler calls these procedures of `Text` for the operators and
conversions of the language:

| Procedure | Used for |
|---|---|
| `Concat(Left, Right) As String` | Joining two strings |
| `CompareBinary(Left, Right) As Long` | Comparing two strings by their character codes |
| `FromInteger(Value As LongLong) As String` | A whole number as text |
| `FromBoolean(Value As Boolean) As String` | A `Boolean` as text |
| `ShownFloating(Bits, BitWidth) As String` | A `Single` or `Double` as text, as VB6 shows it: at most 15 digits (7 for a `Single`), the decimal sign of the system, and a zero before the decimal sign of a number below 1 |
| `ToInteger(Value, Minimum, Maximum) As LongLong` | Text as a whole number, as VB6 reads it |
| `ToBoolean(Value) As Boolean` | Text as a `Boolean`, as VB6 reads it: the words `True` and `False`, or a number, which is `True` unless it is zero |
| `ToFloating(Value, BitWidth) As LongLong` | Text as a `Single` or `Double`, as VB6 reads it |

`ToInteger`, `ToBoolean` and `ToFloating` use the decimal and grouping signs
of the regional settings. A whole number is rounded to the nearest; a value
exactly halfway goes to the even number. Record:
[`../compiler/tests/text-number/README.md`](../compiler/tests/text-number/README.md).

Two more procedures write a floating-point number:

| Procedure | Gives |
|---|---|
| `FromFloating(Bits, BitWidth) As String` | The shortest decimal text that reads back as the same value. Negative zero is written `-0`. |
| `PlainFloating(Bits, BitWidth) As String` | The digits of `ShownFloating`, with a full stop whatever the system says and no zero before it. This is the form of `Str` and of `Write #`. |

A floating-point value is passed as a `LongLong` that holds its IEEE bits;
`BitWidth` is 32 or 64.

`Single` and `Double` hold finite values only. Reading text fails with `Err`
13 for malformed text and for spellings of infinity or NaN, and with `Err` 6
for a finite value that is out of range. The algorithms are in the modules
`BinaryFloat`, `BinaryFloatValues`, `BinaryFloatText`, `BinaryFloatMath` and
`BinaryFloatPower`. Exact spellings, rounding and test records:
[`../compiler/FLOATING-POINT.md`](../compiler/FLOATING-POINT.md).

## Building a `String` byte by byte: `TextPrimitives`

Library code can build a `String` from bytes it produces itself. A text under
construction is a *candidate*. A candidate handle is a checked identity, not a
memory address.

| Procedure | Role | Does |
|---|---|---|
| `ByteLength(Value) As LongLong` | `Text.ByteLength` | Number of bytes of a `String` |
| `ScalarLength(Value) As LongLong` | `Text.ScalarLength` | Number of Unicode scalar values of a `String` |
| `TryReadByte(Value, Index, Result)` | `Text.ReadByte` | Reads one byte of a `String` |
| `TryCreate(ByteCount, ScalarCount, Candidate)` | `Text.Create` | Makes a candidate with room for `ByteCount` bytes |
| `TryWriteByte(Candidate, Index, Value)` | `Text.WriteByte` | Writes one byte of a candidate |
| `TryCandidateInfo(Candidate, ByteCount, ScalarCount)` | `Text.CandidateInfo` | Reads the two counts of a candidate |
| `TryReadCandidateByte(Candidate, Index, Value)` | `Text.ReadCandidateByte` | Reads one byte of a candidate |
| `TryPublish(Destination, Candidate)` | `Text.Publish` | Turns the candidate into the `String` `Destination` |
| `TryAbandon(Candidate)` | `Text.Abandon` | Gives up a candidate |

All `Try` procedures return `Boolean`.

- Reading and writing need a candidate that is not yet published and belongs
  to the calling thread. A candidate that was published or abandoned, or that
  belongs to another thread, is rejected.
- `TryPublish` checks, in library code (`TextPublication.Publish`), that the
  bytes are strict UTF-8 and that the scalar count is right. Only then is
  `Destination` changed.
- A wrong encoding or a wrong count records `Err` 13 and leaves both
  `Destination` and the candidate unchanged. The caller can repair the bytes
  and try again.
- After a successful `TryPublish` the text can no longer be written through
  the candidate.
- The role `Text.Commit` stores a candidate without these checks. Only
  installed managed support may use it. An ordinary copy or a renamed
  declaration does not get it. See
  [`../runtime/support-linkage.md`](../runtime/support-linkage.md).

The exact rules of each role are in
[`../runtime/managed-memory.md`](../runtime/managed-memory.md).

## `Memory.CollectGarbage`

```vb
Public Intrinsic Function CollectGarbage() As Boolean
```

Runs a full collection now and waits for it. It returns `True` when managed
storage was freed and `False` when there was nothing to free.

The runtime also collects by itself when memory is short, and then tries the
allocation once more. A value stays alive as long as it can be reached. This
includes values captured for a thread that is still running, and old array
storage that an element passed `ByRef` still uses.

## Not built

Fixed-length `String`, `Currency`, `Decimal`, `Like` and comparison that
ignores case, and the VB6 string functions such as `Len`, `Mid`, `Left` and
`InStr`. They are defined by VB6 (`../lang-doc/language-spec.md` section 6);
the procedures above do not replace them.

## Records

- Tests: [`../runtime/tests/managed-text/README.md`](../runtime/tests/managed-text/README.md)
- Runtime side: [`../runtime/managed-memory.md`](../runtime/managed-memory.md)
- Collection contract: [`../lang-doc/managed-memory.md`](../lang-doc/managed-memory.md)
