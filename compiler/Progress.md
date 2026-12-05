# Compiler: the task in hand

This file holds only the task that is being worked on, its plan, its state
and what is needed to resume it. `../Hierarchy.md` says what each planning
file holds. Finished work is listed in `Roadmap.md`, which names the record
of each item.

## The task in hand: separate the compiler's runtime from the seed's

Started 2026-12-05. First step of the repair route the owner approved that day
(`Roadmap.md`, "Work in hand"). The item "VB6 values" below is paused until
the repair route's first steps are done.

**Why.** Today `llvm/windows-runtime.ll`, the runtime every compiled program
links, is generated from VB6 string literals: the same modules the seed embeds
(`../runtime/bootstrap/*.bas`, and `EmitMemoryRuntime` in
`../bootstrap/src/SourceEmitter.bas`, `NativeFileRuntime.bas`,
`NativeProcessRuntime.bas`). `../bootstrap/tools/runtime-text.ps1` demands the
two be identical, and `../bootstrap/tools/native-imports.ps1` demands the
seed's Windows import list equal the runtime's. So every runtime change today
must be made twice, once inside VB6 strings. The compiler's own source uses no
`String`, `Variant`, objects or floating point, so the seed never needs the
new runtime: its own copy only has to build the first compiler.

**Plan.** The emitted runtime stays byte-identical through steps 1-4, so the
move is checked by exact comparison (Architecture-Decisions, "Runtime
ownership", which puts the runtime in UBECore):

1. Write the runtime text as plain LLVM files in UBECore,
   `../std-lib/src/win-lib/runtime/`, one file per part (memory, files,
   process, managed, threads, objects), extracted once by the existing
   extraction so the bytes are identical.
2. A new tool assembles those files into `llvm/windows-runtime.ll`, checks the
   length and checksum constants in `src/NativeLowering.bas`, and derives
   `llvm/kernel32.def` from the declarations (the first half of
   `native-imports.ps1`).
3. Retire the coupling: `runtime-text.ps1` and the seed half of
   `native-imports.ps1` stop comparing the compiler's runtime with the seed.
   The seed keeps its own copy, frozen. Point `build-compiler.ps1` and the
   three gates that call `runtime-text.ps1`
   (`../runtime/tests/managed-text/metadata-check.ps1`,
   `publication-check.ps1`, `../runtime/tests/floating-point/frontend/check.ps1`)
   at the new tool, and teach `run-gates.ps1 -Since` the new source folder.
4. Update `../runtime/CLAUDE.md`, `../runtime/README.md`, `../std-lib/` and
   the records: the seed's runtime modules are the seed's alone; the
   compiler's runtime is edited in UBECore.
5. Verify: the assembled `.ll` is byte-identical to today's; the compiler
   builds itself twice with identical output; the gates `-Since` the change
   pass; self-build time is unchanged.

After this, step 2 of the route (fast managed lookup and allocation) edits
only the new runtime files.

## Paused: align the compiler with the language definition

Started 2026-11-30. The language is defined by `../lang-doc/language-spec.md`
(Visual Basic 6 plus the owner's additions). The ordered list of the work is
the section "Align the compiler with the language definition" in
`Roadmap.md`.

**Current item: VB6 values.** Its scope and its list of open points are in
`Roadmap.md` ("VB6 values: done" and "VB6 values: open"). Read the open list
before starting; it is long.

The item is split into parts. Each part is finished, verified and pushed
alone. The parts that are done are in the table "VB6 values: done" in
`Roadmap.md`.

**Next:** `ParamArray`. The parser refuses it (8/3/50). It needs an array of
`Variant` made at the call from the arguments that are left.

After it, in this order:

1. The two points found with the declarations without a type: `For` with a
   counter that is a `Variant`, and an element or a member of a declared
   type for a `ByRef` parameter that is a `Variant`.
2. `Currency`, `Date`, fixed-length `String`, default properties and late
   binding. `Variant` came before `Currency` and `Date` because both are
   kinds a `Variant` must carry.

The functions that measure and cut text (`Len`, `Mid`, `Left`, `Right`,
`Chr`, `Asc`, `InStr`) are not part of this item. They belong to "VB6
strings" (decided 2026-12-03).

Standing arrangement with the owner: at each completed part, update the
project status in the root `README.md`, commit and push.

## How to verify a part

1. `build-from-vb6.ps1 -Verify`.
2. The part's own gate.
3. `run-gates.ps1 -Since origin/main`.

- With `-Since` the runner runs only the gates that the files changed since
  that revision can affect, each of them whole, and lists the others as
  UNAFFECTED (owner's rule of 2026-12-05: run only the tests that are
  needed, and within those test everything). `-List` shows the choice
  without running anything. Without `-Since` every gate runs, which took 91
  minutes on 2026-12-05.
- The rules for what a gate depends on are at the top of the selection code
  in `run-gates.ps1`. A new gate depends on everything unless it is listed
  there.
- The other commands are in `../bootstrap/CLAUDE.md`.
- Do not edit sources while gates run.
- Record the time the compiler takes to build itself with every part (rule
  in the root `CLAUDE.md`): 52 to 55 seconds on 2026-12-04.
- A gate's failure in the overview of `run-gates.ps1` is cut short; run the
  gate alone to see the message.
- `git push` alone is refused because `main` has two upstream branches
  configured; `git push origin main:main` works.

Before the long run:

- Check the frame limit (see "The frame limit" below) with
  `compiler/tests/emission-cancellation/check.ps1`, which builds the
  compiler's source unoptimized, and with
  `compiler/tests/scanner-cancellation/inner-check.ps1`, which builds a few
  modules with other procedure numbers.
- When a refusal is loosened or removed, search the tests for its reason
  first (`grep -rn "8/2/8" */tests`). Three gates held programs that had to
  be refused. A program that had to be refused can sit as a fixture of
  another folder (`runtime/tests/floating-point/frontend`).
- `ConstantValues` also serves `#If`. `bootstrap/tests/constant-values` and
  `compiler/tests/conditional-compilation/expression-check.ps1` hold vectors
  for what it refuses. A refusal that is removed fails there first; run
  those two with the part's gate.
- A change to what the language accepts touches several hundred lines of
  test fixtures in `*/tests/`, which are written in UBE too. A first full
  gate run to find them, before the final one, saves time.

## Working notes

These are what the earlier parts taught. They are needed for the next ones.

### The seed and the compiler's own source

- The compiler's own source and UBECore are built by the seed too, so they
  must stay within what the seed accepts. They must not use `Select Case`,
  `With`, `Enum`, `Optional`, `ReDim`, `Erase`, `Property`, `Declare`,
  `GoSub`, `Return` or `On … GoTo`.
- Removing a form from the compiler means first rewriting the compiler's and
  UBECore's own uses of it, then removing it from the compiler and the seed.
- The seed keeps the old rule for numbers: a number without a type character
  takes the kind of its destination, `Long` otherwise. Where the kind
  matters, write the type character (`8&&`, `-2147483648&&`) or start the
  expression from the wider value (`Carry + A(I) + B(I)` with a `Long`
  first).
- The seed does not know `Null` as a value. Library code never has to make
  one: a result that is Null is the Null that was handed in
  (`VariantOperators`).
- The seed refuses an operator on a `Variant`. Library code takes the value
  out into a variable of a declared type first.
- The seed does not accept a function's own name read as a value in a
  condition (`If F = 0 Then` inside `F`); use a local variable.
- The seed stops at `MaximumProjectTokens` tokens for a project ("source
  token count exceeded"); the limit is 524,288.
- The seed accepts `Width` as a name and the compiler does not, so a
  reserved word in UBECore shows only in the second build.
- A changed parameter list of a `Public` procedure is caught first by the
  seed build; `build-compiler.ps1` shows the message.
- The compiler that is being built reads the library copy that lies beside
  the compiler that builds it (`<folder>\library`). After a change to
  UBECore, `build-compiler.ps1` with the last good compiler gives a package
  with the new library in about a minute. A library the new compiler refuses
  needs `build-from-vb6.ps1` again.
- To find what a change of a rule does to the compiler's own source, let a
  compiler with a temporary report list every place where the old and the
  new rule differ, and read the list by category before changing the rule.

### Reserved words

`Width`, `Name`, `Empty`, `Line`, `Open` and `Shared` are reserved words.
The seed or the compiler refuses them as names of variables and fields; a
test program that uses one as a name is refused with 8/3/4. A test program
cannot use `Len`, `Mid`, `Chr` or `Asc` yet (roadmap item "VB6 strings").

### The frame limit

No procedure may grow so large that its frame needs a stack probe. An
unoptimized build then fails to link with `undefined symbol: __chkstk`. The
ordinary build is optimized and does not notice.

- `ExpressionBinder.BindExpression`, `ExpressionBinder.LookupName`,
  `ExpressionBinder.BindBinary`, `ExpressionBinder.ResolveMemberValue`,
  `NativeControl.TryEmitAssignment` and `NativeExpressions.EmitCall` have
  been close to the limit and were split on 2026-12-03. Put new work in a
  procedure of its own.
- `NativeExpressions.EmitExpression` went over the limit with one more call;
  its branch for the minus sign and `Not` moved to `EmitUnaryExpression`. A
  new kind of node there gets one call of a procedure of its own and nothing
  else.
- The generated lookup of `CompilerText.bas` was caught by
  `inner-check.ps1`; `bootstrap/tools/compiler-text.ps1` now writes it as
  parts of 64 texts.
- The change of the number rules gave an unoptimized procedure about 6%
  more values, and five procedures went over the limit.
- A test program is held to the same limit: a large `Main` fails to link
  unoptimized. Split it into functions. A procedure of a test program with
  seven `Print #` statements that each join five texts is over the limit
  too; print once at the end.
- The linker names a procedure only as `ube.proc.<number>`. To find the
  name: write the IR of the same project (for a gate, its `o0` project)
  with `--emit-llvm`, read the parameter list and the constants of that
  `define … @ube.proc.<number>(`, and count the procedures of the module in
  file order (the numbers follow it). Read the whole list of the linker, not
  its tail.

### Adding to the parser, the binder and the emitter

- A new kind of node must be admitted by `ProjectSyntax.IsValidProject` (the
  highest kind). Otherwise every build fails with E_LOAD 1/1/0 at
  `UBECore.UBE:1:1`.
- A new kind of node that gives a value must be admitted in four places:
  `ProjectSyntax.IsValidProject`, `ExpressionBinder.BindExpression`,
  `NativeExpressions.EmitExpression` and `ManagedLayouts.NeedsTextSlot`.
  Without the last, giving the value to a `Variant` fails in Clang with "use
  of undefined value '%text…'".
- A new statement can often be built from existing ones in the parser, with
  a hidden variable in a symbol region of its own
  (`DeclarationBinder.HeldValueRegion`). The type of such a variable is
  found when expressions are bound and re-applied by
  `ExpressionBinder.ApplyValueTypes`.
- A statement that is several jumps can hold each jump as a child that is an
  ordinary `GoToNode` or `GoSubNode`, as `ComputedBranchNode` does. Whatever
  looks for those kinds of node then needs no change.
- A statement that control can jump to lets go of every `For Each` and
  `SyncLock` it does not lie inside (`NativeFrames.TryLeaveConstructs`). A
  new kind of jump that comes back, as `GoSub` does, must keep them
  (`NativeFrames.HoldsSubroutineCall`).
- A value the parser must make itself can be a `ValuelessNode` with a word
  of its own (`Optional` for a value that was left out);
  `NativeText.ValuelessValue` turns the word into a tag and a value.
- A declaration without a type keeps no type tokens (`TypeFirstToken` is
  -1), as the hidden variables and parameters of the parser do. Ask
  `SourceParser.HasNoWrittenType` which of the two a node is.
- `And` and `Or` evaluate both sides.
  `If Kind = X And Plans(Scope - 1).F = 0` fails for a node outside a
  procedure (`Scope` is zero). A failure in planning is reported as 0/7/1 at
  the output file, with no source location.
- A template must not name a value like its block (`%entry` under
  `entry:`).
- Diagnostic reason numbers appear in test expectations. Add new ones at
  the end; do not renumber.

### Library calls made by the compiler

- A statement that the library can carry out is parsed into an ordinary call
  of a library procedure, or into an assignment from a library function
  (`SourceParser.ParseFileStatement`, `NewLibraryCall`;
  `ExpressionBinder.FindStatementProcedure`). A value of any kind is handed
  to the library as `ByVal … As Variant`, and `VariantPrimitives.GetTag`
  gives its kind. `VB6-STATEMENTS.md` has the details.
- A statement that stands for a library call (`Line Input #1, Target`) is a
  `CallNode` whose `Modifier` is not zero. A rule that makes ordinary calls
  more lenient must leave those as they are; `numbered-files` holds the
  refusals.
- An operator the library carries out needs no new kind of node. The binder
  keeps the library `Function` in `SymbolIndex` of the operator's node and
  the emitter calls it with `NativeText.CallSupport` (three values at most).
  `NativePlanning` makes whatever `SymbolIndex` names reachable.
  `FindLibraryProcedure` finds a public procedure of a UBECore module by two
  names of `compiler/text/catalog.json`. The operators on a `Variant` work
  this way: the UBECore module `VariantOperators` works each result out and
  the compiler only hands the values over
  (`ExpressionBinder.BindVariantOperator`).
- A program reaches a public function of UBECore by its plain name, and a
  name with a type character (`Hex$`) is the same function. The conversion
  functions are ordinary UBE code in the UBECore module `Conversion`.
- `LBound` and `UBound` are reserved words the compiler carries out itself
  (`SourceParser.ArrayBoundNode`).
- A library procedure that calls one that can fail needs `On Error GoTo` and
  `Err.Raise Err.Number` to pass the error on. A procedure without a handler
  skips the failed statement and goes on (`../lang-doc/language-spec.md`,
  section 3.4). In a loop that means it never ends.
- Many gates list the modules of UBECore they build. A new module must be
  added to each; new procedures in an existing module need no such change.
- `runtime/tests/managed-text/support-roles-check.ps1` holds the symbol
  numbers of the procedures of the real `Text.bas`. A procedure added to
  that module moves them, and those of the modules after it.
- Library code that needs the bits of a `Single` or `Double` uses
  `FloatPrimitives.TryToBits` and `TryFromBits`, never the text.

### Calls and arguments

- Code that walks a call must use `ExpressionBinder.CallPlace` and
  `NextCallPlace`: a parameter list can hold hidden parameters, and an
  argument list can hold left-out arguments.
- A name or member that resolves to a `Function` is a call without
  arguments, and an assignment to a property is a call carried by the
  assignment node. Code that walks a call starts with
  `ExpressionBinder.FirstArgument` and must not assume the node is a
  `CallNode`.
- An argument for a `ByRef` parameter is bound in one of four ways
  (`ExpressionBinder.BindArgumentValue`, `ArgumentMode`): 1 a value, 2 the
  variable itself, 3 a copy in a cell of the frame, 4 a number where the
  address would be (library procedures). A copy that is given back to its
  variable after the call is mode 3 too; `ExpressionBinder.GivesBack` tells
  it from the facts on the argument, so that the planner, the frame and the
  emitter agree without a fifth mode.

### `Variant`, `Null` and `Empty`

- The runtime boxes any tag below 36 with a value of 64 bits, so a new kind
  of value in a `Variant` needs no change to the runtime.
- A value that was left out is an error value (kind 10) with VB6's number.
- Code that takes a value out of a `Variant` needs a cell of the frame for
  the node it is emitted for (`NativePlanning.ConvertsFromVariant`). Without
  it Clang reports "use of undefined value '%variant.convert…'". The planner
  and `NativeFrames` must use the same condition.
- A condition is emitted by `NativeExpressions.EmitCondition`, which treats
  Null as not true. Every other way out of a `Variant` goes through
  `NativeText.FromVariant` and is error 94 for Null.

### The kinds of numbers

- The kind of a result is decided in one place,
  `ConstantValues.BinaryDomain` (and `ExpressionBinder.UnaryType` for a sign
  or `Not`). The binder writes the kind each side must be converted to on
  the node of that side, and the emitter converts by that alone. A new pair
  of kinds needs no change in `NativeExpressions`.
- `And`, `Or`, `Not` and the kinds of written numbers are as in VB6.
  `True + 1` is a `Long` by section 3.11, not VB6's `Integer`.
- `&` followed at once by a digit is an octal number only where a value can
  start. After a name, a number, a text or a closing bracket it joins two
  texts (`SourceScanner.StartsOctal`).
- A text written in a program that is given to a number is read when the
  statement runs. The compiler reads a text itself only for a `Const`, for
  `#If` and to check the default of an `Optional` parameter
  (`ConstantValues.TryTextValue`, fixed form with a full stop).

### Generated files and the runtime text

- A support source in `std-lib/src` that changes must be followed by
  `runtime/managed-source-identities.ps1 -Write`, and a change to
  `compiler/llvm/templates.json` by
  `bootstrap/tools/llvm-templates.ps1 -Write`. Otherwise the build stops
  with "identities differ" or a parity failure.
- A change to the runtime text:
  1. Edit the part in `../std-lib/src/win-lib/runtime/`. Text that uses the
     layout of a managed record (`%ube.managed.record`) must come after the
     layout, in `04-managed.ll` or a later part.
  2. Run `../std-lib/tools/build-runtime.ps1 -Write`. It writes
     `llvm/windows-runtime.ll`, `llvm/kernel32.def` and the constants
     `RuntimeLength` and `RuntimeByteSum` in `src/NativeLowering.bas`. A new
     Windows function must be added to the tool's reviewed list first.
  3. Rebuild the compiler with an existing compiler (`build-compiler.ps1`);
     the seed does not carry this runtime and needs no change.

### Writing tests

- A procedure without an error handler skips a statement that fails and
  goes on (`../lang-doc/language-spec.md`, section 3.4). A test that asks for
  the number of an error must have its `On Error GoTo` in the procedure
  where the error happens. A handler in the caller sees nothing.
- `On Error Resume Next` and `On Error GoTo 0` do not clear `Err` yet. A
  test that reads `Err.Number` after an earlier error needs `Err.Clear`.
- A class cannot have an array as a member (0/8/11). A test class that needs
  an array takes it as a parameter.
- A test program that is plain VB6 can be one `.bas` file that both VB6 and
  the compiler build (`Sub Main`, `Open "results.txt"` in the working
  folder, a `Sub Main` that writes what its checking functions return).
  VB6's answers are kept beside it (`vb6-results.txt`) with the script that
  writes them (`vb6-probe.ps1`), and the gate compares line by line. That
  proves every expectation at once. Give the gate a switch that lists the
  differing lines (`-Show`).
- A gate that compares the text of a number must take the decimal sign from
  the machine (`[Globalization.CultureInfo]::CurrentCulture`). A fixture
  that needs a text with a fraction makes it from a number (`Value = 2.5`),
  because `"2.5"` is 25 where the full stop groups digits.
- A test program that reads many texts with a large exponent needs minutes.
  Give its run a long deadline (the conversion-functions gate does).
- A gate started without one of its mandatory parameters waits for input
  for ever. Start PowerShell with `-NonInteractive`, and read the `param`
  block first: `runtime/tests/floating-point/frontend/check.ps1` takes
  `-SeedExe`.
- Only a table that holds every pair of kinds, or a row that reads a
  variable after a loop, showed some of VB6's behaviour (see the next
  list). Make tables complete.

### Asking VB6

Ask VB6 itself when a behaviour is in doubt. Two guesses about
`Select Case` were wrong until this was done.

- Build a small probe with `VB6.EXE /make` (`../VB6.md`;
  `bootstrap/tools/dismiss-vb6-message.ps1` closes its message boxes; the
  project name must differ from the module name) and let it write what it
  sees to a file.
- A class file given to VB6 must have CRLF line endings, or VB6 reports
  "User-defined type not defined".
- The probe holds its texts in a file in code page 1252. Write a character
  outside ASCII as an escape the probe decodes, because the conversion to
  1252 silently replaces a wide space by a space and wide digits by digits.
- VB6 tells an empty text from a `String` variable that was never given a
  value: the second is error 5 where the first is error 13. A probe that
  wants an empty text must assign `""`.
- To get expected results for a table: generate the VB6 probe from the same
  table the gate uses, let it write one line a row with the results
  escaped, and paste the lines into the gate. The scripts of the three steps
  for number text, text numbers and the conversion functions were not kept; the gates hold the tables.

What VB6 turned out to do:

- `On … GoTo` converts its value to `Integer`, not `Long`. Only values above
  32767 show it.
- `/` by zero on a `Variant` is error 6. A `Boolean` compared with a `Byte`
  is compared as a `Byte` (`True` is 255).
- `Mod` on a `Boolean` variable is not consistent: `f Mod 2` is 1 and
  `f Mod 256` is 255, where `f Mod 3`, `True Mod 2` and `CInt(f) Mod 2`
  follow the rule. The gate holds the rule; the record names the difference.
- The variable of a `For Each` holds nothing when the loop has run to its
  end, and an array that was never sized is error 92.

### Shell and editor traps

- `sed -i` turns a CRLF source file into LF. Change sources with the Edit
  tool or an editor that keeps line endings, and count bare LF afterwards.
- Do not put a perl or sed one-liner with backslashes or braces on the shell
  command line, and do not put a long perl script in a shell heredoc: the
  command hook strips or garbles them. Write the script with the editor's
  file tool to a file outside the repository and run that.

## Paused work

The code clean-up and the architecture-review follow-up are not part of
this task. They are listed in `Roadmap.md` under "Paused earlier work";
their notes are in `RECORDS.md`, "Paused work". Known gaps that belong to no
item are in `Roadmap.md` under "Known gaps and failing gates".
