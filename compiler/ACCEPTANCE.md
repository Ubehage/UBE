# Compiler acceptance gates

This file says what each acceptance gate of the compiler and of the seed
must check. A *gate* is a test script that must pass before a piece of work
counts as finished. The *seed* is the VB6-built bootstrap compiler in
`../bootstrap/`. *O0* and *O2* are the unoptimized and the optimized build.

The language is defined by
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md); how a failed
statement behaves is its section 3.4. The recorded runs of the gates are in
the feature documents of this folder, in the test folders' `README.md`
files and in `../bootstrap/RECORDS.md`.

Several gates of the seed were retired on 2026-11-30 because their fixed
lists of modules had fallen behind the sources. What they protected is
covered by `../bootstrap/tests/self-hosting/check.ps1`,
`../bootstrap/tests/self-hosting/rebuild-check.ps1` and the gates under
`tests/`, `../runtime/tests` and `../std-lib/tests`
(`../bootstrap/RECORDS.md`, "Gates retired on 2026-11-30"). Their
requirements are kept below and marked "retired".

Rules for every gate:

- A program that only starts is not a pass. A gate checks values, error
  state and the path the program took.
- A gate has a control that must fail: a changed input or a changed expected
  value.
- A build that fails must leave an earlier output file unchanged.
- Earlier gates must still pass on the same final executable.

## Project-loading gate

The seed must read a `.UBE` project file and keep several source modules in
the order of the project file. Paths are resolved from the project file, not
from the working folder.

Check:

- the same result from repeated loads;
- UTF-8 decoding and source identities;
- controlled refusal of duplicate keys, paths and identities, of missing
  files, of paths that leave the project tree, of malformed text and of
  features that are not supported;
- input limits, and that loading ends within a bound.

Loading does not show that procedures are parsed, that calls between modules
work, that the entry procedure is found or that code is generated.

## Failure-flow gate

Three gates of the seed work together:

- `../bootstrap/tests/source-semantics/check.ps1` checks resolved symbols,
  the entry procedure and signatures, scalar types, `ByRef` modes, constants,
  labels and the identities of the trusted error support. What it covers and
  leaves out is in `../bootstrap/SEMANTICS.md`.
- `../bootstrap/tests/source-parsing/check.ps1` checks the structure of the
  kept syntax tree, source positions, accepted syntax, malformed and
  unsupported input, and resource bounds. It parses the failure-flow source.
- `../bootstrap/tests/native-compilation/` compiles that source and runs it.
  The source is in `../bootstrap/tests/failure-flow/`. The gate must not
  look at the name of a test and must not hold the expected results inside
  the compiled program.

Each case must observe values, error state and control flow:

| Scenario | Required observation |
|---|---|
| Success returns zero with stale Err | Caller assigns zero; old Err retained; no handler executes |
| Explicit raise | Error recorded, current procedure is left immediately and the caller's statement fails, statements after raise unexecuted |
| Failed call in assignment RHS | Old destination unchanged, remaining operands/calls unexecuted, next statement runs |
| Enabled caller handler | Handler entered exactly once; statement does not commit; ordinary following path is skipped |
| Failure received inside handler | Failed handler statement skipped; subsequent handler statement runs; no recursive entry; new Err recorded |
| Cleanup before raise | Explicit cleanup before raise observed; cleanup after raise never executed |
| Earlier ByRef side effect | Completed write retained even though call/statement later fails |
| Repeated identical error numbers | Each call fails anew; identical Err.Number does not suppress handling |
| Err.Clear | Visible record reset; later successful calls stay successful; saved handler resume state is not inferred from Err |
| Default / explicit Resume Next / GoTo 0 | Same failed-statement continuation when no label handler is enabled |
| Callee consumes a failure locally | It may continue and return success; its stale Err alone must not force its caller to fail |

## Source and semantic rejection gate

- Check the message and its place in the source for: malformed or cut-off
  input, illegal tokens, missing declarations, two names that differ only in
  case, a missing `Main`, more than one `Main`, a `Main` with the wrong
  signature, procedure endings that do not match, bad parameter types, and a
  `ByRef` argument that must be writable.
- A valid form of the language that is not built yet must be reported as not
  supported. It must not be accepted with invented behaviour.
- A constant that overflows, or a conversion of a constant that is invalid,
  is refused when the program is built. A test of a run-time failure must
  therefore use input that the compiler cannot prove invalid.
- Check a safe refusal at the limits for input, depth and number of
  diagnostics, and after an input or output failure.
- Every fix of a crash adds the smallest test that reproduces the crash.

## Generated-code and build gate

- Compile actual source fixtures at O0 and O2; compare defined observable
  behavior rather than assembly text or incidental instruction count.
- Assert the output PE machine is x64, exact exit/status, bounded completion
  and required observations. An executable merely launching is not a pass.
- Feed bad IR or a controlled failing backend into the driver and prove no
  success artifact is published. Do not overwrite an existing valid program.
- Compile the same inputs repeatedly and compare deterministic generated IR;
  per-invocation state must not leak into later compilations.
- Keep tool versions and commands in the handoff. No network fetches or
  undocumented installed prerequisites.

## Integer gate of the seed

`../bootstrap/tests/integer-types/check.ps1` checks `Byte`, `Integer` and
`LongLong` beside `Boolean` and `Long` in the seed.

- Exact lowest and highest values of each type, and refusal of a constant
  outside the range.
- The accepted conversions through assignment, `ByVal` arguments and
  function results: lowest and highest values at run time, the boundaries of
  the destination, refusal of `True` for an unsigned type, sign extension,
  wide values, and a number that becomes a `Boolean`.
- Real source at O0/O2 with input the optimizer cannot see through. Check
  the value, a fresh success, an `Err` that stays, and a destination that is
  unchanged after a failure.
- A variable passed directly to a `ByRef` parameter must have the declared
  type exactly. An argument in parentheses is a checked temporary.

The seed keeps its older rules for the kind of a written number and for
arithmetic on `Byte` and `Integer`. The rules of the language are sections
3.10 and 3.11 of `../lang-doc/language-spec.md`; the compiler's gate for them
is `tests/number-kinds/`.

This gate checks scalar values. It does not check memory layout for foreign
code, arrays, records, threads or self-hosting.

## Source-buffer and record gate (retired)

This gate was `../bootstrap/tests/aggregate-storage/check.ps1`. The script
was removed on 2026-11-30 and its fixtures on 2026-12-05
(`../bootstrap/RECORDS.md`). What it checked:

- Real UBE source that keeps bytes, token records and tree records across
  several modules and walks through them.
- Independent copies, identity of types by name, nested fields, direct
  `ByRef` aliases and array bounds given by the caller.
- Signed bounds and indexing at run time at O0/O2, with a changed input that
  the check must refuse.
- An invalid read, write or `ByRef` argument records `Err` 9, keeps existing
  destinations, and skips the remaining operands and arguments. Enabled and
  active handlers follow the failure rules.
- Aggregate paths that are not supported are refused explicitly. New limits
  of storage and layout are tested. A failed emission keeps the earlier
  output.

It covered arrays with declared fixed bounds and records of fixed size
(`../bootstrap/AGGREGATES.md`).

## Counted-buffer gate (retired)

This gate was `../bootstrap/tests/counted-buffers/check.ps1`. What it
checked:

- Real UBECore source in a project of several modules, with its primitives
  and its append algorithm run at O0/O2.
- Real descriptor lengths; byte offsets that do not depend on the lower
  bound; overlap in both directions; a copy onto itself; an end offset with
  a count of zero; the whole span checked before anything is written; a
  destination unchanged after a failure.
- The difference between a procedure that returns `False` and records the
  error, and a statement that fails: an `Err` that stays, the expression that
  goes on, enabled handlers and a failing conversion of an argument.
- Append publishes the used length only after success.
- The binding of each role to its declaration, renamed declarations, and
  ordinary names that must not get a role.
- Missing, duplicate, mismatched and unsupported metadata or signatures are
  refused with a place in the source, and the earlier output is kept.

Allocation, empty dynamic arrays, the collector and input/output were
outside this gate.

## Growing storage and kept-alias gate

`../bootstrap/tests/dynamic-storage/check.ps1` must compile real UBE source
at O0/O2 for: empty arrays, growth of arrays of numbers and of records, kept
elements where old and new bounds overlap, values set back to neutral,
independent copies, and bounds after a replacement.

- A prepared reference to an element must keep the original storage through
  later arguments, through a replacement inside the called procedure and
  through the evaluation of the right-hand side, also when it is abandoned.
- Make allocation fail at the narrow wrappers of the target. Check one
  retry, a returned `False` against a failed assignment, unchanged
  destinations, an `Err` that stays on success, and the clean-up of owners
  and borrows.
- Check the production storage quotas and the recovery after a failed
  release by the target.
- A successful disposal of the context leaves no live allocation.
- Invalid signatures and unsupported syntax are refused with controlled
  messages. Import tools that are missing or fail keep earlier output.

## Counted file input/output gate

`../bootstrap/tests/file-io/check.ps1` must compile ordinary UBECore file
algorithms and their primitives through the pipeline for several modules,
then run real file operations at O0/O2. The host reads the files back
independently and compares every byte, including zero and bytes outside
ASCII. The contracts are `../std-lib/FILE-BYTES-CONTRACT.md` and
`../std-lib/FILE-OUTPUT-CONTRACT.md`.

| Case | Required observation |
|---|---|
| Empty and bounded input | Exact result length/data; EOF is usable zero progress |
| Partial input/output | Ordinary UBE advances by confirmed progress, without repeated or omitted bytes |
| Zero write progress | Whole-output algorithm terminates with a fresh failure |
| Rejected read | Existing destination and result remain unchanged |
| Existing output path | Exclusive creation fails; earlier bytes remain identical |
| Bad span/path/mode/token | Controlled status and no accidental OS I/O |
| Aliased outputs | Rejected before mutation; a live token is not overwritten |
| Prior Err | Success preserves it while Failure becomes zero |
| Allocation failure | Bounded retry and no leaked metadata, scratch or OS handle |
| Read/write/flush failure | Exact fresh status; confirmed write progress is not represented as rollback |
| Close failure | Token remains live for retry; successful close clears it |
| Rejected open plus close failure | Caller receives the live owner for cleanup |
| Context isolation | A foreign or stale token cannot name another context's live owner |
| Disposal with live file | Reports incomplete disposal without silently closing user-owned resources |
| Explicit Raise after cleanup | A new failure reaches the caller while cleanup has already completed |

- Inject faults at the narrow wrappers of the target, and check that every
  injected path was really reached.
- Observe native calls, copies of packed bytes and the number of live
  resources.
- Add controls with a changed input or a left-out operation, so that an
  empty success cannot pass.
- Wrong types, ranks and passing modes in a signature are refused, and the
  earlier output is kept.

This gate runs on one thread. It does not show that file operations are safe
on several threads.

## Source-scanning gate

`../bootstrap/tests/source-scanning/check.ps1` must compile and run the real
scanner written in UBE and the portable UTF-8 helper, with source bytes read
through UBECore file input.

- Run at O0/O2. Compare the numeric kinds of tokens, the original byte
  spans and the UTF-16 positions with expected values that were made
  independently.
- Include comments, continuation lines, quotes inside text, the spellings of
  numbers, UTF-8 with and without a byte-order mark, malformed input, the
  limits for source and tokens, and repeated independent scans.
- A failure reports a located message and publishes no partial tokens.

The same gate runs probes for loops, operators and failed conditions:

- all forms of `Do`, and `Exit Do` for the nearest loop;
- `Or` that evaluates both sides, `Not` with the right width, and checked
  subtraction;
- a failed `If` or `ElseIf` condition records `Err` and takes the False
  branch;
- a failed `While` or `Until` condition, before or after the body, skips the
  whole loop;
- a failed statement in a body skips only itself;
- enabled and active handlers take their defined paths;
- a changed input at run time must make the observations wrong.

`syntax-check.ps1` in the same folder checks exact constant folding, which
loops are accepted, and controlled messages for malformed and unsupported
syntax.

`compiler/tests/if-errors/check.ps1 -CompilerExe <executable>` must pass
with the compiler and with a fresh seed at O0/O2. It covers block and
single-line `If`, nested `If`, several failing `ElseIf` conditions, a later
`ElseIf` that succeeds, no `Else`, a failed checked operation, operands that
are abandoned, an `Err` that stays, an explicit `On Error Resume Next`,
enabled and active handlers, and `Until` loops that end as before. A control
with a changed result must return exactly 1 instead of 0.

## Module-parser gates (retired) and source-storage gate

`../bootstrap/tests/module-parsing/` held three gates. What they checked:

- `check.ps1`: the real scanner, token helpers and parser written in UBE at
  O0/O2. Grouping of expressions as written, the order of call arguments,
  the nearest `Else`, the forms of `Do`, declarations and intrinsic
  metadata, with exact positions. A walk over every kept node of real
  compiler and UBECore modules: every node can be reached, parents and
  siblings agree, links have no cycle, and spans lie inside the source.
  Keeping a second module does not replace the first. Invalid input gives a
  located message, a public count and root of zero, and keeps the earlier
  nodes. A changed operator in the source must make an unchanged check of
  the structure fail. A `Type` that refers to itself is a case of syntax
  only.
- `token-check.ps1`: reserved and contextual words, punctuation, names in
  brackets, and the boundaries of numbers and module names.
- `allocation-check.ps1`: a fault at growth and at publication, both
  allocation attempts seen, every old field of a record kept, a retry that
  succeeds, and all owners released. Refusal of syntax nested too deeply
  and of a native call depth that is too large must end within time limits
  and publish nothing partial.

`../bootstrap/tests/source-storage/check.ps1` must use real byte patterns
across the old boundary, at the exact boundary of a transfer, over several
transfers and for input of 1 MiB.

- Check partial progress, refusal of an invalid transfer, an earlier output
  that is kept, and balanced ownership.
- A block larger than the charged quota is refused before the native
  allocation and before the quota is subtracted as an unsigned number.
- The native limits for frames and records and the existing quota stay as
  they are.
- Support that only the test driver needs must not hide a link dependency
  of the production code. Inspect the O0/O2 output of the production code
  alone.

## Declaration-binding gate

`../bootstrap/tests/declaration-binding/check.ps1` checks the binding of
declarations and signatures, not of whole expressions.

- Run real kept input of several modules at O0/O2. Check the exact
  identities of declarations, their regions, visibility, the links between
  types by name, the order and modes of parameters, and the choice of the
  entry procedure.
- Include the compiler's own source, and `Type` declarations that refer
  forward, to themselves and to each other. This does not show that such
  storage works at run time.
- Located refusal of: two names that differ only in case; a type name that
  is ambiguous, not visible or unknown; a name chosen as a type that is not
  a `Type`; an entry procedure with an invalid signature.
- Test the order of modules, separate regions for labels, independent state
  for each project, repeated binding, and controls with changed input.
- A failed append keeps every module that was committed before and
  publishes nothing of the new module, also when capacity grows.
- An allocation fault during binding keeps all earlier fields of symbols,
  sets the public count and the entry back, releases temporaries and allows
  a retry.
- Damaged extents and links and exhausted resources give a bounded failure.
  An injected refusal by native call depth must not look like success.
- Inspect the assembly of the production code alone for dependencies that
  only the test provides.

The script `append-check.ps1` of this folder was retired on 2026-11-30.

## Expression and constant-binding gate (retired)

This gate was `../bootstrap/tests/expression-binding/check.ps1`. What it
checked, at O0/O2:

- The chosen symbols, the scope, the type by name and its rank, the type of
  a scalar result and of its conversion, storage that can be written, the
  argument modes (`ByVal`, direct `ByRef`, a temporary for an argument in
  parentheses) and checked constant values.
- Real bodies of the compiler and the library, and independent requests of
  several modules. A call in a body that cannot be resolved is refused, not
  ignored.
- Qualified names, visibility, ambiguity, results of functions, references
  to fields and elements, label targets, and the trusted `Err` when a user's
  name shadows it.
- The exact extremes of whole numbers, operations with widening, overflow
  of an intermediate value, final conversions, and constants that depend on
  earlier constants.
- Fixed bounds need checked constants. An index that is known to be invalid
  is refused where the bounds are proven. A dynamic replacement, or an
  intrinsic whose effect is not checked, may make the proof of bounds
  invalid; it never removes the index check at run time.
- A changed source or run-time input must make an unchanged check fail.
- A fault at every observed allocation for candidates, index and
  publication: the old binding fields are kept, the public count is zero, a
  retry succeeds, and no allocation is live at disposal.
- Malformed input, limits of semantic depth and refusal at native entry.

The seed keeps its older rules for the kind of a written number, as said
under "Integer gate of the seed".

## Intrinsic authority and finite storage gate

`../bootstrap/tests/semantic-storage/check.ps1` must cover
(`../bootstrap/SEMANTIC-STORAGE.md`): all primitive signatures; no authority
from an ordinary name; the exact identity of arrays by name; offsets and
strides of records; fixed, dynamic and borrowed storage; finite limits and
cycles.

Its companion `allocation-check.ps1` was retired on 2026-11-30. It checked
both public passes separately at O0/O2: each observed allocation, the
earlier output that is kept, and refusal by depth.

## Native lowering gate (retired)

This gate was `../bootstrap/tests/native-lowering/check.ps1`
(`../bootstrap/UBE-LOWERING.md` gives the interface and the limits). What
it checked:

- The native driver reads the original modules at run time and calls
  `NativeLowering`. The output holds procedures generated by UBE code,
  module start-up and wrappers of primitives. No body of a user's procedure
  is put in by the host.
- Independent observations of whole numbers, control flow and errors,
  records, arrays and aliases, and files, compiled and run at O0/O2.
- The same IR from repeated runs, exact refusal of a changed input, the
  entry of the executable, the order of start-up code, and guarded
  recursion.
- The real sources of the compiler and the library lowered, and the
  resulting native objects checked.

Its `allocation-check.ps1` made every observed allocation and retry fail,
and tested malformed kept input and assets, failures of file write and
flush, and limits of depth. It required a fresh message, a refused private
stage, balanced ownership and an independent recovery. The caller closes
the stage and publishes; partial output is never a usable result. An earlier
public output must survive a failed emission or build.

## Final compiler concurrency gate

This gate is for the compiler written in UBE, not for the seed, which works
on one thread. All compiler code must follow explicit rules for ownership
and locking. Passing the ordinary tests on one thread does not show thread
safety.

- Demonstrate overlapping worker execution on independent work within a
  multi-module project. Separate compiler processes alone are insufficient.
- Compare generated IR/artifacts and ordered diagnostics with a single-worker
  baseline, across repeated runs, worker counts and varied task schedules.
  Normalize only documented nondeterministic packaging fields if applicable.
- Compile multiple independent requests concurrently in the same compiler
  process. Assert that symbols, source buffers, caches, temporary paths,
  diagnostics and failure status cannot leak between requests.
- Exercise dependency ordering, shared-data publication and competing output
  publication. No request may consume an unfinished declaration table or
  partially published artifact; failed builds retain the existing output.
- Inject worker failures and cancellation alongside successful work. Assert
  controlled completion, isolation of error state, bounded resource cleanup
  and absence of deadlock; another request must remain usable afterward.
- Review every mutable shared-state boundary and library/backend calling
  contract. Use race detection where available and repeat contention tests;
  report the tested schedules and limits rather than claiming that stress
  testing alone proves the absence of all races.

Measurements of speed must come with the evidence of overlap, so that
useful parallel work is judged apart from correctness. No fixed gain is
promised for every workload and machine.

The gate passed on 2026-11-13 for Windows x64 with one and two workers. The
record is [CONCURRENCY.md](CONCURRENCY.md).

## Self-hosting gate

Build the compiler written in UBE with the seed. Then build it again with
the result, and once more with that result. Compare the generated output of
the last two, which must be the same. Run the same positive, negative and
recovery tests with the seed and with the compilers. Report real
differences. A self-build that succeeds is not by itself a pass.

## Not covered by these gates

Complete information in `Err`, isolation of thread-local state, recovery
from a stack that the operating system exhausts, clean-up of managed
resources, release of real external resources, calls to and from foreign
code, debugging, and the correctness of the optimizer outside the checked
cases. Each needs a gate of its own before it is claimed.
