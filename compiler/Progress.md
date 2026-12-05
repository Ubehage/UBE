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

**Current item: VB6 values.** Five steps are done; the sixth is in progress.

Scope, from `Roadmap.md`: `Date` as a day count, `Currency`, `Variant` in
full, fixed-length `String`, default properties, late binding on `Object`,
VB6's implicit conversions and arithmetic result types, and the list of
smaller findings that the earlier items moved there (it is long; read it in
`Roadmap.md` before starting).

The item is split into steps that are each finished, verified and pushed
alone:

1. A number to text. Done 2026-12-02; record `tests/number-text/README.md`.
2. Text to a number. Done 2026-12-03; record `tests/text-number/README.md`.
3. The conversion functions. Done 2026-12-03; record
   `tests/conversion-functions/README.md`. They are ordinary UBE code in the
   new UBECore module `Conversion`; a program reaches a public function of
   UBECore by its plain name, and a name with a type character (`Hex$`) is
   the same function.
4. The kind of a number written in a program and of the result of an
   operator, and `&H` and `&O` numbers. Done 2026-12-03; record
   `tests/number-kinds/README.md`.
   Changed on 2026-12-04: `+`, `-`, `*`, `\`, `Mod` and the minus sign on a
   `Byte` or an `Integer` work as a `Long` (section 3.11 of
   `../lang-doc/UBE-language.md`; same record). `And`, `Or`, `Not` and the
   kinds of written numbers stay as in VB6.
5. What the fourth step left of VB6's arithmetic: a `Boolean` and a text in
   arithmetic, `Xor`, `Eqv` and `Imp` outside `#If`, `And`, `Or` and `Not`
   on a value with a fraction, and `&17`. Done 2026-12-04; same record.
   `True + 1` is a `Long` by section 3.11, not VB6's `Integer`.
6. The rest, one part at a time, each finished, verified and pushed alone:
   - `LBound` and `UBound`. Done 2026-12-04; record
     `tests/array-bounds/README.md`. They are reserved words the compiler
     carries out itself (`SourceParser.ArrayBoundNode`).
   - `Variant` in full, in parts. It comes before `Currency` and `Date`
     because both are kinds a `Variant` must carry, and because the
     findings moved here from earlier items mostly wait for it.
     - The operators on a `Variant`. Done 2026-12-04; record
       `tests/variant-operators/README.md`. The UBECore module
       `VariantOperators` works each result out; the compiler only hands
       the values over (`ExpressionBinder.BindVariantOperator`).
     - `Empty` and `Null` as values, with Null in the operators, in
       conversions and as a condition. Done 2026-12-04; record
       `tests/variant-values/README.md`.
     - Declarations without a type (`Dim x`, a parameter, a `Function`),
       with the two rules for arguments of a `ByRef` parameter that they
       need. Done 2026-12-04; record `tests/untyped-declarations/README.md`.
     - `Optional` on a `Variant` and `IsMissing`. Done 2026-12-04; record
       `tests/optional/README.md`, "A Variant that was left out". A value
       that was left out is an error value (kind 10) with VB6's number.
     - **Next:** `ParamArray`: the parser refuses it (8/3/50). It needs an
       array of `Variant` made at the call from the arguments that are
       left. After it, found with the declarations without a type and listed in
       `Roadmap.md`: `For` with a counter that is a `Variant`, and an
       element or a member of a declared type for a `ByRef` parameter that
       is a `Variant`.
   - Then `Currency`, `Date`, fixed-length `String`, default properties and
     late binding. The functions that measure
   and cut text (`Len`, `Mid`, `Left`, `Right`, `Chr`, `Asc`, `InStr`) belong
   to "VB6 strings", because what they count depends on how a `String` is
   stored (decided 2026-12-03).

What `Optional` on a `Variant` taught:
- A procedure without an error handler skips a statement that fails and
  goes on (section "Silent errors" of the language definition), so a test
  that asks for the number of an error must have its `On Error GoTo` in the
  procedure where the error happens. A handler in the caller sees nothing.
- A value the parser must make itself can be a `ValuelessNode` with a word
  of its own (`Optional` for a value that was left out);
  `NativeText.ValuelessValue` turns the word into a tag and a value.
- The runtime boxes any tag below 36 with a value of 64 bits, so a new kind
  of value in a `Variant` needs no change to the runtime.
- Record the time the compiler takes to build itself with every part (rule
  in the root `CLAUDE.md`): 52 to 55 seconds on 2026-12-04.

What the declarations without a type taught:
- A declaration without a type keeps no type tokens (`TypeFirstToken` is
  -1), as the hidden variables and parameters of the parser do. Ask
  `SourceParser.HasNoWrittenType` which of the two a node is.
- An argument for a `ByRef` parameter is bound in one of four ways
  (`ExpressionBinder.BindArgumentValue`, `ArgumentMode`): 1 a value, 2 the
  variable itself, 3 a copy in a cell of the frame, 4 a number where the
  address would be (library procedures). A copy that is given back to its
  variable after the call is mode 3 too; `ExpressionBinder.GivesBack` tells
  it from the facts on the argument, so that the planner, the frame and the
  emitter agree without a fifth mode.
- Code that takes a value out of a `Variant` needs a cell of the frame for
  the node it is emitted for (`NativePlanning.ConvertsFromVariant`);
  without it Clang reports "use of undefined value '%variant.convert…'".
  The planner and `NativeFrames` must use the same condition.
- A statement that stands for a library call (`Line Input #1, Target`) is a
  `CallNode` whose `Modifier` is not zero. A rule that makes ordinary calls
  more lenient must leave those as they are; `numbered-files` holds the
  refusals.
- Loosening a refusal: search the tests for its reason first
  (`grep -rn "8/2/8" */tests`). Three gates held programs that had to be
  refused.
- VB6 leaves the variable of a `For Each` holding nothing when the loop has
  run to its end, and raises error 92 for an array that was never sized.
  Only a row that reads the variable after the loop showed it.

What `Empty` and `Null` taught:
- UBECore is built by the seed too, and the seed does not know `Null` as a
  value. Library code never has to make one: a result that is Null is the
  Null that was handed in (`VariantOperators`). Library code must not use an
  operator on a `Variant` either (the seed refuses it); take the value out
  into a variable of a declared type first.
- A condition is emitted by `NativeExpressions.EmitCondition`, which treats
  Null as not true. Every other way out of a `Variant` goes through
  `NativeText.FromVariant` and is error 94 for Null.
- `NativeExpressions.EmitExpression` went over the frame limit with one more
  call; its branch for the minus sign and `Not` moved to
  `EmitUnaryExpression`. A new kind of node there gets one call of a
  procedure of its own and nothing else. The scratch script that found the
  procedure: write the IR of the gate's `o0` project with `--emit-llvm` and
  read the parameter list of `define … @ube.proc.<number>(`.
- A procedure of a test program with seven `Print #` statements that each
  join five texts is over the frame limit too; print once at the end.

What the operators on a `Variant` taught:
- A test program that is plain VB6 can be one `.bas` file that both VB6 and
  the compiler build (`Sub Main`, `Open "results.txt"` in the working
  folder). VB6's answers are kept beside it (`vb6-results.txt`) with the
  script that writes them (`vb6-probe.ps1`), and the gate compares line by
  line. Give the gate a switch that lists the differing lines (`-Show`).
- An operator the library carries out needs no new kind of node: the binder
  keeps the library `Function` in `SymbolIndex` of the operator's node and
  the emitter calls it with `NativeText.CallSupport` (three values at most).
  `NativePlanning` makes whatever `SymbolIndex` names reachable.
  `FindLibraryProcedure` finds a public procedure of a UBECore module by
  two names of `compiler/text/catalog.json`.
- The compiler that is being built reads the library copy that lies beside
  the compiler that builds it (`<folder>\library`). After a change to
  UBECore, `build-compiler.ps1` with the last good compiler gives a package
  with the new library in about a minute; a library the new compiler
  refuses needs `build-from-vb6.ps1` again.
- The seed accepts `Width` as a name and the compiler does not, so a
  reserved word in UBECore shows only in the second build.
- `sed -i` did turn a source file into LF again. The Edit tool keeps CRLF.
- VB6 reports `/` by zero on a `Variant` as error 6 and compares a `Boolean`
  with a `Byte` as a `Byte` (`True` is 255). Both were found only because
  the table holds every pair of kinds.

What `LBound` and `UBound` taught:
- A new kind of node that gives a value must be admitted in four places:
  `ProjectSyntax.IsValidProject` (the highest kind),
  `ExpressionBinder.BindExpression`, `NativeExpressions.EmitExpression` and
  `ManagedLayouts.NeedsTextSlot`. Without the last, giving the value to a
  `Variant` fails in Clang with "use of undefined value '%text…'".
- A gate's program that is plain VB6 can be handed to VB6 as it stands, with
  a `Sub Main` that writes what its checking functions return. That proves
  every expectation in it at once.

What the fifth step taught:
- The kind of a result is decided in one place, `ConstantValues.BinaryDomain`
  (and `ExpressionBinder.UnaryType` for a sign or `Not`). The binder writes
  the kind each side must be converted to on the node of that side, and the
  emitter converts by that alone, so a new pair of kinds needs no change in
  `NativeExpressions`.
- `ConstantValues` also serves `#If`, and `bootstrap/tests/constant-values`
  and `compiler/tests/conditional-compilation/expression-check.ps1` hold
  vectors for what it refuses. A refusal that is removed fails there first;
  run those two with the item's gate before the long run.
- A program that had to be refused can sit as a fixture of another folder
  (`runtime/tests/floating-point/frontend`). Search the tests for the
  refused form before the long run.
- VB6 is not consistent about `Mod` on a `Boolean` variable: `f Mod 2` is 1
  and `f Mod 256` is 255 where `f Mod 3`, `True Mod 2` and `CInt(f) Mod 2`
  follow the rule. The gate holds the rule; the record names the difference.
- `&` followed at once by a digit is an octal number only where a value can
  start; after a name, a number, a text or a closing bracket it joins two
  texts (`SourceScanner.StartsOctal`).

What the fourth step taught:
- The seed keeps the old rule (a number without a type character takes the
  kind of its destination, `Long` otherwise). The compiler's own source and
  UBECore are built by both, so where the kind matters write the type
  character (`8&&`, `-2147483648&&`) or start the expression from the wider
  value (`Carry + A(I) + B(I)` with a `Long` first).
- To find what a change of a rule does to the compiler's own source, let a
  compiler with a temporary report list every place where the old and the
  new rule differ, and read the list by category before changing the rule.
- An unoptimized procedure got about 6% more values, and five procedures
  went over the frame limit (`undefined symbol: __chkstk`). The linker names
  them only as `ube.proc.<number>`. To find the name: write the IR of the
  same project with `--emit-llvm`, read the parameter list and the constants
  of that `define`, and count the procedures of the module in file order
  (the numbers follow it). Read the whole list of the linker, not its tail.
- A gate's failure in the overview of `run-gates.ps1` is cut short; run the
  gate alone to see the message.

What the first three steps taught:
- A gate that compares the text of a number must take the decimal sign from
  the machine (`[Globalization.CultureInfo]::CurrentCulture`). A fixture
  that needs a text with a fraction makes it from a number (`Value = 2.5`),
  because `"2.5"` is 25 where the full stop groups digits.
- `runtime/tests/managed-text/support-roles-check.ps1` holds the symbol
  numbers of the procedures of the real `Text.bas`; a procedure added to that
  module moves them, and those of the modules after it.
- Library code that needs the bits of a `Single` or `Double` uses
  `FloatPrimitives.TryToBits` and `TryFromBits`, never the text.
- `Width` is a reserved word too.
- A text written in a program that is given to a number is read when the
  statement runs. The compiler reads a text itself only for a `Const`, for
  `#If` and to check the default of an `Optional` parameter
  (`ConstantValues.TryTextValue`, fixed form with a full stop).
- Many gates list the modules of UBECore they build. A new module must be
  added to each; new procedures in an existing module need no such change.
- A gate started without one of its mandatory parameters waits for input for
  ever. Start PowerShell with `-NonInteractive`, and read the `param` block
  first: `runtime/tests/floating-point/frontend/check.ps1` takes `-SeedExe`.
- The probe that asks VB6 holds its texts in a file in code page 1252; write
  a character outside ASCII as an escape the probe decodes, because the
  conversion to 1252 silently replaces a wide space by a space and wide
  digits by digits.
- VB6 tells an empty text from a `String` variable that was never given a
  value: the second is error 5 where the first is error 13. A probe that
  wants an empty text must assign `""`.
- A test program that reads many texts with a large exponent needs minutes;
  give its run a long deadline (the conversion-functions gate does).
- `Line` is a reserved word too.
- To get expected results from VB6 for a table: generate the VB6 probe from
  the same table the gate uses, let it write one line a row with the results
  escaped, and paste the lines into the gate. The scripts of the two last
  steps were not kept; the gates hold the tables.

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
  `ExpressionBinder.BindExpression`, `ExpressionBinder.LookupName`,
  `ExpressionBinder.BindBinary`, `ExpressionBinder.ResolveMemberValue`,
  `NativeControl.TryEmitAssignment` and `NativeExpressions.EmitCall` have
  been close to that limit and were split on 2026-12-03; put new work in a procedure of its own. The ordinary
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
  then `run-gates.ps1 -Since origin/main`. With `-Since` the runner runs only
  the gates that the files changed since that revision can affect, each of
  them whole, and lists the others as UNAFFECTED (owner's rule of 2026-12-05:
  run only the tests that are needed, and within those test everything).
  `-List` shows the choice without running anything. Without `-Since` every
  gate runs, which took 91 minutes on 2026-12-05. The rules for what a gate
  depends on are at the top of the selection code in `run-gates.ps1`; a new
  gate depends on everything unless it is listed there. The other commands
  are in `../bootstrap/CLAUDE.md`. Do not edit sources while gates run.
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
- The public manual in `../docs/` still describes numbers as before the fourth
  step: `language/topics/types.html` says a number without a type character
  is a `Long`. Not brought in line with sections 3.10 and 3.11 yet, nor
  with the fifth step (`Xor`, `Eqv`, `Imp`, a `Boolean` or a text in
  arithmetic).
- `bootstrap/README.md`, `bootstrap/DESIGN.md` and `bootstrap/MODULE-PARSING.md`
  still speak of "native source envelopes"; `GRAMMAR-WORDS.md` still lists
  `UBE_Name` because it is generated from the old `ube.ebnf`.

Standing arrangement with the owner: at each completed step, update the project
status in the root `README.md`, commit and push.

Paused earlier work is not in this file. The code clean-up and the
architecture-review follow-up are listed in `Roadmap.md` under "Paused earlier
work"; their notes are in `RECORDS.md`.
