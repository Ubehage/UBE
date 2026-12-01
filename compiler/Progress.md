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
| `Optional` and `ParamArray` | Next. Design below |
| `ReDim` and `Erase`, `Property` procedures, `Declare` with `ByVal` at the call site, `GoSub`/`Return`, `On … GoTo`, the numbered-file statements | Not started, in this order |

Design chosen for `Optional` (not yet written; probe VB6 where in doubt):
- The procedure fills in its own defaults. A procedure with optional
  parameters receives one hidden value that says which arguments were given;
  its entry code stores the default into each parameter that was not. A caller
  passes zero or null for an argument it leaves out. A default must not be
  emitted at the call site: the storage of a node (`%temp.{Node}`,
  `%text{Node}`, text literals) exists only in the procedure the node belongs
  to, so a `String` or `ByRef` default of the callee has none in the caller.
  The hidden value is also what `IsMissing` needs.
- Places that assume an exact argument count or that a parameter's first child
  is its array shape: `SourceParser.ParseParameters` (refuses `Optional` and
  `ParamArray` through `ReadName`, 3/4) and `ParsePrimary` (an empty argument,
  2/11); `ExpressionBinder.BindCall` (`Count = Expected`, 10/11) and
  `BindArgumentValue`; `NativeExpressions.TryPrepareArguments` and `EmitCall`;
  `NativeFrames.TryProcedureStart` and `EmitFrame`; `NativeThreads` (`EmitStart`,
  `TryEmitThunk`, `EmitCaptureLayout`, `DropCaptures`), whose thunk must pass
  the hidden value too; `NativeEscapes.BuildEdges`; `NativePlanning`;
  `PrimitiveRoles.MatchesSignature`, `ManagedSupport.ValidSignature` and
  `DeclarationBinder.SelectEntry`; `DeclarationFacts` and `AggregateLayout`.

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
  (`Select Case`, `With` and `Enum` now among them).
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
