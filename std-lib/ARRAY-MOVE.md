# Moving an array without copying it: `Array.Move`

`Array.Move` gives the elements of one array variable to another without
copying them. The source variable is left empty. Ordinary array assignment is
not changed by this: it still makes an independent copy.

Two terms:

- An **array descriptor** is the small record (four cells) that holds the
  bounds of an array and the address of its elements.
- **Inline storage** is the storage of an array declared with a size. Its
  elements are stored in place, so they cannot be given away. Other arrays
  have **owned** storage on the heap.

## Declaration

`Array.Move` is the role of an intrinsic procedure. In UBECore it is declared
for `Byte` arrays:

```vb
Public Intrinsic Function TryMoveBytes(ByRef Destination() As Byte, ByRef Source() As Byte) As Boolean
Attribute TryMoveBytes.UBE_Primitive = "Array.Move"
```

- The destination is the first parameter, the source the second.
- Both are `ByRef` arrays of one dimension with exactly the same element type.
- Other declarations may bind the role for other element types. For a `Type`,
  both arrays must be of the same named type.
- A declaration with a wrong signature does not get the role.

## Behavior

| Case | Result | Effect |
|---|---|---|
| Source and destination are different variables; the source is empty or has owned storage | `True` | The destination gets the bounds, the elements and the ownership of the source. The source becomes empty. |
| Source and destination are the same variable | `True` | Nothing changes. This also holds for inline storage. |
| The source is not empty and has inline storage | `False`, `Err` 5 | Nothing changes. |

- The destination may hold inline or owned storage before the move.
- Success leaves `Err` unchanged.
- `False` does not make the calling statement fail.

## Guarantees

- The operation allocates nothing.
- It takes the heap and descriptor locks in the order the runtime uses
  everywhere, takes a lock only once when both arrays share it, and moves the
  descriptors as one protected step.
- When the destination had owned storage, its old ownership is dropped. A
  reference to one of its old elements (an element passed `ByRef`) keeps that
  old storage alive.
- Freeing memory and collection are left to the runtime's normal reclaiming.
  Once the move of the descriptors has begun, the operation does nothing that
  can fail: no allocation, no freeing, no collection, and no check of the
  call depth of source procedures.
- The intrinsic wrapper does not count as a source procedure call for the
  call-depth limit, like other direct intrinsic wrappers. Working out the
  arguments follows the ordinary rules.

## Use: publishing two results together

The compiler's expression binding uses `Array.Move` to hand over two arrays
at once: its facts and the bytes of its constant texts.

1. It builds both arrays in private variables. All allocation, checking and
   diagnostic work is finished first.
2. It then moves both arrays to the caller's outputs and stores the counts.

Each private array is owned or empty and no other thread can change it, so
neither move can fail. No call that can fail lies between the two moves. A
failure before step 2 leaves both output arrays as they were.

This is not an atomic step for a thread that reads without a lock. A caller
may use the outputs only after the call returned successfully.

## Records

Tests and results: `../runtime/tests/array-move/README.md`.
