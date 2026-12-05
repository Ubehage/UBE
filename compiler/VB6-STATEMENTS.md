# The VB6 statements added on 2026-12-01 and 2026-12-02

This is the record of the roadmap item "The VB6 statements still missing" in
`Roadmap.md`. It says which statements were added, where each is recorded,
how the numbered-file statements are built, and what each statement left
open. Each statement has its own gate and its own record with the commands
and results that verified it.

What is left open is closed by the roadmap items "VB6 values" and "VB6
strings". `Roadmap.md` holds the list of open points; this file names them
by statement.

## The statements

| Statement | Scope | Record |
|---|---|---|
| `Select Case` | Done 2026-12-01 | `tests/select-case/README.md` |
| `With` | Done 2026-12-01 for an object of a known class | `tests/with/README.md` |
| `Enum` | Done 2026-12-01 in a standard module | `tests/enum/README.md` |
| `Optional` | Done 2026-12-01 for every type except `Variant`. `Optional` on a `Variant` and `IsMissing` followed on 2026-12-04. `ParamArray` is open | `tests/optional/README.md` |
| `ReDim` and `Erase` | Done 2026-12-01 for an array of one dimension | `tests/redim/README.md` |
| `Property` procedures | Done 2026-12-01 | `tests/property/README.md` |
| `Declare` | Done 2026-12-01 for numbers, text (`ByVal … As String`), a `Type` of numbers, `As Any` and `ByVal` at the call site | `tests/declare/README.md` |
| `GoSub`/`Return` | Done 2026-12-01 | `tests/gosub/README.md` |
| `On … GoTo` and `On … GoSub` | Done 2026-12-01 | `tests/on-goto/README.md` |
| The numbered-file statements | Done 2026-12-02: `Open` for `Input`, `Output`, `Append`, `Binary` and `Random`, `Close`, `Line Input #`, `Input #`, `Print #`, `Write #`, `Get`, `Put`, `Seek`, and the functions `EOF`, `LOF`, `FreeFile`, `Seek` and `Loc` | `tests/numbered-files/README.md` |

## How the numbered-file statements are built

### Decisions

- **The compiler has the grammar, UBECore has the file operations**
  (`LANGUAGE-SURFACE.md`). Each statement is parsed into an ordinary call of
  a procedure of the UBECore module `std-lib/src/portable/NumberedFiles.bas`
  (`SourceParser.ParseFileStatement`, `NewLibraryCall`). The binder's
  `FindStatementProcedure` finds the procedure by a name from
  `compiler/text/catalog.json`.
- **The functions need no compiler work.** A program can call a public
  procedure of UBECore by its plain name. `EOF`, `LOF`, `FreeFile`, `Loc`
  and `Seek` are public functions of the module.
- **The table of file numbers lives in the native runtime** (decided
  2026-12-01), next to the table of file tokens, which it keeps with atomic
  operations. Reason: the file numbers are shared by every thread of a
  program, and neither the compiler nor UBECore has a module-level variable,
  and UBE source has no lock without an object.
- **UBE source keeps no state between calls.** A line is read by reading a
  block at the current position and setting the position back to the end of
  the line. That costs two system calls for a line. A buffer in the native
  table can replace it later without changing the statements.
- **Files are read and written as UTF-8.** VB6 writes the system code page.
  This stays until the roadmap item "VB6 strings" is designed.
- **All 511 file numbers can be open.** The runtime held at most 64 open
  resources. Since 2026-12-02 its table grows by blocks of 64
  (`../runtime/tests/open-resources/README.md`).

### The parts

1. **Primitives in the native runtime** (2026-12-01; record
   `../runtime/tests/file-numbers/README.md`).
   `FilePrimitives.TryExchangeNumber` binds, finds and frees a file number
   by one atomic exchange. `FilePrimitives.TryMove` sets and reads the
   position of an open file. `TryOpen` opens for reading.
   `PathPrimitives.TryKind` tells a missing file (53) from a missing folder
   (76) and a folder (75).
2. **`Open … For Input As #n`, `Close`, `Line Input #`, `EOF`, `LOF`,
   `FreeFile`** (2026-12-02; first part of `tests/numbered-files/README.md`).
3. **`Open … For Output` and `For Append`, and `Print #`** (2026-12-02;
   second part of the record; gate `tests/numbered-files/writing-check.ps1`).
4. **`Write #` and `Input #`** (2026-12-02; third part of the record; gate
   `tests/numbered-files/fields-check.ps1`).
5. **`Open … For Binary` and `For Random`, `Get`, `Put`, `Seek`, `Loc`**
   (2026-12-02; fourth part of the record; gate
   `tests/numbered-files/binary-check.ps1`).

### How a statement becomes a call

- A new statement needs four things: a procedure in the library, a name in
  the catalog, an identity next to `SourceParser.LibraryOpenInput`, and a
  branch in the parser.
- A statement with a list is one call for each part of the list
  (`SourceParser.ParsePrint`). The tokens of the file number are parsed
  again for each call.
- A value of any kind is passed to the library as `ByVal … As Variant`.
  `VariantPrimitives.GetTag` gives its kind (the `VarType` numbers).
- `Input #n, X` is parsed as the assignment `X = InputValue(n, X)`. The
  library sees the kind of the variable through a `Variant`, and the
  assignment converts the result.
- Words that are not reserved (`Output`, `Append`, `Spc`, `Tab`, `Binary`,
  `Random`) are compared by spelling with `WordIs` and a text of the group
  `FileWord` in `compiler/text/catalog.json`.
- A library procedure that calls one that can fail needs `On Error GoTo` and
  `Err.Raise Err.Number` to pass the error on. A procedure without a handler
  skips the failed statement (`../lang-doc/language-spec.md`, section 3.4).
- `NumberedFiles.bas` is not compiled by the seed (it is not in
  `Compiler.UBE`). `ErrorNumbers.bas` and `FilePrimitives.bas` are.

### What the runtime keeps for a number

- Each number has one state cell (`FilePrimitives.TryExchangeNumberState`).
  It holds the column of the line being written and what the number is open
  for.
- The library keeps no mode for a number. The runtime refuses a read of a
  file opened for writing, and the reverse, with
  `FileFailures.InvalidToken`, which becomes error 54.
- A file open for both reading and writing is resource kind 6. `Binary` and
  `Random` use it.
- `FilePrimitives.TryOpenForWriting` opens with no sharing. A file in use is
  `FileFailures.FileInUse` from every open primitive.

### Adding to the library or the runtime

- A primitive is added in five places: the native text
  (`bootstrap/src/NativeFileRuntime.bas`), `bootstrap/src/SourceEmitter.bas`,
  and in the compiler `PrimitiveRoles.bas`, `NativeIntrinsics.bas`,
  `CompilerText` and a template.
- The compiler finds library procedures it calls itself through
  `ManagedSupport.TryResolve`: module and procedure names from
  `CompilerText`, a checked signature, a field of `RolePlan`. Its roles are
  functions with fixed signatures. `SyncLock` uses it for
  `MonitorSupport.Enter`.
- After a change to `compiler/text/catalog.json`, write `CompilerText.bas`
  again with `bootstrap/tools/compiler-text.ps1 -Write`.
- The support modules a program sees are the ones listed in
  `runtime/managed-support-sources.txt`. A new module must be added there
  and must stay within what the seed accepts. After a change to a listed
  module, run `runtime/managed-source-identities.ps1 -Write`.

### What VB6 does (probed on 2026-12-01 and 2026-12-02)

These are also in the first part of `tests/numbered-files/README.md`.

- A line ends at CR or at CR LF. A lone LF is part of the line. A last line
  without an end is a line. An empty file has no line.
- Ctrl-Z (byte 26) ends the file: `EOF` is true there and nothing after it is
  read.
- `LOF` is the length in bytes.
- Errors: file not found 53; folder not found 76; an empty path or a folder
  as the path 75; a number that is already open 55; `Line Input`, `EOF` or
  `LOF` on a number that is not open 52; a number of 0 or below 52;
  `Line Input` at the end of the file 62.
- No error: `Close` of a number that is not open (also 0 and 512), `Close`
  twice, the same file open on two numbers for `Input`, `Open … As 1` and
  `Close 1` without `#`. `Close` alone closes every number.
- The number is rounded as an `Integer` is (`#1.5` is 2). The highest number
  is 512: 513 is error 52, 40000 is error 6. `Close` of a number below 0 or
  above 512 is error 52. The number is looked at before the path.
- `FreeFile` is the lowest number from 1 that is not open; `FreeFile(1)` is
  the lowest from 256.

## What each statement left open

Numbers such as 0/8/11 are the operation, code and reason of the message the
compiler gives. Every point here is refused with a located message or does
not exist; none fails silently.

**`Select Case`:** a tested value that is a `Variant` is not tested; a tested
value that is an object needs default properties. Both wait for "VB6 values".

**`With`:** a `Type` value (VB6 works on the variable itself; the hidden
variable would hold a copy, so it needs a way to alias the variable), and an
`Object` or `Variant` (late binding). Both are refused with 0/8/88. Release
at `End With` is built but cannot be tested until classes have
`Class_Terminate`.

**`Enum`:** an `Enum` in a class module (refused as a constant in a class
module is, 8/3/42); two `Enum`s of one module with a member of the same name
(0/1/1; members are constants of the module); a constant whose value uses a
member from another module (an older limit of constants).

**`Optional`:** `ParamArray`; a default that calls a library function on
constants (0/11/27; VB6 accepts `Len("abc")`); a default that uses a constant
of another module (0/8/12); `CallNew` on a procedure with an `Optional`
parameter (0/8/91) and an `Optional ByRef` parameter handed on to a thread
(0/8/92).

**`ReDim` and `Erase`:** `ReDim` of a name that is not declared (0/2/10); an
array declared with a size that is passed to a procedure (VB6: error 10 for
`ReDim`, and `Erase` keeps the size); `ReDim A(-2147483648 To 2147483647)` is
error 7 where VB6 raises none. Older limits: more than one dimension
(8/3/14) and an array as a member of a class or a `Type` (0/8/11).

**`Property`:** a property that returns an array or a `Type` value (0/8/11);
`Static`; default properties; reading a property that has only a `Let` is
reported as a member not found (0/2/11) where VB6 says "Invalid use of
property".

**`Declare`** (its record lists every difference from VB6): a
`ByRef … As String` parameter and a `String` result (VB6 passes a `BSTR`); a
`Type` variable for an `As Any` parameter; a `Type` that holds text or an
array; a library that keeps the address of a `Type` after the call returns
(it gets a copy made for the call); arrays as packed buffers (an element
takes eight bytes); `Optional`, object, array and `Variant` parameters;
`Err.LastDllError`, `AddressOf`, `VarPtr`, `StrPtr`, `LongPtr`, `Len` and
`LenB`.

**`GoSub`:** one call of a procedure holds at most 126 `GoSub`s that have not
returned (the next is error 28); VB6 held 100,000 in the probe. The places
are cells of the frame.

**`On … GoTo`:** VB6 gives error 94 for a value that is `Null`. The gate
does not check this, because the compiler had no `Null` when it was written.

**The numbered-file statements** (each part of
`tests/numbered-files/README.md` lists its differences from VB6):

- Arrays and `Type` values in `Get` and `Put`, fixed-length strings,
  `Currency`, `Date` and `Null` in every statement, and a `Variant` variable
  in `Input #` and `Get`, which is read as the kind of value it holds.
- Text is read and written as UTF-8 and must be valid UTF-8, where VB6 uses
  the system code page and lets a `String` hold any bytes.
- `FreeFile(1)`, `Width #`, `Input$`, `Lock` and `Shared` clauses, `Access`
  on a file that is not `Binary`, `Seek` as a statement without `#`, and
  `Print` without `#`.
- The file number of a statement with a list is worked out once for each part
  of the list.
- A file that another program holds open gives error 55, where VB6 gives 70.

Closed since: `Optional` on a `Variant` and `IsMissing`
(`tests/optional/README.md`); a `Property Get` or `Function` without a type
and a value passed to a `ByRef` parameter without parentheses
(`tests/untyped-declarations/README.md`); `LBound` and `UBound`
(`tests/array-bounds/README.md`); a number that is not whole printed as VB6
prints it (`tests/number-text/README.md`).
