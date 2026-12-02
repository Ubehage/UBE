# Compiler development handoff

This file holds only the work in progress and what is needed to resume it.
`../Hierarchy.md` defines what each planning file holds.

## Where finished records live

Other documents that say "evidence is in `compiler/Progress.md`" refer to
records that now live in these files:

| Finished work | Record |
|---|---|
| If/ElseIf condition error correction (2026-11-28) | `tests/if-errors/README.md` |
| Compiler project location and checked-in compiler project | `RECORDS.md` |
| Checked integer operations and Unicode scalar codecs | `RECORDS.md` |
| Class instance members | `CLASS-MEMBERS.md` |
| `IS_IN_IDE` and hosted execution | `IDE-CONTEXT.md` |
| Loops, `For Each` and loop dependencies (written when `Exit Loop` existed) | `LOOP-CONTROL.md` |
| Single and Double support | `FLOATING-POINT.md` |
| Managed String and text-library support | `TEXT-SUPPORT.md` |
| Concurrent compilation | `CONCURRENCY.md` |
| Runnable compiler, self-hosting, native lowering and all earlier bootstrap gates | `../bootstrap/RECORDS.md` |

## Active task: align the compiler with the language definition

Started 2026-11-30. The language is defined by `../lang-doc/UBE-language.md`
(Visual Basic 6 plus the owner's additions). The ordered work list is the
section "Align the compiler with the language definition" in `Roadmap.md`.

**Current item: the VB6 statements still missing.**

Scope, from `Roadmap.md`: `Select Case`, `With`, `Property` procedures, `Enum`,
`Optional` and `ParamArray`, `ReDim` and `Erase` as statements, `Declare` with
`ByVal` at the call site, `GoSub`/`Return`, `On … GoTo`, the numbered-file
statements. Take one statement at a time, each with its own gate and commit.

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
| The numbered-file statements | Reading done 2026-12-02 (`Open … For Input`, `Close`, `Line Input #`, `EOF`, `LOF`, `FreeFile`) and writing done 2026-12-02 (`Open … For Output`, `For Append`, `Print #`); record `tests/numbered-files/README.md`. `Write #` and `Input #` done 2026-12-02 too. Binary files are next (step 5 below) |

Left open by `GoSub`: one call of a procedure holds at most 126 `GoSub`s that
have not returned (the next is error 28); VB6 held 100,000 in the probe. The
places are cells of the frame. Listed under "VB6 values" in `Roadmap.md`.

Left open by `On … GoTo`: VB6 gives error 94 for a value that is `Null`; the
compiler has no `Null` yet, so this is not checked. It belongs to "VB6
values" in `Roadmap.md` with the rest of `Variant`.

### The numbered-file statements: plan

Surveyed on 2026-12-01, nothing built yet. What the survey found:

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
5. `Open … For Binary` and `For Random`, `Get`, `Put`, `Seek`, `Loc`.

VB6, probed on 2026-12-01 and 2026-12-02 for step 2 (now in the record of
step 2; kept here while the next steps need them):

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
`Function`); a property that returns an array or a `Type` value (0/8/11);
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

Things the previous items taught, needed for this one:
- Ask VB6 itself when a behaviour is in doubt: build a small probe with
  `VB6.EXE /make` (`../VB6.md`; `bootstrap/tools/dismiss-vb6-message.ps1`
  closes its message boxes; the project name must differ from the module name)
  and let it write its observations to a file. Two guesses about `Select Case`
  were wrong until this was done. A class file given to VB6 must have CRLF
  line endings, or VB6 reports "User-defined type not defined".
- Do not put a perl or sed one-liner with backslashes or braces on the shell
  command line: the command hook strips them and the files are garbled. Write
  the script to a file outside the repository and run that.
- A new statement can often be built from existing ones in the parser, with a
  hidden variable in a symbol region of its own
  (`DeclarationBinder.HeldValueRegion`). The type of such a variable is found
  when expressions are bound and re-applied by `ExpressionBinder.ApplyValueTypes`.
- The compiler's own source and UBECore must not use a statement the seed lacks
  (`Select Case`, `With`, `Enum`, `Optional`, `ReDim`, `Erase`, `Property`,
  `Declare`, `GoSub`, `Return` and `On … GoTo` now among them).
- A statement that is several jumps can hold each jump as a child that is an
  ordinary `GoToNode` or `GoSubNode`, as `ComputedBranchNode` does. Whatever
  looks for those kinds of node then needs no change.
- Probe VB6 before settling how a value is converted: `On … GoTo` converts to
  `Integer`, not `Long`, which only values above 32767 show.
- `And` and `Or` evaluate both sides. `If Kind = X And Plans(Scope - 1).F = 0`
  fails for a node outside a procedure (`Scope` is zero); a failure in
  planning is reported as 0/7/1 at the output file, with no source location.
- A statement that control can jump to lets go of every `For Each` and
  `SyncLock` it does not lie inside (`NativeFrames.TryLeaveConstructs`). A
  new kind of jump that comes back, as `GoSub` does, must keep them
  (`NativeFrames.HoldsSubroutineCall`).
- `sed -i` turns a CRLF source file into LF. Change sources with an editor
  that keeps line endings, and count bare LF afterwards.
- Code that walks a call must use `ExpressionBinder.CallPlace` and
  `NextCallPlace`: a parameter list can hold hidden parameters, and an
  argument list can hold left-out arguments.
- `Open`, `Name` and `Shared` are reserved words; a test program that uses one
  as a name is refused with 8/3/4.
- A changed parameter list of a `Public` procedure is caught first by the seed
  build; `build-compiler.ps1` shows the message.
- A support source in `std-lib/src` that changes must be followed by
  `runtime/managed-source-identities.ps1 -Write`, and a change to
  `compiler/llvm/templates.json` by `bootstrap/tools/llvm-templates.ps1 -Write`;
  otherwise the build stops with "identities differ" or a parity failure.
- Test fixtures are written in UBE too. A change to what the language accepts
  touches several hundred lines in `*/tests/`; a first full gate run to find
  them, before the final one, saves time.
- The compiler's own source must stay within what the seed accepts. Removing a
  form from the compiler means first rewriting the compiler's and UBECore's
  own uses of it, then removing it from the compiler and the seed.
- No procedure may grow so large that its frame needs a stack probe:
  unoptimized builds then fail to link with `undefined symbol: __chkstk`.
  `ExpressionBinder.BindExpression`, `ExpressionBinder.LookupName` and
  `NativeExpressions.EmitCall` are close to that limit; put new work in a procedure of its own. The ordinary
  build is optimized and does not notice. Check with
  `compiler/tests/emission-cancellation/check.ps1`, which builds the
  compiler's source unoptimized, before the long run over every gate. Run
  `compiler/tests/scanner-cancellation/inner-check.ps1` too: it builds a few
  modules with other procedure numbers and caught the generated lookup of
  `CompilerText.bas`, which `bootstrap/tools/compiler-text.ps1` now writes
  as parts of 64 texts.
- A test program is held to the same limit: a large `Main` fails to link
  unoptimized with `__chkstk`. Split it into functions.
- `On Error Resume Next` and `On Error GoTo 0` do not clear `Err` yet; a test
  that reads `Err.Number` after an earlier error needs `Err.Clear`.
- A class cannot have an array as a member (0/8/11); a test class that needs
  an array takes it as a parameter.
- A name or member that resolves to a `Function` is a call without arguments,
  and an assignment to a property is a call carried by the assignment node.
  Code that walks a call starts with `ExpressionBinder.FirstArgument` and
  must not assume the node is a `CallNode`.
- A change to the runtime text: edit the VB6 module, run
  `../bootstrap/tools/runtime-text.ps1 -Write`, correct `RuntimeLength` and
  `RuntimeByteSum` in `src/NativeLowering.bas` (the script only says that
  they differ), add a new part to the list in `runtime-text.ps1`, and a new
  import to `native-imports.ps1` (then `-Write`) and to the list in
  `../bootstrap/src/NativeBackend.bas`. Build with `build-from-vb6.ps1`,
  because the seed carries the runtime. Runtime text that uses the layout of
  a managed record (`%ube.managed.record`) must be in
  `../runtime/bootstrap/NativeManagedRuntime.bas`, after the layout.
- A new node kind must be admitted by `ProjectSyntax.IsValidProject` (the
  highest kind); otherwise every build fails with E_LOAD 1/1/0 at
  `UBECore.UBE:1:1`.
- A template must not name a value like its block (`%entry` under `entry:`).
- `Width`, `Name` and `Empty` are reserved words; the seed or the compiler
  refuses them as names of variables and fields. A test program cannot use
  `Len`, `Mid`, `Chr` or `Asc` yet (roadmap item "VB6 values").
- The seed stops at `MaximumProjectTokens` tokens per project ("source token
  count exceeded"); it was raised to 524,288 for `Property`.
- A long perl script in a shell heredoc can be garbled by the command hook;
  write it with the editor's file tool instead.
- The seed does not accept a function's own name read as a value in a
  condition (`If F = 0 Then` inside `F`); use a local variable.
- Diagnostic reason numbers appear in test expectations. Add new ones at the
  end; do not renumber.
- Verify in this order: `build-from-vb6.ps1 -Verify`, the item's own gate,
  `bootstrap/tests/self-hosting/check.ps1`, then `run-gates.ps1` over
  everything (about 45 minutes). Commands are in `../bootstrap/CLAUDE.md`. Do
  not edit sources while gates run.
- `git push` alone is refused because `main` has two upstream branches
  configured; `git push origin main:main` works.

Finished items and their records: VB6 source headers
(`tests/source-headers/README.md`), VB6 names and declarations
(`tests/type-characters/README.md`), forms that are not VB6
(`tests/non-vb6-forms/README.md`).

Carried over, not part of an item:
- A program that declares `Memory.CollectGarbage` and uses no `String`, array
  or object fails to build with 0/9/62 at 1:1. Older than the last item.
- `compiler/tests/ide-context/loading-check.ps1` failed once
  (`loading-o2-control0` returned 4) and has passed on every run since; cause
  not found.
- `std-lib/tests/floating-point/power.ps1` line 90 replaces library text that
  no longer exists, so that replacement does nothing.
- `ManagedMemory.Collect` still answers `Long`. It is support code the runtime
  calls, and several tests carry a copy of its declaration.
- `compiler/tests/ide-context/loading-probe.bas` skips tokens with `Line > 2`;
  correct, but no longer tied to a two-line header.
- `bootstrap/tests/concurrent-compilation/check.ps1` is one of the three known
  failing gates, so the position expectations inside it are unconfirmed.
- `bootstrap/tests/shared-storage/check.ps1` timed out once at 1500 s with an
  empty log and has passed in seconds on every run since; cause not found.
- `bootstrap/README.md`, `bootstrap/DESIGN.md` and `bootstrap/MODULE-PARSING.md`
  still speak of "native source envelopes"; `GRAMMAR-WORDS.md` still lists
  `UBE_Name` because it is generated from the old `ube.ebnf`.

Standing arrangement with the owner: at each completed step, update the project
status in the root `README.md`, commit and push.

Paused earlier work is not in this file. The code clean-up and the
architecture-review follow-up are listed in `Roadmap.md` under "Paused earlier
work"; their notes are in `RECORDS.md`.
