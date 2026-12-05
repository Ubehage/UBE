# Arrays that change size in the bootstrap

This document describes dynamic arrays in the bootstrap: declaring them,
resizing and copying them, how long an element address stays valid, and how
their memory is managed. The basic rules for records and arrays are in
[AGGREGATES.md](AGGREGATES.md). The call form and the error flow are in
[LOWERING.md](LOWERING.md). The gate is
[`tests/dynamic-storage`](tests/dynamic-storage/README.md).

## What is accepted

- A dynamic declaration, such as `Dim Values() As Byte`.
- The intrinsic roles `Array.TryResize` and `Array.TryCopy`.
- Assignment of one whole array to another.

The elements are scalars, or records that hold only scalars.

Not accepted: the `ReDim` and `Erase` statements, array fields in a record,
arrays of managed values, records that contain themselves, functions that
return a record or an array, and arrays with more than one dimension.

## Values and shape

- A dynamic array starts empty. Its length is 0 and every index is error 9.
- A whole-array assignment and `Array.TryCopy` give the destination the bounds
  of the source and independent copies of its elements.
- The element type and the rank must match. For records the record type must
  be the same.
- An array declared with fixed bounds can be replaced too. The bounds written
  in a declaration are not part of the type of the array.

Shape at build time and at run time:

- A symbol keeps the bounds of its declaration.
- The binder keeps one fact for the whole project: whether array bounds can
  change. It is set when a resize, copy or move role is declared and when a
  whole array is assigned. When it is set, an index is not checked against
  known bounds at build time.
- At run time every index is checked against the descriptor. No check is left
  out because of bounds known earlier.

## Resizing and copying

| Role | Required signature |
|---|---|
| Array.TryResize | Function(ByRef Values() As T, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean |
| Array.TryCopy | Function(ByRef Destination() As T, ByRef Source() As T) As Boolean |

The roles are declared as intrinsics; see
[COUNTED-BUFFERS.md](COUNTED-BUFFERS.md). `Array.Move`, which gives the
elements of one array to another without copying, is described in
`../std-lib/ARRAY-MOVE.md`.

`Array.TryResize` gives the array `Count` elements with the bounds 0 to
`Count` - 1.

- With `Preserve` true, every element whose index exists both before and
  after keeps its value. All other elements are neutral.
- With `Preserve` false, every element is neutral.
- A count of 0 makes the array empty.

| Outcome | Result | `Err` |
|---|---|---|
| Done | `True` | unchanged |
| `Count` is negative | `False` | 5 |
| The request is larger than can be stored, or memory cannot be allocated after one retry | `False` | 7 |

`False` is an ordinary `Boolean` result: the statement does not fail and no
handler is entered. An ordinary whole-array assignment is different. When its
replacement cannot be made, the statement fails and nothing is stored.

A replacement is prepared completely before the descriptor of the destination
changes. This also holds when an array is copied to itself while the address
of one of its elements is still in use. A failed replacement leaves the old
descriptor and the old payload in place.

## How long an element address stays valid

- When the address of an element or a field has been prepared for a call, it
  stays attached to the storage it was taken from. If a later argument or the
  called procedure replaces the array, writes through that address go to the
  old storage. They do not change the new array.
- A whole array passed `ByRef` refers to the descriptor of the variable. It
  sees a replacement.
- The target of an indexed assignment keeps its storage while the right-hand
  side is evaluated, until the value is stored or the statement is abandoned.

The borrow of the old storage starts when the address is prepared, not when
the called procedure starts. It ends when the call has finished or has been
abandoned, also when a later argument fails. The borrow of an assignment ends
when the value is stored or the statement is abandoned.

Local arrays are released on a normal return, on `Err.Raise`, on every other
failed exit and when their declaration runs again. Module arrays belong to
the execution context and are released when it is disposed. This releases
memory the compiler owns. It does not clean up resources the program owns.

## Representation

The descriptor of four cells is described in [AGGREGATES.md](AGGREGATES.md).

Each separately allocated block has a header with a link in the list of its
context, a count of its owners and borrows, and its charged size.

- Only a block with no owner and no borrow can be freed.
- When an allocation fails, the blocks that can be freed are freed and the
  allocation is tried once more.
- A successful second try leaves `Err` unchanged.
- The payloads hold no managed references and form no cycles.

## Memory and limits

- The number of elements of a dynamic array must fit a `Long`.
- An element that is a record has at most 128 cells.
- Memory is counted in pages of 4,096 bytes. Blocks kept alive only by a
  borrow are counted too.
- There is no fixed limit on the bytes or the number of blocks of a program.
- The payload, the block header and the rounding to pages must fit the
  checked size calculation before anything is allocated.
- When the operating system refuses an allocation, the operation reports
  error 7 as above. The program does not crash.
- The limits of the context, of record layouts and of emission scans still
  apply; see [AGGREGATES.md](AGGREGATES.md) and [LOWERING.md](LOWERING.md).

On Windows, memory comes from `VirtualAlloc` and goes back with
`VirtualFree`, through two small target functions. How their imports are
linked is in [LOWERING.md](LOWERING.md), "Building the executable". Target
details follow
[VirtualAlloc](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc)
and [VirtualFree](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualfree).

The [source-storage gate](tests/source-storage/README.md) covers growth to
large arrays and an injected allocation failure with its retry, at O0 and O2.
