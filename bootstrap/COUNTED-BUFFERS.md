# `Array.Length` and `Memory.CopyBytes` in the bootstrap

The bootstrap supplies two operations on arrays that the standard library
cannot write in UBE itself. The library declares each of them as an
`Intrinsic` procedure (`../lang-doc/language-spec.md`, section 3.3). They work
on the arrays described in [AGGREGATES.md](AGGREGATES.md) and allocate no
memory.

## Declaring an intrinsic

An `Intrinsic Function` has three parts and no body:

1. the function header;
2. one line `Attribute ProcedureName.UBE_Primitive = "Role"`;
3. `End Function`.

- The parser keeps the source position of the attribute, the procedure name it
  gives and the role.
- The binder checks the procedure name, the role, the result type and every
  parameter before it accepts the declaration.
- Names and roles are compared without regard to case.
- The role belongs to the declaration, not to its name. An ordinary function
  with the same name as an intrinsic behaves as an ordinary function.
- An intrinsic may have any name and may be called with a module qualifier.
- Rejected with a diagnostic: an attribute on an ordinary procedure, a missing
  or repeated attribute, an attribute that names another procedure, a wrong
  signature and an unknown role.
- The entry procedure of an executable cannot be an intrinsic. In a library a
  procedure named `Main` has no entry role and follows the ordinary rules.

| Role | Required signature |
|---|---|
| Array.Length | Function(ByRef Values() As T) As Long |
| Memory.CopyBytes | Function(ByRef Source() As Byte, ByVal SourceStart As Long, ByRef Destination() As Byte, ByVal DestinationStart As Long, ByVal Count As Long) As Boolean |

`T` is one concrete scalar or record type written in the declaration. There is
no generic syntax.

## What the operations do

`Array.Length` reads the descriptor of the array and returns its number of
elements. The lower bound and the size of an element do not matter.

`Memory.CopyBytes` copies `Count` bytes.

- `SourceStart` and `DestinationStart` count bytes from the first stored
  element of each array, whatever its lower bound is. (A `Byte` is stored in
  one 64-bit cell. The starts count `Byte` values, not memory bytes.)
- Both complete ranges are checked before anything is written.
- A count of zero is accepted, also with a start at the end of the array.
- When the two ranges overlap, the copy runs forwards or backwards so that the
  original source bytes arrive.
- It allocates nothing, calls no C runtime function and does not change either
  descriptor.

| Outcome | Result | `Err` |
|---|---|---|
| Copied | `True` | unchanged |
| `Count` is negative | `False` | 5 |
| A start or a range is outside its array | `False` | 9 |

When the result is `False`, the destination is unchanged.

`False` is an ordinary `Boolean` result. The call itself has succeeded: the
statement is not abandoned and no `On Error` handler is entered. A failure
while an argument is evaluated or converted is a failed statement as usual
([LOWERING.md](LOWERING.md)).

## Use in the library

`../std-lib/src/portable/BufferPrimitives.bas` declares the two intrinsics for
`Byte` arrays. `AppendBytes` in `../std-lib/src/portable/ByteBuffers.bas` is
an ordinary function built on them. It checks the used length against the
capacity, calls the copy, and stores the new used length only after the copy
succeeded. When the append cannot be done it raises an error, so the caller's
statement fails. The decision to raise is made in UBE source, not in the
bootstrap.

## Verification

The gate `tests/counted-buffers` ran UBECore source with renamed intrinsic
declarations, ordinary functions with the same names, several bounds,
overlapping copies, invalid ranges, an `Err` value set before the call, error
handlers and the append, at O0 and O2. The gate folder has been removed; the
recorded runs are in [RECORDS.md](RECORDS.md).
