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
| `Property` procedures | Next. Notes below |
| `Declare` with `ByVal` at the call site, `GoSub`/`Return`, `On … GoTo`, the numbered-file statements | Not started, in this order |

Notes for `Property` procedures (nothing written yet; probe VB6 first):
- The words exist as tokens and are reserved (`KwProperty`, `KwGet`, `KwLet`,
  `KwSet`). `SourceParser.ParseModule` selects only `Sub` and `Function`; in a
  class a `Property` is refused with 8/3/42 there. The `'property'` case of
  `tests/class-members/check.ps1` (and `binding-check.ps1`) expects that and
  must change, as must the list of unsupported forms in `CLASS-MEMBERS.md`.
- `ParseProcedure` records the kind in `S.ProcedureKind`; `End` and `Exit`
  are matched against it, and `ExpressionBinder.CheckRoots` checks `Exit`
  again. The `.Value` of a procedure node is unused.
- `DeclarationBinder.DeclareSymbol` keys a symbol by scope, region, lookup
  domain and name and refuses a second one (0/1/1), so `Get`, `Let` and `Set`
  of one name need regions of their own, and a check against any other
  declaration of that name. `SubNode` and `FunctionNode` are tested by kind in
  many places (`CollectTop`, `CollectMembers`, `ContainerScope`,
  `CollectLocals`, `ResolveSignatures`, `IsInstanceMember`).
- A `Function` read without parentheses is refused today
  (`NameNotAValue`, 0/3/18); a property read is exactly that. An assignment
  whose target is a call ends in `TargetNotWritable`; `TryEmitAssignment` has
  no path for it.
- Sketch: keep the node kinds (`Get` is a `FunctionNode`, `Let` and `Set` are
  `SubNode`s) with a marker in `.Value`; a name or member that resolves to a
  `Property Get` is a call without arguments; an assignment to a property is
  bound and emitted as a call of the `Let` or `Set` with the assigned value as
  the last argument.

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
  (`Select Case`, `With`, `Enum`, `Optional`, `ReDim` and `Erase` now among them).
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
  `ExpressionBinder.BindExpression` is close to that limit; put new work in a
  procedure of its own.
- A test program is held to the same limit: a large `Main` fails to link
  unoptimized with `__chkstk`. Split it into functions.
- `On Error Resume Next` and `On Error GoTo 0` do not clear `Err` yet; a test
  that reads `Err.Number` after an earlier error needs `Err.Clear`.
- A class cannot have an array as a member (0/8/11); a test class that needs
  an array takes it as a parameter.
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
