# UBECore standard library

UBECore is the standard library of UBE. It is written in UBE. The compiler
knows only the basic building blocks of the language; the rest is ordinary
library code in this folder (`../lang-doc/language-spec.md` section 4).

Some library procedures are *intrinsic*: they are declared with no body, and
an `Attribute Name.UBE_Primitive = "Role"` line binds them to an operation
that the compiler and the runtime supply. The role name selects the operation.
The spelling of the procedure name does not.

## Project files and packaging

| File | Lists |
|---|---|
| [UBECore.UBE](UBECore.UBE) | The portable modules in `src/portable/` |
| [UBECore.Windows.UBE](UBECore.Windows.UBE) | The Windows modules in `src/win-lib/` |

[tools/package-library.ps1](tools/package-library.ps1) joins both project
files into one installed catalog, `library/UBECore.UBE`, and copies the source
files with their bytes and relative paths unchanged. It selects the modules of
the compilation target, not the modules one compiler build happens to need.

The installed sources stay ordinary UBE source that can be edited.
`sources.sha256` is a list written at packaging time for information. Nothing
checks against it, and editing a source file does not require refreshing it.

[tests/library-package/check.ps1](tests/library-package/check.ps1) checks
exact copies, catalog membership, duplicate identities, path containment, and
that an existing installation is not overwritten.

A compiler package holds this library beside the compiler's own support
files. The compiler reads `library/UBECore.UBE` beside the running compiler.
The command-line option `--stdlib <path>` names another catalog for one
compilation. It may be given once, with every form of the compiler command.
The compiler makes the path absolute, loads that catalog as the standard
library in place of the default one, and protects it from being overwritten
as output. Records:
[bootstrap/tests/command-options/README.md](../bootstrap/tests/command-options/README.md)
and `../compiler/tests/standard-library/check.ps1`.

The compiler's own project lists its library source files explicitly. That
list does not define a second installed library.

The modules in `../runtime/managed-support-sources.txt` are also installed as
*managed support*: library code that the compiler calls by itself, for example
to join two strings. See `../runtime/support-linkage.md`.

## Modules

Portable modules (`src/portable/`):

| Module | Contains |
|---|---|
| `CharacterCodes` | Names for the ASCII character codes |
| `ErrorNumbers` | Names for the run-time error numbers recorded in `Err` |
| `FileFailures` | Names for the values of the `Failure` argument of file operations |
| `FloatFormats` | The fixed numbers of the `Single` and `Double` formats |
| `BufferPrimitives` | Intrinsic operations on `Byte` arrays: length, resize, copy, move |
| `ByteBuffers` | `AppendBytes` |
| `ByteText` | Writes whole numbers and Booleans as ASCII bytes |
| `FilePrimitives` | Intrinsic file operations, and `SetError` |
| `FileBytes` | Reads and writes whole files through `FilePrimitives` |
| `SystemPrimitives` | Intrinsic operations: command line, standard output and error, path of the executable, clock |
| `StandardStreams` | `TryWriteBytes`: writes bytes to standard output or standard error |
| `Utf8` | Checks, decodes and encodes one UTF-8 sequence |
| `InvariantNumbers` | Reads numbers and Booleans from text |
| `BinaryFloat`, `BinaryFloatValues`, `BinaryFloatMath`, `BinaryFloatText`, `BinaryFloatPower` | `Single` and `Double` algorithms done with whole numbers only: text conversion, arithmetic on constants, power |
| `FloatPrimitives` | Intrinsic operations: the bits of a floating-point number |
| `VariantPrimitives` | Intrinsic operation: the tag of a `Variant` |
| `VariantValues` | `IsEmpty`, `IsNull`, `IsMissing`, `VarType` |
| `VariantOperators` | The operators of the language on a `Variant` |
| `Memory` | `CollectGarbage` |
| `TextPrimitives` | Intrinsic operations on the storage of a `String` |
| `Text` | `String` operations: length, UTF-8 import and export, joining, comparing, conversions |
| `TextPublication` | Managed support: checks a new text before it becomes a `String` |
| `ManagedPrimitives` | Intrinsic operations for the collector |
| `ManagedMemory` | Managed support: the collector |
| `ObjectPrimitives` | Intrinsic operations for object locks |
| `MonitorSupport` | Managed support: waits for an object lock (`SyncLock`) |
| `PathPrimitives` | Intrinsic path operations |
| `DirectoryPrimitives` | Intrinsic operations: create and remove one directory |
| `ProcessPrimitives` | Intrinsic operations on child processes |
| `ThreadPrimitives` | Intrinsic operations on threads, and `Yield` |
| `LeasePrimitives` | Intrinsic operations: named leases |
| `NumberedFiles` | The files a program opens by number |
| `Conversion` | The conversion functions of Visual Basic |

`ManagedPrimitives`, `ManagedMemory`, `ObjectPrimitives`, `MonitorSupport`
and `TextPublication` are not listed in `UBECore.UBE`. They are installed only
as managed support.

Windows modules (`src/win-lib/`):

| Module | Contains |
|---|---|
| `WindowsArguments` | Writes and reads arguments of a Windows command line |
| `WindowsPaths` | Windows path rules: absolute path, parent, same path, containment |
| `WindowsImages` | Checks that a file is an AMD64 Windows executable |

## Documents

| Document | Subject |
|---|---|
| [TEXT.md](TEXT.md) | `String` values, the `Text` module, `Memory.CollectGarbage` |
| [UNICODE-SCALARS.md](UNICODE-SCALARS.md) | `Utf8.TryDecodeScalar` and `Utf8.TryEncodeScalar` |
| [FILE-BYTES-CONTRACT.md](FILE-BYTES-CONTRACT.md) | Opening, reading and closing files; the `Failure` values; `FileBytes` |
| [FILE-OUTPUT-CONTRACT.md](FILE-OUTPUT-CONTRACT.md) | Creating, writing and flushing files |
| [LEASE-CONTRACT.md](LEASE-CONTRACT.md) | Named leases |
| [ARRAY-MOVE.md](ARRAY-MOVE.md) | Moving an array without copying it |
| [INVENTORY.md](INVENTORY.md) | The VB6 library functions and where each belongs in UBE |
| [VB6-RUNTIME-INVENTORY.md](VB6-RUNTIME-INVENTORY.md) | The same, one row per VB6 name (generated) |

## Functions a program calls by their VB6 names

| Module | Functions | Record |
|---|---|---|
| `Conversion` | `CBool`, `CByte`, `CInt`, `CLng`, `CLngLng`, `CSng`, `CDbl`, `CStr`, `CVar`, `Hex`, `Oct`, `Str`, `Val`, `Int`, `Fix` | [compiler/tests/conversion-functions/README.md](../compiler/tests/conversion-functions/README.md) |
| `NumberedFiles` | `EOF`, `LOF`, `Loc`, `FreeFile`, and the procedures that the statements `Open`, `Close`, `Line Input #`, `Input #`, `Print #`, `Write #`, `Get`, `Put` and `Seek` call | [compiler/tests/numbered-files/README.md](../compiler/tests/numbered-files/README.md) |
| `VariantValues` | `IsEmpty`, `IsNull`, `IsMissing`, `VarType` | |

`VariantOperators` works out the operators of the language on a `Variant`.
The compiler calls `Binary` or `Unary` wherever one side of an operator is a
`Variant`. Record:
[compiler/tests/variant-operators/README.md](../compiler/tests/variant-operators/README.md).

Most VB6 library functions are not built yet. [INVENTORY.md](INVENTORY.md)
lists them.

## Byte buffers

In the procedures below, a start or an offset counts from the first element of
the array, whatever the lower bound of the array is. A procedure that returns
`Boolean` returns `False` when it cannot do its work. `False` alone does not
make the calling statement fail and does not jump to an `On Error` handler.
Unless stated otherwise, success leaves `Err` unchanged.

### `BufferPrimitives`

| Procedure | Role | Does |
|---|---|---|
| `ByteStorageLength(Values())` | `Array.Length` | Returns the number of elements. |
| `CopyByteRange(Source(), SourceStart, Destination(), DestinationStart, Count)` | `Memory.CopyBytes` | Copies `Count` bytes. It checks both complete spans before it writes. The two ranges may overlap. |
| `TryResizeBytes(Values(), Count, Preserve)` | `Array.TryResize` | Gives the array `Count` elements with lower bound zero. With `Preserve`, elements whose index exists both before and after keep their values. |
| `TryCopyBytes(Destination(), Source())` | `Array.TryCopy` | Makes `Destination` an independent copy of `Source`, with the bounds of `Source`. |
| `TryMoveBytes(Destination(), Source())` | `Array.Move` | See [ARRAY-MOVE.md](ARRAY-MOVE.md). |

| Failure | `Err` |
|---|---:|
| `CopyByteRange`: invalid count | 5 |
| `CopyByteRange`: invalid offset or span | 9 |
| `TryResizeBytes`: negative count | 5 |
| `TryResizeBytes`, `TryCopyBytes`: no memory, or a storage limit | 7 |

A failed call leaves the destination unchanged. `TryResizeBytes` and
`TryCopyBytes` replace the storage only when they succeed.

### `ByteBuffers.AppendBytes`

```vb
Public Function AppendBytes(ByRef Destination() As Byte, ByRef Used As Long, ByRef Source() As Byte, ByVal SourceStart As Long, ByVal Count As Long) As Long
```

`Used` is the number of bytes of `Destination` already in use. `AppendBytes`
copies `Count` bytes of `Source` after them, then adds `Count` to `Used` and
returns the new `Used`. It changes `Used` only after the copy succeeded. It
does not allocate and does not enlarge `Destination`.

This function raises errors with `Err.Raise`, so a failure makes the caller's
statement fail:

| Failure | `Err` |
|---|---:|
| Negative `Used` or `Count` | 5 |
| Not enough room in `Destination` | 9 |
| `CopyByteRange` failed | the error it recorded |

### `ByteText.TryAppendInteger`

```vb
Public Function TryAppendInteger(ByRef Destination() As Byte, ByRef Used As Long, ByVal Value As LongLong) As Boolean
```

Appends `Value` as decimal ASCII text with a minus sign when negative. It
handles the smallest `LongLong`. `Destination` must have lower bound zero.
The function builds the digits in a private 20-byte buffer and changes `Used`
only after the final copy. It does not allocate `String` storage and does not
enlarge `Destination`.

| Failure | `Err` | Effect |
|---|---:|---|
| Negative `Used` | 5 | `Destination` and `Used` unchanged |
| Not enough room, or invalid bounds | 9 | `Destination` and `Used` unchanged |

`ByteText.TryAppendBoolean` appends the Boolean word in the same way.

### `Utf8.TrySequenceWidth`

```vb
Public Function TrySequenceWidth(ByRef Bytes() As Byte, ByVal Offset As Long, ByVal Length As Long, ByRef ByteWidth As Long, ByRef Utf16Width As Long) As Boolean
```

Checks the UTF-8 encoding of one Unicode scalar value (one character code) at
`Offset` and returns its width in bytes and in UTF-16 units. It allocates
nothing.

- It rejects arrays whose lower bound is not zero, overlong encodings,
  surrogates and values above U+10FFFF.
- An invalid encoding or span returns `False` with both widths zero.
- The two width variables must be different variables, and the source bytes
  must not change during the call.
- Rules about control characters and source text belong to the scanner, not
  to this function.

Records: `../bootstrap/SOURCE-SCANNING.md`.
`Utf8.TryDecodeScalar` and `Utf8.TryEncodeScalar` are in
[UNICODE-SCALARS.md](UNICODE-SCALARS.md).

## Test records

| Subject | Record |
|---|---|
| Floating-point algorithms | [tests/floating-point/README.md](tests/floating-point/README.md) |
| Reading numbers from text | [tests/invariant-numbers/README.md](tests/invariant-numbers/README.md) |
| UTF-8 scalar codec | [tests/unicode-scalars/README.md](tests/unicode-scalars/README.md) |
| `ByteText` and `FileBytes.TryWriteByteRange` | [bootstrap/tests/byte-text/README.md](../bootstrap/tests/byte-text/README.md) |
| Counted buffers (`BufferPrimitives`, `ByteBuffers`) | [bootstrap/COUNTED-BUFFERS.md](../bootstrap/COUNTED-BUFFERS.md) |
| Resizing and copying arrays | [bootstrap/tests/dynamic-storage/README.md](../bootstrap/tests/dynamic-storage/README.md) |
| File reading and writing | [bootstrap/tests/file-io/README.md](../bootstrap/tests/file-io/README.md) |
| Files of 1 MiB, transfer in chunks | [bootstrap/tests/source-storage/README.md](../bootstrap/tests/source-storage/README.md) |
| `String` and collection | [runtime/tests/managed-text/README.md](../runtime/tests/managed-text/README.md) |
