# Compiler: the task in hand

This file holds only the task that is being worked on, its plan, its state
and what is needed to resume it. `../Hierarchy.md` says what each planning
file holds. The steps and what is finished are in [Roadmap.md](Roadmap.md).

## The task in hand: the rest of step S2

The VB6 bootstrap, the first part of step S2 of
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 11.3, is finished and verified on the VB6 virtual machine (2026-12-06).
Its record, evidence and fixes are in
[`../bootstrap/README.md`](../bootstrap/README.md), "Verification".

### Rules for working on S2 (read before writing anything)

1. **Take the first open item of the work order below, and only that one.**
   Do not skip ahead, reorder, or start an item "while waiting".
2. **S2 code is shared source**: valid VB6 within the profile of
   Target-Design 5.7, which VB6 builds into the seed. The one exception is
   work item 4 below: the library's own `WholeArithmetic` and `Machine`,
   written in full UBE (`LongLong`, intrinsics). Nothing can compile full UBE
   to a program before step S3, so it is written only after the seed's front
   end exists. Its S2 gate is that the front end checks it with zero
   diagnostics; it first runs in S4 (gate "Whole agrees", UBE build).
3. **Name the gate before writing the code.** For each item, write down
   first which gate tests it, what that gate checks, and how it runs on the
   VB6 machine. There are two ways:
   - a test `.vbp` in the gate folder that includes the module and a test
     module, as `tests/whole-agrees` does;
   - or the seed itself, through `/dump` output and diagnostics.

   If no gate can test it now, do not write it. Stop, say why, and ask.
4. **An item is finished only when its gate has passed on the VB6 machine.**
   Record here the exact commands, the check counts and the result. "It
   compiles" or "it looks right" is not finished. Parse-checking PowerShell
   is not running it.
5. **VB6 runs only on the VB6 machine**, never on the owner's PC. See
   "Working on the VB6 machine" below.
6. **When the plan seems wrong or impossible, stop and say so.** Do not work
   around it, and do not write code that cannot be tested in the hope that
   it will be.

### Work order for S2 (11.3)

1. [x] **`OperatorRules`** (Target-Design 6.9): the one table of result
   kinds and conversions for operators. Shared source,
   `../std-lib/src/portable/OperatorRules.bas`, listed in
   `../bootstrap/UBE-Bootstrap.vbp` and in `../std-lib/UBECore.UBE`;
   `Compiler.UBE` gets it with the library (5.10). Verified on the VB6
   machine 2026-12-06, all gates passing. Record:
   [`../std-lib/tests/operator-rules/README.md`](../std-lib/tests/operator-rules/README.md).
2. [x] **`SoftFloat`** (6.9): exact `Single`/`Double` arithmetic and
   conversions on IEEE bits held in a `Whole`, used by the constant folder.
   Shared source, `../std-lib/src/portable/SoftFloat.bas`, in the `.vbp` and
   `../std-lib/UBECore.UBE`; `Compiler.UBE` gets it with the library (5.10).
   Verified on the VB6 machine 2026-12-07 after the independent review's
   fixes: the five affected gates passing, the floating-point folding gate
   42 of 42 checks on 12,958,740 cases. Record (commands, counts, measured
   cost, decisions, the review and its fixes):
   [`../std-lib/tests/soft-float/README.md`](../std-lib/tests/soft-float/README.md).
3. [ ] **The front end, P0-P7b** (6.2-6.12), one pass at a time, with
   diagnostics (6.20) and `/dump`. Each pass lands with its gate, which runs
   the seed on sample sources and compares the dump or the diagnostics.

   **Done: P0, Load** (6.2), verified on the VB6 machine 2026-12-07: the
   project file and `std-lib\UBECore.UBE` read and checked, the source
   paths resolved and de-duplicated, every source file's bytes read as the
   first parallel job (`HostWork.RunWork`, `CompilerWork.DoWork`); shared
   modules `Diagnostics`, `DiagnosticText`, `TextDecode`, `ProjectFile`,
   `SourceLoad`, `CompilerWork`. Gate `tests/diagnostics` 39 of 39, all nine
   gates passing. Record (decisions, commands, counts):
   [`tests/diagnostics/README.md`](tests/diagnostics/README.md).

   **Done: P1, Decode, and P3, Scan** (6.3), verified on the VB6 machine
   2026-12-07: each module's bytes to text (UTF-8 decoded in shared source,
   other code pages by the host, the new project key `CodePage`) and its
   tokens, two parallel jobs; `/dump:tokens`; shared modules `TextBuffer`,
   `Keywords`, `SourceScan`, `TokenDump`. New gate `tests/pass-dumps` 6 of
   6; diagnostics 42 of 42; all ten gates passing. Record (decisions,
   commands, counts):
   [`tests/pass-dumps/README.md`](tests/pass-dumps/README.md).

   **Done: P4, Parse, for the language of VB6** (4a and 4b; 6.4),
   verified on the VB6 machine 2026-12-07: the syntax tree of each module,
   one work item per file, following `../lang-doc/grammar/language.ebnf`;
   every VB6 statement and declaration, expressions with E7, E8, E12, the
   parser's faults `UBE1201`-`UBE1208` in VB6's words, the nesting limits;
   `/dump:syntax`. Shared modules `SyntaxTree`, `ParseCore`,
   `ParseExpressions`, `ParseStatements`, `ParseDeclarations`,
   `SyntaxDump`. The seed parses its own shared source and the library
   with zero diagnostics (about 200 ms for P0-P4). All ten gates passing.
   Record (decisions, commands, counts):
   [`tests/pass-dumps/README.md`](tests/pass-dumps/README.md).

   **Done: 4c, P4's UBE additions**, verified on the VB6 machine
   2026-12-07: `Asm` blocks and procedures (the scanner makes an `Asm`
   procedure's body one `AsmText` token after its `Attribute` lines),
   `Intrinsic` procedures (`UBE1209`), `Native Type` with options, fields,
   procedures, `Operator`, `Convert` and `Literal`, `SyncLock`, `CallNew`,
   `As … Of`, `Exit Loop`, `Exit Operator`, `Exit Convert`. All ten gates
   passing (pass-dumps 8 of 8). Record:
   [`tests/pass-dumps/README.md`](tests/pass-dumps/README.md). P4 is
   complete.

   **Done: the constant folder (6.10)**, verified on the VB6 machine
   2026-12-07: `ConstantValue`, every operator and conversion `OperatorRules`
   names, carried out with `SoftFloat`, `Whole` and 128-bit `WideArithmetic`
   (spec 3.10, 3.11), number, string and date literals, text with the
   regional settings, `Like`. Shared modules `WideArithmetic`, `ConstantFold`,
   `ConstantText`. New gate `tests/constant-folding` 17 of 17 (6,151 cases,
   VB6's recorded probe among them); "Whole agrees" grew its 128-bit part; all
   eleven gates passing. Not built yet, reported as such: `Decimal`
   arithmetic, `Option Compare Text`, the regional words for True and False.
   Record (decisions, commands, counts):
   [`tests/constant-folding/README.md`](tests/constant-folding/README.md).

   **Done: P2, `#If` and `#Const`** (6.3), verified on the VB6 machine
   2026-12-07: in each file's scan job, directive lines read by the
   expression parser and worked out by the folder, `Directive` and
   `InactiveText` tokens, the project key `ConditionalConstants`, the names
   VB6 supplies; VB6's behaviour measured first (new probe
   `vb6-measurements/probes/directives`, 113 cases). Shared module
   `Directives`. New gate `tests/scanner-and-if` (all 113 cases agree with
   VB6 or a stated difference); all twelve gates passing. Record (decisions,
   commands, counts):
   [`tests/scanner-and-if/README.md`](tests/scanner-and-if/README.md).

   **Done: P5, Collect** (6.2, 6.6), verified on the VB6 machine
   2026-12-08: in one work item per file, the file's name table (every word
   gets its NameId; names compared without case, suffix or brackets, letters
   outside ASCII as VB6 in code page 1252) and its symbols (the module, its
   members, each procedure's parameters, locals and labels wherever they
   stand), then the names declared twice in one scope, as VB6 reports them;
   `/dump:symbols`. VB6's rules measured first (new probe
   `vb6-measurements/probes/declarations`, 101 cases). Shared modules
   `FileNames`, `Symbols`, `SymbolCollect`, `SymbolDump`; codes `UBE2002`,
   `UBE2003`. New gate `tests/declarations` (101 of 101); all thirteen gates
   passing; P0-P5 on the compiler's own source 293-298 ms (P5 about 36 ms).
   Record (VB6's rules, decisions, commands, counts, time):
   [`tests/declarations/README.md`](tests/declarations/README.md).

   **Done: P6, Declare** (6.5-6.7, 6.10), verified on the VB6 machine
   2026-12-08: after P5's barrier, on one thread, the files' names and
   symbols merged in project order into the build's tables with the scope
   index of 6.6 (lookup by procedure, block, module, project and library,
   spaces of names kept apart, ambiguity between modules); each module's
   options and `DefType`; every declaration's type (As, suffix, `DefType`,
   records, enums, native types, classes, the keyword types bound to the
   library, fixed-length strings, fixed arrays); every `Const`, `Enum`
   member and `Optional` default worked out by the folder in VB6's order;
   the x64 C layout of records and native types (`Option Size`, `Bits`,
   `Align`), a record that holds itself refused until `Link`; `/dump:symbols`
   now after P6. VB6's rules measured first (new probe
   `vb6-measurements/probes/constants`, 203 cases). Shared modules
   `ProjectNames`, `TypeTable`, `NameLookup`, `DeclaredValues`,
   `Declarations`, `TypeLayout`; codes `UBE2004`-`UBE2010`,
   `UBE3001`-`UBE3008`. New gate `tests/constants` (203 of 203); all
   fourteen gates passing; the compiler's own source and the library through
   P6 with zero diagnostics, P0-P6 390-407 ms (P6 about 50 ms). Record
   (VB6's rules, differences, decisions, commands, counts, time):
   [`tests/constants/README.md`](tests/constants/README.md).

   **Not in P6, for the passes that need them:** the graph of cycle-capable classes (7.7),
   `Implements` and the checks of a `Declare`'s signature, the lookup of
   the library's `CompilerSupport` hooks (the library has none yet), the
   sizes of the keyword types (the library has no blocks for them yet), the
   value of a named literal of a native type (reported as not built yet:
   it needs the type's own `Convert`), and a function returning an array
   (`As Long()`, which the parser does not read yet).

   **P7, Bind (6.11), in parts** (started 2026-12-08, the owner: "Yes
   please, complete the next step"):

   - [x] **7a, the bound tree of the language of VB6**: one work item per
     procedure body (`HostWork.RunWork`, job 6), names resolved by the
     lookup of 6.6 (a local only after its declaration), calls with
     `Optional`, named and `ParamArray` arguments, `ByRef` places and
     copies, assignments, `Convert` nodes by `OperatorRules`, operators by
     their rule with constants folded, `a(1)` as an element or a call,
     every statement with its own kind (labels, `Exit`, `For` counters,
     `With`); VB6's binding errors as `UBE3009`-`UBE3035`; `/dump:bound`.
     What P7 does not handle yet, and every name of VB6's library the
     library does not have yet (`Vb6LibraryNames`), is a `NotBuilt` node:
     counted, named in the build's refusal, never an error. VB6's rules
     measured first (new probe `vb6-measurements/probes/binding`, 148
     cases). Shared modules `Vb6LibraryNames`, `BoundTree`, `BindCore`,
     `BindExpressions`, `BindStatements`, `BoundDump`. New gate
     `tests/binding`. Record (VB6's rules, decisions):
     [`tests/binding/README.md`](tests/binding/README.md). Evidence: see
     "P7a verification" below.
   - [ ] **7b, the library's declarations bound to the language**: the
     keyword types' blocks and the library's `CompilerSupport` hooks, as the
     library gets them.
   - [ ] **7c, objects and classes**: `New`, `Set`, `TypeOf`, default
     members, `!`, `Me` in a class, events, `CallNew`, `AddressOf`, and the
     operators and conversions of native types.
   - [ ] **7d, the local facts of 6.11** for P7b, with the flow of `On
     Error` states.
   - [ ] **P7b, whole-program facts** (6.12).

   **P7a verification** (VB6 machine, 2026-12-08): the working tree
   copied in and `powershell -File compiler\tests\run-gates.ps1` run, all
   15 gates the change reaches (`-Since HEAD -List`): binding 148 of 148
   (all 148 cases as VB6), constants 203 of 203, declarations 101 of 101
   cases, scanner-and-if 113 of 113 cases, pass-dumps 12 of 12 (new case
   `bound`), diagnostics 49 of 49, internal-errors 110 of 110 (new phase
   `bind`), seed-builds 173 of 173, project-lists-agree 82 of 82,
   constant-folding 17 of 17, whole-agrees 36 of 36, operator-rules 128 of
   128, soft-float 42 of 42; chain and command-line failed on two stale
   expectations (step 1 with `/root` still expected exit code 2;
   `/dump:bound` still expected to be refused), fixed and rerun: chain 58
   of 58, command-line 94 of 94. The library's own code binds with no
   diagnostic. Found and fixed on the way: `Whole.bas` wrote 2^63 - 1
   without `&&` (a `Double`, which overflows; P7 reported it); a unary
   operator read node -1, because VB6 works out both sides of `Or` (an
   internal error on every build; the library's `-2147483647 - 1` and the
   `bound` dump case keep it covered); a record a function returns was
   refused as a `ByRef` argument. Time on the compiler's own source (the
   seed in `bootstrap\bin`, 5 runs): P0-P7 545-584 ms (P0-P6 was 390-407
   ms); P0-P6 with the symbols dump 438-528 ms, so P7 is about 110-150 ms
   for about 63,500 bound nodes, about 2 microseconds a node; each
   procedure is bound once and each name looked up once in the hashed
   scope index. The compiler's own source gives 104 diagnostics in P7, all
   names of the UBE host (item 5: `HostWork`, `HostFiles`, `HostText`
   members, …) and of `Whole` operations the library does not have yet
   (item 4: `WholeAnd`, `WholeOr`, `WholeXor`, `WholeNot`,
   `WholeFromText`).

   **Decisions in 7a** (the owner delegates design decisions; reported to
   him):
   - A name of VB6's library is "not built yet", not an error, until the
     library has it (S3, S4); otherwise the seed cannot take its own source
     through P7 before then. Kept from being forgotten: the gate `binding`
     fails when a listed name is already in the library, and the exit of S8
     deletes the list (`Roadmap.md`).
   - At the head of a call statement, a `.` with a space before it starts
     the arguments (`Show .X` in a `With`), as VB6 does; a change to P4.
   - Brought forward for P7 (the owner's rule in `../CLAUDE.md`): the
     operations of `Whole` and `Machine.ShiftLeft` (item 4), which the
     library's own `SoftFloat` and `OperatorRules` call.
   - Until the UBE host exists (item 5), the compiler's own `Compiler.UBE`
     cannot be bound: the gates `diagnostics` and `chain` check it through
     P6 only (`/dump:symbols`), and accept the chain's step 1 failing with
     the seed's diagnostics.

4. [ ] **The library's own `WholeArithmetic` and `Machine`**, in full UBE
   (5.6, 2.5), in `../std-lib/src/portable/`. They make
   `../std-lib/UBECore.UBE` a valid project. Start this item only when the
   front end (item 3) exists. Gate: the seed's front end checks
   `UBECore.UBE` with zero diagnostics. Their results are checked against
   the seed's `Whole` in S4. Brought forward for P6 (2026-12-08, the
   owner's rule in `../CLAUDE.md`): the type `Whole` alone, in
   `../std-lib/src/portable/Whole.bas`. Brought forward for P7
   (2026-12-08): the operations the library's own code calls
   (`WholeFromLong`, `WholeToLong`, `WholeToHex`, `WholeAdd`,
   `WholeSubtract`, `WholeMultiply`, `WholeCompare`, `WholeShiftLeft`) and
   `Machine.ShiftLeft` as an `Intrinsic` in
   `../std-lib/src/portable/Machine.bas`; the rest of the module, and the
   check against the seed's `Whole`, remain this item.
5. [ ] **A minimal UBE host** in `host/` (5.6, 11.3), listed in `Compiler.UBE`
   after the shared source. Same public names and signatures as
   `../bootstrap/host/`. With no code generation in S2, its gate is that the
   seed's front end accepts `Compiler.UBE` with it and the library. Brought
   forward for P6 (2026-12-08): the types `RegionalText` (`host/HostText.bas`)
   and `ToolRun` (`host/HostProcess.bas`) alone; the procedures remain this
   item.
6. [ ] **The S2 exit** (11.3): every S2 gate passes, ending with the seed
   running its own shared source through P0-P7b with zero diagnostics, and
   the seed's front-end time recorded.

S1 (the VB6 comparison suite) runs alongside, under the same rules.

## Carried over from the bootstrap

- **A valid build stops after P7 for now.** `CompilerCommand.Run` loads,
  decodes, scans, parses, collects, declares and binds the build, writes
  `/dump:tokens`, `/dump:syntax`, `/dump:symbols` and `/dump:bound` when
  asked (ending after the last one asked for), then refuses it with "the
  compiler's passes are not built yet after binding, so <project> was not
  compiled (<n> source files of the project and <m> of the library were
  read)", followed by the count of the parts not built yet it uses and the
  first of them, and exit code 2. Each new pass
  plugs in before that line. The gates `command-line`, `chain`,
  `internal-errors` and `diagnostics` match "passes are not built yet"; the
  step that writes the first executable changes them.
- **`../std-lib/UBECore.UBE` lists `Machine`, `WholeArithmetic`,
  `OperatorRules` and `SoftFloat`** so far. Their code binds with no
  diagnostic; it still uses names of VB6's library the library does not
  have yet (`Hex$`, `Mid$` and others), counted as not built yet.
- **`HostLimits` holds the design's values** (256 blocks, 512 expression
  levels) until the seed's stack use per nesting level is measured on the
  walks of S2 (Target-Design section 12).
- **The `UBEnnnn` codes of Target-Design 6.20** do not cover the command line
  yet.
- **Not built yet, found by the probe `declarations`:** VB6 refuses `[name]`
  in a declaration ("Expected: identifier"; `vb6-measurements/CONTROL-AND-SOURCE.md`
  S16, with the other S16 rules: a name starting with `_`, `Friend` in a
  standard module, `Len`, `CInt`, `Preserve`, `Debug` as names). These are
  rules of the parser; the probe lists the case as a stated difference.
- **Open measurements for P5:** names outside ASCII in code pages other than
  1252; events in a class module (decided without VB6, see the record).
- **S1a, still open:** whether saving the project from the IDE on a clean VB6
  keeps `VersionCompanyName=""` (5.2). This needs File > Save in the IDE on
  the VB6 machine.

## Working on the VB6 machine

VB6 runs only on the VirtualBox machine `UBE Build W11` (the owner,
2026-12-06: "Wait for the VB6 machine."; "It is yours, you have full ownership
of it. I will never click in it, I will only watch. Run it hidden when you
can."). It runs Windows 11 Pro 24H2 64-bit, with VB6 at the same path as in
`../VB6.md` and LLVM 23.1.3 in `C:\Program Files\LLVM\bin`. Its snapshot
"Prepared for builds" is the clean starting point.

- Start it with `VBoxManage startvm "UBE Build W11" --type headless`. It logs
  in by itself as `Ubehage`.
- Run commands with `VBoxManage guestcontrol "UBE Build W11" run --username
  Ubehage --password ""`. From Git Bash, set `MSYS_NO_PATHCONV=1` and write
  guest paths in single quotes; the arguments after `--` do not include the
  program's own name.
- Copy the repository in with `git archive --format=zip HEAD` and
  `guestcontrol copyto`, unpack it with `Expand-Archive` to
  `C:\Users\Ubehage\UBE`, and run the gates there.
- When done, shut it down from inside (`shutdown.exe /s /t 0` through
  `guestcontrol`), then restore "Prepared for builds". Never take a snapshot
  while it runs: a live snapshot hung for over 12 minutes on 2026-12-06.
- VB6 there shows a harmless "Data View" automation-error box at every start;
  the gates' dismisser closes it.
- Every VB6 an agent starts is closed again on every path (`/make` only, or
  the gates' `-IdeLoad` check on a copy).
