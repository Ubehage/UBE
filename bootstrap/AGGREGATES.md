# Records and arrays in the bootstrap

This document describes how the bootstrap handles `Type` records and arrays:
what it accepts, how it stores them and where it stops. Arrays that change
size are described in [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md). The call form
and the error flow are in [LOWERING.md](LOWERING.md).

## Records

A `Type` with fields only defines a record.

- A field is a scalar type or another record. Records may be nested to a
  finite depth.
- Not accepted: a record that contains itself, a field of a managed type, an
  array field, a `Type` with a chosen native representation, and lifecycle
  hooks.
- Fields start neutral (zero).
- Assigning a record copies the whole value. The copy is independent.
- `=` and `<>` compare two records of the same type field by field. Records
  cannot be ordered with `<` or `>`.
- Two record types are different types even when their fields are the same.

## Arrays

- An array has one dimension. Its elements are scalars or accepted records.
- A fixed declaration has bounds known at build time. A dynamic declaration,
  such as `Dim Values() As Byte`, starts empty.
- A lower bound may be negative. A lower bound that is left out is 0.
  `Option Base` is not accepted.
- Bounds and index expressions are calculated as `LongLong`.
- At run time an index is checked against the whole range before the address
  of the element is formed. An index outside the range is error 9.
- Declaration bounds that are known to be wrong give a diagnostic at build
  time. An index is checked at build time only while the bounds are known not
  to have changed; see "Shape" in [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md).

## Access and parameters

- Reading and writing an element or a field uses the storage of the variable
  itself. So does an element or field passed `ByRef`, and a whole record or a
  whole array passed `ByRef`.
- An array parameter declares only its rank, for example `Values() As Byte`.
  It uses the bounds of the array the caller passes.
- A whole record or array passed `ByVal` is copied before the later arguments
  are evaluated. The called procedure works on its own copy.
- The receiver and the index are evaluated once, in the order written.
- When the index of an assignment target fails, the right-hand side is not
  evaluated. When an argument fails, the later arguments are not evaluated and
  the procedure is not called.
- Scalar `ByVal` arguments, scalar results and scalar temporaries work for a
  single element or field.
- Not accepted: a function that returns a record or an array, and a record or
  array expression in parentheses passed `ByRef`.

Assignment to an element without `Let` needs the parenthesis directly after
the name: `Values(Index) = Value`. With a space before the parenthesis, write
`Let Values (Index) = Value`. This keeps a call without parentheses, such as
`Take (Value) = 1`, a call whose argument is a `Boolean` comparison.

Assigning a whole array, `Array.TryCopy` and `Array.TryResize` are described
in [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md). In all of them the element type
and the rank must match, and for records the record type must be the same.

## Storage

- The scalar fields of a record are laid out one after another in 64-bit
  cells.
- An array has a descriptor of four cells: lower bound, upper bound, payload
  pointer and owning-block pointer.
- The payload of a fixed array follows its descriptor directly.
- A dynamic array has only the descriptor; its payload is a separate block.
  An empty dynamic array has the bounds 0 and -1 and two null pointers.
- A `ByRef` array parameter borrows the descriptor of the caller.
- A descriptor belongs to the frame of its procedure or, for a module
  variable, to the execution context.
- Field offsets, element sizes and record identities come from the binder. The
  emitter does not work them out again from field names.

This layout is private to the bootstrap. It is not a layout for foreign code.

Copies and lifetime:

- Copying a record first reads all cells of the source and then writes them.
- Replacing an array prepares the new payload completely before the
  descriptor changes. This keeps a self-copy and the order of evaluation
  correct.
- Once the address of an element or field has been prepared for a call, it
  keeps pointing at the original payload until the call has finished or has
  been abandoned. This holds when a later argument fails too. A later write
  through that address does not change a payload that replaced the original.
- The target of an indexed assignment keeps its storage in the same way while
  the right-hand side is evaluated, until the value is stored or the statement
  is abandoned.
- Local arrays and temporary borrows are released when the procedure
  succeeds and when it fails. Module arrays are released when the context is
  disposed.
- Fixed storage is neutral before its initializer runs.
- Records and arrays hold scalars only, so nothing here needs a tracing
  collector.
- The `ReDim` and `Erase` statements are not accepted.

## Limits

| Limit | Value |
|---|---|
| Cells in one record | 128 |
| Nesting depth of record layouts | 64 |
| Elements in one fixed array | 1,048,576 |
| Module storage cells in one context | 65,536 |

A dynamic array has no fixed element limit; see
[DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md). The frame limit is in
[LOWERING.md](LOWERING.md).

## Inspection output

`--dump-bound` prints `SYMBOL` and `BOUND` lines. These are development
records, not a stable format.

- A `SYMBOL` line has 14 fields, followed by `TypeSymbol`, `ArrayRank`,
  `HasBounds`, `LowerBound`, `UpperBound`, `ElementCells`, `StorageCells`,
  `FieldOffset`, `FirstField` and `NextField`.
- A `BOUND` line has eight fields, followed by `TypeSymbol`, `ArrayRank`,
  `HasBounds`, `LowerBound`, `UpperBound`, `ElementCells`, `StorageCells` and
  `AccessKind`.

## Verification

The gate `tests/aggregate-storage` checked source bytes and token and tree
records, record identity, field and index bindings, independent copies,
aliases, the bounds of passed arrays and what stays unchanged after a failure,
at O0 and O2. Its script and fixtures have been removed; the recorded runs are
in [RECORDS.md](RECORDS.md). Records and arrays are still exercised by the
[dynamic-storage](tests/dynamic-storage/README.md) and
[source-storage](tests/source-storage/README.md) gates.
