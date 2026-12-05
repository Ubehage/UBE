# Intrinsic roles and storage layout

This document describes two checks of the UBE-written compiler that run on the
same parsed project as expression binding
([EXPRESSION-BINDING.md](EXPRESSION-BINDING.md)):

- `compiler/src/PrimitiveRoles.bas` checks `Intrinsic` declarations and gives
  each valid one a role number.
- `compiler/src/AggregateLayout.bas` computes how many storage cells each
  value needs.

The document is kept in `bootstrap/` because the seed builds and tests these
modules in the gate `tests/semantic-storage/`. The semantic check of the VB6
bootstrap itself is described in [SEMANTICS.md](SEMANTICS.md).

A caller must pass both checks before it produces code. Passing one says
nothing about the other. Neither check produces code.

## Interface

```vb
PrimitiveRoles.TryBindPrimitives(ByRef Bytes() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, _
    ByRef Nodes() As SourceParser.SyntaxNode, _
    ByRef Modules() As ProjectSyntax.ParsedModule, _
    ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, _
    ByVal IsExecutable As Boolean, ByRef Roles() As Long, _
    ByRef RoleCount As Long, _
    ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean

AggregateLayout.TryLayout(ByRef Bytes() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, _
    ByRef Nodes() As SourceParser.SyntaxNode, _
    ByRef Modules() As ProjectSyntax.ParsedModule, _
    ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, _
    ByVal IsExecutable As Boolean, ByRef Layout() As StorageFact, _
    ByRef LayoutCount As Long, _
    ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
```

- Both take the same unchanged inputs as declaration binding
  ([DECLARATION-BINDING.md](DECLARATION-BINDING.md)).
- Both bind the declarations again themselves (`TryLayout` also binds the
  expressions). They do not accept roles or symbols from the caller.
  `AggregateLayout.TryLayoutPrepared` is the variant that takes symbols and
  expression facts already made for the same request; it checks them before
  use.
- Each result array has one entry for each syntax node. It is built privately
  and replaces the caller's array only when the whole check passed. On
  `False` the count is 0, a diagnostic is set and the old array is unchanged.
- A run-time error inside a check is reported directly as a diagnostic,
  without calling another helper that could fail too.
- Neither module keeps global state.

## Intrinsic declarations

The rule for `Intrinsic` procedures is in `../lang-doc/language-spec.md`,
section 3.3. `TryBindPrimitives` requires:

- exactly one `UBE_Primitive` attribute, written for the declaration itself;
- no statements in the body;
- a known role text. Letter case does not matter, but every character is
  compared, so extra spaces make the role unknown;
- exactly the result type, the number of parameters, the passing modes, the
  types and the array forms of that role;
- for the roles that take two arrays, the same element type; for records, the
  same `Type`.

An ordinary procedure must not have the attribute. `Intrinsic Main` is
rejected in an executable project. Only the node of a valid procedure
declaration gets a role number other than 0. A procedure never gets a role
from its name, and a call is always resolved through the declaration it
refers to, never through the role.

| Code | Role | Result | Parameters in order |
|---:|---|---|---|
| 1 | Array.Length | Long | ByRef T() |
| 2 | Memory.CopyBytes | Boolean | ByRef Byte(), ByVal Long, ByRef Byte(), ByVal Long, ByVal Long |
| 3 | Array.TryResize | Boolean | ByRef T(), ByVal Long, ByVal Boolean |
| 4 | Array.TryCopy | Boolean | ByRef T(), ByRef T() with the same element type |
| 5 | File.TryOpen | Boolean | ByRef Byte(), ByVal Long, ByRef Long, ByRef Long, ByRef Long |
| 6 | File.TryCreateNew | Boolean | ByRef Byte(), ByRef Long, ByRef Long |
| 7 | File.TryRead | Boolean | ByVal Long, ByRef Byte(), ByVal Long, ByVal Long, ByRef Long, ByRef Long |
| 8 | File.TryWrite | Boolean | ByVal Long, ByRef Byte(), ByVal Long, ByVal Long, ByRef Long, ByRef Long |
| 9 | File.TryClose | Boolean | ByRef Long, ByRef Long |
| 10 | File.TryFlush | Boolean | ByVal Long, ByRef Long |
| 11 | Error.Set | Boolean | ByVal Long |

`T` is a scalar type or a declared `Type`. An array parameter must be written
without bounds.

The module defines 73 role codes today. Codes 12 to 73 are, by the names of
their constants in the source file:

| Codes | Constants |
|---|---|
| 12–16 | `SystemReadCommandLine`, `SystemWriteStandard`, `FileFinalPath`, `PathFullPath`, `PathCompareOrdinal` |
| 17–20 | `ProcessStart`, `ProcessWait`, `ProcessTerminate`, `ProcessClose` |
| 21–25 | `FileOpenDirectory`, `FileIdentity`, `FileLength`, `SystemExecutablePath`, `SystemMonotonicMilliseconds` |
| 26–30 | `DirectoryCreate`, `DirectoryRemove`, `FileDelete`, `FileReplace`, `PathKind` |
| 31–36 | `ThreadCurrentId`, `ThreadIsAlive`, `ThreadWait`, `ThreadRequestStop`, `ThreadStopRequested`, `ThreadYield` |
| 37 | `ArrayMove` |
| 38–48 | `ManagedBeginCollection`, `ManagedEndCollection`, `ManagedSnapshotCounts`, `ManagedAllocationAt`, `ManagedRootAt`, `ManagedMark`, `ManagedMarked`, `ManagedEdgeCount`, `ManagedEdgeAt`, `ManagedSealCollection`, `ManagedReclaim` |
| 49–55 | `TextByteLength`, `TextScalarLength`, `TextReadByte`, `TextCreate`, `TextWriteByte`, `TextPublish`, `TextAbandon` |
| 56–58 | `MemoryCollect`, `ManagedWorkspace`, `VariantTag` |
| 59–61 | `ObjectMonitorTryEnter`, `ObjectMonitorLeave`, `ObjectMonitorYield` |
| 62–63 | `LeaseAcquire`, `LeaseClose` |
| 64–66 | `TextCandidateInfo`, `TextReadCandidateByte`, `TextCommit` |
| 67–71 | `FileExchangeNumber`, `FileMove`, `FileExchangeNumberState`, `FileOpenForWriting`, `SystemLocaleSign` |
| 72–73 | `FloatToBits`, `FloatFromBits` |

Their role texts and signatures are in the source file. The numbers are used
inside the compiler only. They are not keywords and not a binary interface.

`Array.TryResize` and `Array.TryCopy` can replace the shape of an array. The
file and byte-copy roles can change contents or things outside the program,
but not the shape of an array. A valid role never removes a bounds check at
run time.

## Storage layout

`StorageFact` has the `Long` fields `ElementCells`, `StorageCells`,
`FieldOffset`, `ManagedReferences`, `InstanceCells` and `InstanceReferences`.

- Every scalar takes one 64-bit cell, whatever its width in the language.
- A record lays its fields out in the order they are declared. Two types of
  the same size are still different types.
- A `Type` that contains itself, directly or through other types, has no
  finite layout and is rejected, also when it is never used. The design of
  such types is open (`../lang-doc/language-spec.md`, section 3.1).
- A fixed array takes four descriptor cells plus the number of elements times
  the cells of one element. A dynamic array takes four cells. A `ByRef` array
  parameter takes no cells of its own: it borrows the caller's storage.
- The node of an indexed expression describes one element, not the array.
- `FieldOffset` is counted from the start of the record that directly holds
  the field.
- A node that is not a value has size 0. A Function and its result are one
  cell each.
- An expression value that has no declaration takes the cells of its type. A
  scalar (`Boolean`, a number, `String`, `Variant` or `Object`) takes 1 cell.
  A record takes the cells of its `Type`. When the value is an array,
  `ElementCells` is set this way and `StorageCells` is 0.
- `ManagedReferences` is the number of `String`, `Variant` and `Object` cells
  in one value or one array element. Records inside records add their counts.
  Descriptor cells and number cells are not counted.
  `compiler/src/ManagedLayouts.bas` gives the offsets of those cells.
- Frame slots of procedures, temporaries and the planning of copies belong to
  lowering. These sizes are not final addresses.

| Limit | Value |
|---|---:|
| Cells in one record | 128 |
| Depth of records inside records | 64 |
| Cells of module-level storage in one program | 65,536 |

## Diagnostics

Both checks report `DeclarationBinder.BindingDiagnostic` with the codes of
[DECLARATION-BINDING.md](DECLARATION-BINDING.md). A failure of declaration or
expression binding is passed on unchanged. The position names the declaration
or attribute in its own module.

Reasons of `TryBindPrimitives`:

| Code | Reason | Meaning |
|---:|---:|---|
| 3 | 1 | attribute on a procedure that is not `Intrinsic` |
| 3 | 2 | not exactly one attribute |
| 3 | 3 | attribute written for another procedure |
| 3 | 4 | body with statements, missing body or two bodies |
| 3 | 5 | signature does not fit the role |
| 3 | 6 | the two arrays have different element types |
| 7 | 1 | the role array could not be allocated, or a run-time error |
| 8 | 1 | unknown role |
| 8 | 84 | support source was changed |
| 8 | 85 | role reserved for the compiler's support source |
| 9 | 1 | invalid attribute tokens, or attribute data in the wrong place |

Reasons of `TryLayout`:

| Code | Reason | Meaning |
|---:|---:|---|
| 3 | 44 | empty record |
| 6 | 41 | records nested too deeply |
| 6 | 42 | too many cells in a record |
| 6 | 43 | too many cells of module storage |
| 6 | 45 | fixed array too large |
| 7 | 1 | layout storage could not be allocated, or a run-time error |
| 8 | 40 | record that contains itself |
| 8 | 48 | array as a member of a class |
| 9 | 46 | invalid array shape, or fixed bounds on an array parameter |
| 9 | 47 | inconsistent field facts |

## Gate

The gate is `tests/semantic-storage/check.ps1`. What it checks, how to run it
and the recorded results are in
[`tests/semantic-storage/README.md`](tests/semantic-storage/README.md).
