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
| The VB6 statements added on 2026-12-01 and 2026-12-02, and what each left open | `VB6-STATEMENTS.md` |

## Active task: align the compiler with the language definition

Started 2026-11-30. The language is defined by `../lang-doc/UBE-language.md`
(Visual Basic 6 plus the owner's additions). The ordered work list is the
section "Align the compiler with the language definition" in `Roadmap.md`.

**Current item: VB6 values.** Nothing is built yet.

Scope, from `Roadmap.md`: `Date` as a day count, `Currency`, `Variant` in
full, fixed-length `String`, default properties, late binding on `Object`,
VB6's implicit conversions and arithmetic result types, and the list of
smaller findings that the earlier items moved there (it is long; read it in
`Roadmap.md` before starting).

How to start:

1. Survey what the compiler does today for each part, with small programs,
   and ask VB6 for the same programs. Record the differences here. Done for
   numbers and text on 2026-12-02; see "Numbers and text: what VB6 does"
   below.
2. Split the item into steps that can each be finished, verified and pushed
   alone, as the statements item was. The first step, the conversion of a
   number to text, is done (2026-12-02; record
   `tests/number-text/README.md`). **The second is the conversion of text to
   a number**, which the compiler does through `Text.ToFloating`,
   `Text.ToInteger` and `Text.ToBoolean`: the table below says what VB6 does.
   It needs the grouping sign as well as the decimal sign;
   `System.TryLocaleSign` gives both. Until it is done, a number written to
   text on a machine with a comma is not read back by an assignment.
3. The functions VB6 programs use on values (`Len`, `Mid`, `Chr`, `Asc`,
   `UBound`, `Hex`) do not exist yet or are not reachable from a
   program, and test programs have had to work around that. Decide early
   which belong to this item and which to "VB6 strings".

### Numbers and text: what VB6 does

Probed on 2026-12-02 with VB6 6.00.9782 on a machine whose decimal sign is a
comma. `../lang-doc/UBE-language.md` (section 6, "Conversions") says the
regional settings apply where VB6 uses them.

A number to text, when it is assigned to a `String`, joined with `&`, given
to `CStr` or printed with `Print #`:

- A `Double` is written with at most 15 digits and a `Single` with at most 7,
  rounded; zeros at the end are left out. `0.1 + 0.2` is `0,3`, `1 / 3` is
  `0,333333333333333`, and `2 ^ 53` is `9,00719925474099E+15`.
- The decimal sign is the system's. A number below 1 has a zero before the
  sign: `0,5` and `-0,5`.
- Plain digits are used when the whole part has at most 15 digits (7 for a
  `Single`), and for a number below 1 when the zeros after the sign and the
  digits together are at most 15 (7): `100000000000000`, `0,00001`,
  `0,000015`.
- Otherwise the form is one digit, the sign, the other digits, `E`, a plus or
  minus and at least two digits: `1E+15`, `1,23456789012346E+15`,
  `1,23456789012345E-05`, `1E-300`, and for a `Single` `1,677722E+07`.
- `Str` writes the same digits with a full stop whatever the system says,
  without the zero before it, and with a space before a number that is not
  negative: ` .5`, `-.5`, ` 1.5E+20`. `Write #` writes that form without the
  space.
- A whole number is its digits; `True` and `False` are those words.

Until 2026-12-02 the compiler wrote the shortest text that reads back as the
same number, always with a full stop: `0.30000000000000004`, `1E14`, `1E-4`.
It now writes what is described above.

What that step taught:
- A gate that compares the text of a number must take the decimal sign from
  the machine (`[Globalization.CultureInfo]::CurrentCulture`), and a fixture
  that only uses such a text must accept both signs.
- `runtime/tests/managed-text/support-roles-check.ps1` holds the symbol
  numbers of the procedures of the real `Text.bas`; a procedure added to that
  module moves them.
- Library code that needs the bits of a `Single` or `Double` uses
  `FloatPrimitives.TryToBits` and `TryFromBits`, never the text.
- `Width` is a reserved word too.

Text to a number, when it is assigned to a number variable:

| Text | VB6 `Double` | VB6 `Long` | Today |
|---|---|---|---|
| `1,5` | 1.5 | 2 | Error 13 |
| `1.5` | 15: the full stop is the grouping sign and is passed over | 15 | 1.5 |
| `1.000,5` | 1000.5 | 1000 | Error 13 |
| `1,2,3` | Error 13 | Error 13 | Error 13 |
| `1e3`, `1E+3`, `1d3` | 1000 | 1000 | 1000 (`1d3` not tried) |
| ` 12 `, `12` and a tab | 12 | 12 | 12 |
| `&H10`, `&O17` | 16, 15 | 16, 15 | Error 13 as a `Double`, 16 as a `Long` |
| `+5`, `5-`, `(5)` | 5, -5, -5 | the same | 5; the others not tried |
| `,5` | 0.5 | 0 | not tried |
| `.5` | Error 13 | Error 13 | 0.5 |
| `5.`, `5,` | 5 | 5 | 5 |
| Empty, spaces, `abc`, `12abc`, `1 000`, `$5`, `5%`, `1e`, `0x10` | Error 13 | Error 13 | Error 13 |
| `99999999999` | 99999999999 | Error 6 | the same |
| `1e400` | Error 6 | Error 6 | not tried |
| `2,5`, `3,5`, `-2,5` | as written | 2, 4, -2 | the same with a full stop |

Text to a `Boolean`: `True`, `true` and `#TRUE#` are `True`, `False` is
`False`, and a text that is a number is `True` unless the number is zero.
Anything else is error 13. `Val` reads the number a text starts with, with a
full stop, and never fails.

Things the previous items taught, needed for this one:
- A statement that the library can carry out is parsed into an ordinary call
  of a library procedure, or into an assignment from a library function
  (`SourceParser.ParseFileStatement`, `NewLibraryCall`;
  `ExpressionBinder.FindStatementProcedure`). A value of any kind is handed
  to the library as `ByVal … As Variant`, and `VariantPrimitives.GetTag`
  gives its kind. `VB6-STATEMENTS.md` has the details.
- A library procedure that calls one that can fail needs `On Error GoTo` and
  `Err.Raise Err.Number` to pass the error on: a procedure without a handler
  skips the failed statement and goes on (`../lang-doc/UBE-language.md`,
  "Silent errors"). In a loop that means it never ends.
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
(`tests/non-vb6-forms/README.md`), the VB6 statements still missing
(`VB6-STATEMENTS.md`).

Carried over, not part of an item:
- A program that declares `Memory.CollectGarbage` and uses no `String`, array
  or object fails to build with 0/9/62 at 1:1. Older than the last item.
- `compiler/tests/ide-context/loading-check.ps1` fails now and then (a
  control returns 4, or its build fails) and passes when run again alone;
  cause not found.
- `std-lib/tests/floating-point/power.ps1` line 90 replaces library text that
  no longer exists, so that replacement does nothing.
- `ManagedMemory.Collect` still answers `Long`. It is support code the runtime
  calls, and several tests carry a copy of its declaration.
- `compiler/tests/ide-context/loading-probe.bas` skips tokens with `Line > 2`;
  correct, but no longer tied to a two-line header.
- `bootstrap/tests/concurrent-compilation/check.ps1` is one of the three known
  failing gates, so the position expectations inside it are unconfirmed.
- `bootstrap/tests/shared-storage/check.ps1`, `source-storage/check.ps1` and
  `declaration-binding/check.ps1` have each timed out at 1500 s in a full run
  (two after printing their PASS line) and pass in seconds when run again;
  cause not found.
- `bootstrap/README.md`, `bootstrap/DESIGN.md` and `bootstrap/MODULE-PARSING.md`
  still speak of "native source envelopes"; `GRAMMAR-WORDS.md` still lists
  `UBE_Name` because it is generated from the old `ube.ebnf`.

Standing arrangement with the owner: at each completed step, update the project
status in the root `README.md`, commit and push.

Paused earlier work is not in this file. The code clean-up and the
architecture-review follow-up are listed in `Roadmap.md` under "Paused earlier
work"; their notes are in `RECORDS.md`.
