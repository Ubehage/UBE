# The VB6 statements added on 2026-12-01 and 2026-12-02

The record of the roadmap item "The VB6 statements still missing" in
`Roadmap.md`: which statements were added, where each is recorded, and what
each left open. The item was worked one statement at a time, each with its own
gate, record, full verification and commit. It was finished on 2026-12-02.

What is left open is listed under "VB6 values" and "VB6 strings" in
`Roadmap.md`, which are the items that will close it.

## The statements

| Statement | State |
|---|---|
| `Select Case` | Done 2026-12-01; record `tests/select-case/README.md` |
| `With` | Done 2026-12-01 for an object of a known class; record `tests/with/README.md` |
| `Enum` | Done 2026-12-01 in a standard module; record `tests/enum/README.md` |
| `Optional` | Done 2026-12-01 for every type except `Variant`; record `tests/optional/README.md`. `ParamArray`, `Optional` on a `Variant` and `IsMissing` are moved to the roadmap item "VB6 values" |
| `ReDim` and `Erase` | Done 2026-12-01 for an array of one dimension; record `tests/redim/README.md` |
| `Property` procedures | Done 2026-12-01; record `tests/property/README.md` |
| `Declare` with `ByVal` at the call site | Done 2026-12-01 for numbers, text (`ByVal … As String`), a `Type` of numbers, `As Any` and `ByVal` at the call site; record `tests/declare/README.md` |
| `GoSub`/`Return` | Done 2026-12-01; record `tests/gosub/README.md` |
| `On … GoTo` and `On … GoSub` | Done 2026-12-01; record `tests/on-goto/README.md` |
| The numbered-file statements | Done 2026-12-02: `Open` for `Input`, `Output`, `Append`, `Binary` and `Random`, `Close`, `Line Input #`, `Input #`, `Print #`, `Write #`, `Get`, `Put`, `Seek`, and the functions `EOF`, `LOF`, `FreeFile`, `Seek` and `Loc`; record `tests/numbered-files/README.md` |

Left open by `GoSub`: one call of a procedure holds at most 126 `GoSub`s that
have not returned (the next is error 28); VB6 held 100,000 in the probe. The
places are cells of the frame. Listed under "VB6 values" in `Roadmap.md`.

Left open by `On … GoTo`: VB6 gives error 94 for a value that is `Null`; the
compiler has no `Null` yet, so this is not checked. It belongs to "VB6
values" in `Roadmap.md` with the rest of `Variant`.

## The numbered-file statements: how they were planned and built

Surveyed on 2026-12-01, before anything was built. What the survey found:

- `LANGUAGE-SURFACE.md` gives the compiler the statement grammar and UBECore
  the file operations. So the file numbers, the reading and the writing are
  one new UBECore module (ordinary UBE source the seed accepts), and each
  statement becomes a call of one of its procedures.
- A program can already call a public procedure of UBECore by its plain name
  (tried: `TryDelete(Bytes, Failure)` and `FilePrimitives.TryDelete(…)` both
  build and run). So `EOF`, `LOF`, `FreeFile`, `Loc` and `Seek` as functions
  need no compiler work: they are public functions of the new module.
- The compiler finds library procedures it calls itself through
  `ManagedSupport.TryResolve` (module and procedure names from
  `CompilerText`, a checked signature, a field of `RolePlan`). `SyncLock`
  uses it for `MonitorSupport.Enter`. The file statements should use it too.
- The file primitives (`std-lib/src/portable/FilePrimitives.bas`, native code
  in `bootstrap/src/NativeFileRuntime.bas`) can open a file for reading
  (`TryOpen`), create a new file that must not exist (`TryCreateNew`), read,
  write, flush, close, tell the length and delete. Missing for VB6's files:
  opening an existing file for writing (`Output` replaces it, `Append` and
  `Binary` keep it) and moving the position (`Seek`, `Get`, `Put`,
  `Append`). The native code already has one opening routine with a mode
  (`@ube.file.open.mode`), so the new primitives are small. A primitive is
  added in five places: the native text, `bootstrap/src/SourceEmitter.bas`,
  and in the compiler `PrimitiveRoles.bas`, `NativeIntrinsics.bas`,
  `CompilerText` and a template.
- Text is UTF-8 in the runtime; VB6 writes the system code page. Until "VB6
  strings" is designed, files are read and written as UTF-8 and the
  difference is recorded.

- Neither the compiler nor UBECore has a module-level variable, and UBE
  source has no lock without an object. The file numbers are shared by every
  thread of a program, so the table of numbers cannot be ordinary UBE source
  today. Decision (2026-12-01): the table lives in the native runtime, next
  to the table of file tokens it already keeps with atomic operations. UBE
  source keeps no state between calls: a line is read by reading a block at
  the current position and setting the position back to the end of the line.
  That costs two system calls for a line; a buffer in the native table can
  replace it later without changing the statements.
- The runtime held at most 64 open resources at a time. Fixed on 2026-12-02:
  the table grows by blocks of 64 (`runtime/tests/open-resources/README.md`),
  so all 511 file numbers can be open.
- The compiler calls a library procedure for a statement through a role in
  `ManagedSupport.TryResolve`; its roles are functions with fixed
  signatures, and the names come from `compiler/text/catalog.json`
  (regenerate `CompilerText.bas` with `bootstrap/tools/compiler-text.ps1
  -Write`). After changing a module listed in
  `runtime/managed-support-sources.txt`, run
  `runtime/managed-source-identities.ps1 -Write`.
- The support modules a program sees are the ones listed in
  `runtime/managed-support-sources.txt` (checked by
  `runtime/managed-source-identities.ps1`); the new module must be added
  there and must stay within what the seed accepts.

Steps, each with its own gate, record and commit:

1. Primitives in the native runtime, with a gate that calls them from a
   program. Built on 2026-12-01: `FilePrimitives.TryExchangeNumber` (binds,
   finds and frees a file number by one atomic exchange) and
   `FilePrimitives.TryMove` (sets and reads the position of an open file);
   record `../runtime/tests/file-numbers/README.md`. Still to add, with
   step 3: opening an existing file for writing. Reading needs no more:
   `TryOpen` opens for reading, and `PathPrimitives.TryKind` tells a missing
   file (53) from a missing folder (76) and a folder (75).
2. The UBECore module and the statements `Open … For Input As #n`, `Close`
   and `Line Input #`, with the functions `EOF`, `LOF` and `FreeFile`. Built
   on 2026-12-02; record `tests/numbered-files/README.md`. How it is built,
   for the steps after it: a statement is parsed into an ordinary call of a
   procedure of `std-lib/src/portable/NumberedFiles.bas`
   (`SourceParser.ParseFileStatement`, `NewLibraryCall`; the binder's
   `FindStatementProcedure` finds the procedure by a name from
   `compiler/text/catalog.json`). A new statement needs a procedure in the
   library, a name in the catalog, an identity next to
   `SourceParser.LibraryOpenInput`, and a branch in the parser. The library
   is not compiled by the seed (it is not in `Compiler.UBE`), but
   `ErrorNumbers.bas` and `FilePrimitives.bas` are. A library procedure that
   calls one that can fail needs `On Error GoTo` and `Err.Raise Err.Number`
   to pass the error on: a procedure without a handler skips the failed
   statement.
3. `Open … For Output` and `For Append`, and `Print #`. Built on 2026-12-02;
   record in the second part of `tests/numbered-files/README.md`, gate
   `tests/numbered-files/writing-check.ps1`. What the next steps can use:
   - A statement with a list is one call for each part
     (`SourceParser.ParsePrint`); the file number's tokens are parsed again
     for each call. `Write #` and `Input #` can be built the same way.
   - A value of any kind is passed to the library as `ByVal … As Variant`;
     `VariantPrimitives.GetTag` gives its kind (the `VarType` numbers).
   - Words that are not reserved (`Output`, `Append`, `Spc`, `Tab`) are
     compared by spelling with `WordIs` and a text of the group `FileWord`
     in `compiler/text/catalog.json`. `Binary` and `Random` go there too.
   - The library keeps no mode for a number: the runtime refuses a read of a
     file opened for writing, and the reverse, with
     `FileFailures.InvalidToken`, which becomes error 54. `Binary` and
     `Random` need a file open for both, which the runtime does not have yet
     (a new mode of `@ube.file.open.mode` and of the kind checks in
     `bootstrap/src/NativeFileRuntime.bas`).
   - Each number has one state cell
     (`FilePrimitives.TryExchangeNumberState`). It holds the column of the
     line being written. A `Random` file's record length can share it, since
     such a file has no column.
   - `FilePrimitives.TryOpenForWriting` opens with no sharing; a file in use
     is `FileFailures.FileInUse` from every open primitive.
4. `Write #` and `Input #`. Built on 2026-12-02; record in the third part of
   `tests/numbered-files/README.md`, gate
   `tests/numbered-files/fields-check.ps1`. `Input #n, X` is parsed as the
   assignment `X = InputValue(n, X)`: the library sees the kind of the
   variable through a `Variant` and the assignment converts the result. `Get`
   can be built the same way for a variable of a simple type.
5. `Open … For Binary` and `For Random`, `Get`, `Put`, `Seek`, `Loc`. Built on
   2026-12-02; record in the fourth part of `tests/numbered-files/README.md`,
   gate `tests/numbered-files/binary-check.ps1`. The runtime gained a file
   that is open for reading and writing (resource kind 6), and the state cell
   of a number now also holds what the number is open for.

VB6, probed on 2026-12-01 and 2026-12-02 for step 2 (also in the record of
step 2):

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

Left open by `Declare` (the record lists every difference from VB6): a
`ByRef … As String` parameter and a `String` result (VB6 passes a `BSTR`); a
`Type` variable for an `As Any` parameter; a `Type` that holds text or an
array; a library that keeps the address of a `Type` after the call returns
(it gets a copy made for the call); arrays as packed buffers (an element
takes eight bytes); `Optional`, object, array and `Variant` parameters;
`Err.LastDllError`, `AddressOf`, `VarPtr`, `StrPtr`, `LongPtr`, `Len` and
`LenB`. All are refused with a located reason or do not exist; none fails
silently. They are listed under "VB6 values" in `Roadmap.md`.

Left open by `Property`: a `Property Get` without a type (8/2/8, with
`Function`; done on 2026-12-04, `tests/untyped-declarations/README.md`); a property that returns an array or a `Type` value (0/8/11);
`Static`; default properties; reading a property that has only a `Let` is
reported as a member not found (0/2/11) where VB6 says "Invalid use of
property".

Left open by `ReDim` and `Erase`: `ReDim` of a name that is not declared
(0/2/10); an array declared with a size that is passed to a procedure (VB6:
error 10 for `ReDim`, `Erase` keeps the size); `ReDim A(-2147483648 To
2147483647)` is error 7 where VB6 raises none. More than one dimension
(8/3/14), an array as a member of a class or a `Type` (0/8/11) and
`LBound`/`UBound` are older limits. The first two and `On Error` not clearing
`Err` are listed under "VB6 values".

Left open by `Optional`: `Variant`, `IsMissing` and `ParamArray` (above); a
default that calls a library function on constants (0/11/27; VB6 accepts
`Len("abc")`); a default that uses a constant of another module (0/8/12);
`CallNew` on a procedure with an `Optional` parameter (0/8/91) and an
`Optional ByRef` parameter handed on to a thread (0/8/92). A literal passed to
a `ByRef` parameter is refused without parentheses (0/10/12), an older limit
now listed under "VB6 values".

Left open by `Enum`: an `Enum` in a class module (refused as a constant in a
class module is, 8/3/42); two `Enum`s of one module with a member of the same
name (0/1/1; members are constants of the module); a constant whose value uses
a member from another module (an older limit of constants).

Left open by `Select Case`: a `Variant` tested value is not tested (waits for
"VB6 values"); an object tested value needs default properties (same item).

Left open by `With`: a `Type` value (VB6 works on the variable itself; the
hidden variable would hold a copy, so it needs an alias mechanism), and an
`Object` or `Variant` (late binding, item "VB6 values"). Both are refused with
0/8/88. Release at `End With` is built but cannot be tested until classes have
`Class_Terminate`.

Left open by the numbered-file statements (each part of
`tests/numbered-files/README.md` lists its differences from VB6):

- Arrays and `Type` values in `Get` and `Put`, fixed-length strings,
  `Currency`, `Date` and `Null` in every statement, and a `Variant` variable
  in `Input #` and `Get`, which is read as the kind of value it holds.
- Text is read and written as UTF-8 and must be valid UTF-8, where VB6 uses
  the system code page and lets a `String` hold any bytes.
- A number that is not whole was printed with a full stop and up to 17
  digits. Closed on 2026-12-02 by the first step of "VB6 values"
  (`tests/number-text/README.md`).
- `FreeFile(1)`, `Width #`, `Input$`, `Lock` and `Shared` clauses, `Access`
  on a file that is not `Binary`, `Seek` as a statement without `#`, and
  `Print` without `#`.
- The file number of a statement with a list is worked out once for each part
  of the list.
- A file that another program holds open gives error 55, where VB6 gives 70.
