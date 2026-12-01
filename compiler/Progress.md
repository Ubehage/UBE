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
| `Declare` with `ByVal` at the call site | In progress, in three steps; plan below. Step 1 (numbers, `As Any`, `ByVal` at the call site, loading) and step 2 (`ByVal … As String`, `ByVal text` for `As Any`) are done; record `tests/declare/README.md`. Step 3 (`Type`) is next |
| `GoSub`/`Return`, `On … GoTo`, the numbered-file statements | Not started, in this order |

### `Declare`: plan and what is known

Decided 2026-12-01 (design left to the agent by the owner's standing
instruction). Three steps, each with its own gate, verification and commit:

1. Numbers, `As Any`, `ByVal` at the call site, loading the library.
2. `String` arguments.
3. `Type` arguments.

Why three: the compiler holds values in another shape than a library expects.
A `String` is an opaque handle to UTF-8 text without a terminating zero, a
field of a `Type` and an element of an array take eight bytes whatever their
type, and the runtime cannot load a library yet (`LoadLibraryW` and
`GetProcAddress` are not declared and not on the reviewed import list in
`../bootstrap/tools/native-imports.ps1`).

Step 1 is built as `tests/declare/README.md` describes ("How it is built").
What a later step needs to know:
- A library procedure is an ordinary `SubNode` or `FunctionNode` whose value
  is `SourceParser.LibraryProcedure`; `DeclarationBinder.IsLibraryProcedure`
  tells. Callers are unchanged: the generated `@ube.proc.N` has the ordinary
  parameters, so marshalling of a `String` or `Type` belongs either in that
  generated procedure (`NativeIntrinsics.EmitLibraryProcedure`) or at the
  call site (`NativeExpressions.RestoreLibraryArguments` runs after the call
  and knows the argument's own type; the generated procedure does not).
- A change to the runtime text: edit the VB6 module, run
  `../bootstrap/tools/runtime-text.ps1 -Write`, correct `RuntimeLength` and
  `RuntimeByteSum` in `src/NativeLowering.bas` to the numbers the script
  names, add a new part to the list in `runtime-text.ps1`, and a new import
  to `native-imports.ps1` (then `-Write`) and to the list in
  `../bootstrap/src/NativeBackend.bas`. Build with `build-from-vb6.ps1`,
  because the seed carries the runtime.
- A new node kind must be admitted by `ProjectSyntax.IsValidProject` (the
  highest kind); otherwise every build fails with E_LOAD 1/1/0 at
  `UBECore.UBE:1:1`.
- A template must not name a value like its block (`%entry` under `entry:`).
- `Width` is a reserved word; the seed refuses it as a variable name.
- Refused in step 1 with 0/8/93: `String`, `Type`, array, object and
  `Variant` parameters, `ByVal … As Any`, a `String` result. `Optional` is
  8/3/54. `LongPtr` was not added: it needs a type of its own through the
  whole compiler and is listed under "VB6 values" with `Err.LastDllError`,
  `AddressOf`, `VarPtr` and `StrPtr`.
- Step 2 (`String`) is built as the record describes. For step 3: runtime
  text that uses the layout of a managed record (`%ube.managed.record`)
  must be in `../runtime/bootstrap/NativeManagedRuntime.bas`, after the
  layout; in `NativeProcessRuntime.bas` it does not compile. Marshalling is
  done at the call site (`NativeExpressions.PassLibraryText` before the call,
  `RestoreLibraryArguments` after it), where the argument's own type is
  known; a `Type` argument can follow the same pattern: make the packed bytes
  just before the call, read them back after it.
- A field or variable cannot be called `Name` or `Empty`; a test program
  cannot use `Len`, `Mid`, `Chr` or `Asc` yet (roadmap item "VB6 values").

What VB6 does (probe programs built with `VB6.EXE /make`, 2026-12-01):

| Question | VB6 |
|---|---|
| When is the library loaded | At the first call. A missing library is error 53, a missing procedure error 453; both can be handled, and the assigned variable keeps its value |
| `ByVal` at the call site for an ordinary `Sub` | Refused ("Type mismatch") |
| `ByVal` at the call site for a typed `ByRef` parameter of a `Declare` | Accepted; the value is passed as the address |
| `ByVal` inside `Call F(ByVal x, y)` | Accepted |
| A `String` passed `ByVal` | Converted to ANSI, and copied back after the call (`CharUpperA D` changes `D`; a buffer of 8 stays 8 long) |
| `ByVal S` where the parameter is `As Any` | The text is passed (length 5 for "seven") |
| `As Any` in an ordinary procedure, or as a result | Refused ("Expected: type name") |
| `ByVal S As Any` as a parameter | Accepted |
| A `Declare` without `Public` or `Private` | Public in a module; refused in a class, as `Public` is |
| A `Declare` after a procedure, or inside one | Refused |
| A `Declare` without `Lib`; `Declare Sub … As Long` | Refused |
| A `Declare Function` without a type | Accepted; the result is a `Variant` |
| The name of a `Declare` used twice, or also by a `Sub` | Refused ("Ambiguous name detected") |
| Too few arguments; a `Sub` used as a value | Refused, as for any procedure |
| An argument of another number type for a `ByVal` parameter | Converted |
| A variable of another type for a typed `ByRef` parameter | Refused ("ByRef argument type mismatch") |
| A literal for a `ByRef` parameter | Accepted; a copy is passed |
| `Optional`, object and array parameters; `Alias "#3"` | Accepted |
| `Err.LastDllError` | The last error of the latest library call; the next call resets it |
| Library name | With or without `.dll`, any case |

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
  (`Select Case`, `With`, `Enum`, `Optional`, `ReDim`, `Erase`, `Property`
  and `Declare` now among them).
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
  `ExpressionBinder.BindExpression` and `NativeExpressions.EmitCall` are
  close to that limit; put new work in a procedure of its own. The ordinary
  build is optimized and does not notice. Check with
  `compiler/tests/emission-cancellation/check.ps1`, which builds the
  compiler's source unoptimized, before the long run over every gate.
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
