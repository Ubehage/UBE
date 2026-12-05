# Bootstrap records

This file is the lasting record of finished bootstrap work that has no feature
document or test folder of its own, as `../Hierarchy.md` describes. Each entry
says what was done, which decisions were taken, and the newest recorded run
that checked it.

## How to read the entries

- **Dates.** The work was done between 2026-11-10 and 2026-11-13. An entry
  gives a date only where one was recorded.
- **Numbers are from the day of the run.** Counts, limits and module lists
  have changed since. The limits of today are the constants in `src/` and in
  `../compiler/src/`. The record of a gate as it is today is the `README.md`
  in its test folder.
- **Tools.** Every run used VB6 6.00.9782 and Clang 23.1.3 with the LLD
  linker.
- **O0/O2** means that the generated programs were compiled and run at both
  LLVM optimization levels.
- **Evidence.** An evidence name such as `ube file io 34d6...` is a folder
  under `C:\Users\Ubehage\AppData\Local\Temp`. These folders are local to the
  machine that ran the test.
- **Command form.** Unless an entry gives another command, a run used

  `rtk proxy powershell -NoProfile -File bootstrap/tests/<script> -BootstrapExe <seed>`

  where `<seed>` is the `UBE-Bootstrap.exe` named in the entry. Without
  `-BootstrapExe` a script first builds the seed with VB6.
- **Script since removed** marks a command whose script is no longer in the
  repository. The command is kept as the record of the run. The removals are
  listed at the end of this file.
- **Sandbox.** VB6 builds and the native backend gate ran outside the
  restricted sandbox. Inside it, VB6 cannot reach the registry and the copied
  LLVM import tool cannot run. The builds made no registry change.
- **Negative control.** Many gates change one input on purpose and require the
  test to fail at an exact assertion or with an exact result. The entries call
  this a changed-input control.

## 1. VB6 can drive LLVM (2026-11-10)

Done: a minimal VB6 program wrote a fixed LLVM module. Clang compiled and
linked it for Windows x64. This showed that the bootstrap can be written in
VB6. It did not parse UBE source.

Decisions:

- The bootstrap is written in VB6. The final compiler is written in UBE and
  produces native 64-bit programs through LLVM.
- The 32-bit VB6 program writes LLVM IR as text and starts the backend as a
  separate process. It does not load a 64-bit LLVM library.
- Integers of the target program must not take over the overflow behaviour of
  the VB6 host.

Run (script since removed):

`rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/vb6-llvm/check.ps1`

Result: assertions passed for IR emission, invalid-path exit 3, x64 PE machine
0x8664 and generated-program exit 42.

## 2. Hand-written error-flow prototype (2026-11-10)

Done: a hand-written LLVM file (`probe.ll`) tried out how a failed call, `Err`
and error handlers work in native code. It was not compiler output.

Run (script since removed):

`rtk proxy powershell -NoProfile -File bootstrap/tests/failure-flow/check.ps1`

Result: O0 and O2 each produced a PE x64 image and exited with exactly 0 after
eight behaviour assertions: successful zero with stale `Err`, raise exit,
default assignment preservation with a skipped operand, caller handler,
active-handler failure, explicit cleanup ordering, preserved `ByRef` effect
and repeated equal error numbers. O2 negative controls were rejected with
exact masks 158 and 4.

`tests/failure-flow/SourceOracle.bas` and `source-oracles.json` hold the same
eight checks as UBE source. They remain, because
`tests/native-compilation/check.ps1`, `tests/source-parsing/check.ps1` and
`tests/source-semantics/check.ps1` use them.

## 3. Project loading (2026-11-10)

Done: the bootstrap loads a `.UBE` project and keeps its source modules in
manifest order in a `ProjectContext` that the caller owns. It handled several
modules from the start; no single-file compiler came first. `--check`
validates the manifest and the source file headers only and writes no output
file. The input limits are in `README.md`.

Decision: VB6 source and project files are kept with CRLF line endings, set in
`.gitattributes`. VB6 did not compile them otherwise.

Checked by `tests/project-loading/check.ps1`: exact ordered output for
multiple modules and the checked-in sample; repeated loading; Unicode/BOM
input and Unicode paths; required fields; duplicate keys, paths and
identities; malformed text and headers; path and junction escapes; input
bounds; unsupported features; exact CLI exit codes. Selected syntax and header
errors assert file name and line.

Newest run: `rtk proxy powershell -NoProfile -File bootstrap/tests/project-loading/check.ps1`
built the seed and passed 54 cases. Evidence:
`ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324`.

## 4. Lexer and parser (2026-11-10)

Done: the lexer and parser of the bootstrap keep a syntax tree for each
module. `--parse` validates the syntax; `--dump-ast` also writes inspection
records. One diagnostic ends a failed request. Limits, source ownership and
the UTF-16 span conventions are in `DESIGN.md`.

Checked by `tests/source-parsing/check.ps1`: tree ownership and reachability,
operator precedence and associativity, positional arguments, parameter modes,
`If` branch structure, exact source spans, comments and continuations, bracket
escaping, multi-module order and qualified-call syntax. `SourceOracle.bas`
parses with all eight public checks represented. Negative cases assert
diagnostic categories and locations, no partial success on an error in the
second module, and the bounds on token length, token count, aggregate tokens,
nodes and expression nesting. A valid request succeeds after invalid ones.

Newest run: 37 cases. Seed:
`C:\Users\Ubehage\AppData\Local\Temp\ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324\build\UBE-Bootstrap.exe`.
Evidence: `ube source parsing 0272c5bc-4187-4662-8099-5e6abfb55ad2`.

## 5. Semantic checker (2026-11-10)

Done: the semantic pass resolves symbols, checks scalar types and constants,
validates `Main` and binds the trusted error-support declarations.
`SEMANTICS.md` is its contract.

Deferred at that time and listed in `SEMANTICS.md`: hex and octal
interpretation, mixed Boolean/integer operator domains, cross-module
required-constant dependencies, and package/module three-part qualifiers that
collide.

Checked by `tests/source-semantics/check.ps1`: declaration and entry
identities, module/package visibility and ambiguity, shadowing, duplicate and
undeclared names, exact signatures, conversions, `ByRef` aliases versus
temporaries, constant boundaries, labels and handlers, exact label targets,
64-bit `And` intermediates and trusted `Err` roles. `SourceOracle.bas` binds
to the trusted error operations; an ordinary user module named `Err` does not.
Negative diagnostics assert locations, a failed analysis publishes no partial
result, and the symbol and depth limits are refused cleanly. No source
procedure is run by this gate. The lookup-work guard has no test at its
threshold.

Newest run: 76 cases, same seed as entry 4. Evidence:
`ube source semantics f1a0f639-e030-437e-aea5-3967096a7494`.

## 6. Scalar source to native code (2026-11-10)

Done: the emitter lowers the bound trees to LLVM and the backend builds
Windows x64 executables. Conversions, argument modes, exact constants and
trusted declaration roles feed lowering directly. Behaviour is not inferred
from fixture names or from the spelling of ordinary user procedures.
`LOWERING.md` records the internal result/context ABI and the numerical
limits.

At that time the bootstrap rejected a root `Raise`, lifecycle hooks, possible
initializer cycles, and an `If` whose condition could fail. The `If` rejection
was replaced later, during the work of entry 13. Since then
`tests/native-compilation/check.ps1` builds an `If` whose condition can fail
and runs it, with exact results for a successful and a failed condition at
O0/O2. The other rejection and output-preservation assertions of the gate did
not change.

Tools of the first run: Clang 23.1.3, LLVM revision
`0d261d1ca552c95a8f007e061c787ac7132fbcbc`, with the installed LLD linker.

Checked by `tests/native-compilation/check.ps1`:

- `SourceOracle.bas` is compiled and all eight public checks are called
  separately with volatile input 1. Each must report fresh success and result
  zero at O0 and O2. With harness input zero the same generated code must
  return exactly mask 255.
- Multi-module executables assert forward and once-only initialization,
  neutral failed initializers, expression and argument order, direct `ByRef`
  aliases, discarded grouped temporaries, declaration re-execution,
  Boolean/Long conversions, run-time arithmetic and narrowing failures, sticky
  `Err`, consumed callee failures, explicit handler modes, `Err.Clear` while a
  handler is active, and guarded recursion (`Err` 28). An ordinary user module
  named `Err` stays ordinary. Demo returns 42; `Sub Main` returns 0.
- The output is an AMD64 PE file and the LLVM is repeatable.
- The previous output keeps its hash after a source failure, a missing Clang,
  a nonzero backend exit, a backend that reports success without output, a
  timed-out backend, an input/output collision and an unsupported or
  over-limit emission. A preserved executable still returns 42. The driver
  contains and ends the timed-out backend.
- Frame and parameter limits are exercised. The exact IR-size, scan-budget and
  log-size thresholds are not tested.

The first test harness used dynamic `alloca` and so needed `__chkstk` at link
time. The harness now uses its own static context storage. No production
workaround and no external runtime was added.

The gate had 23 groups on 2026-11-10. Newest run: 26 groups. Evidence:
`ube native compilation 4ffb63f9-4dbd-4425-9054-7b9abf2ec607`. The seed of
this run was not recorded by path; it was the seed with per-scope indexes
(entry 18).

## 7. Integer storage and conversion (2026-11-10)

Done: `Byte`, `Integer` and `LongLong` storage, parameters and results, with
checked conversions and authoritative integer suffixes. `DEPENDENCIES.md`
records what the compiler source needed. No new tool dependency, target ABI or
operator family was added.

Checked by `tests/integer-types/check.ps1`: exact bounds, constant typing from
the destination, the authoritative `%`, `&` and `^` literal suffixes,
agreement of suffixes between declaration and use, `Byte`-to-`Integer`
promotion, and typed `ByRef` alias and temporary bindings. Generated native
code runs at O0 and O2 with volatile harness input. The 25-cell scalar matrix
covers assignment, `ByVal` and result conversions. 113 more run-time boundary
cases cover source minima, maxima and zero, and destination bounds plus and
minus one where the source type can hold them. A failure must keep the
destination sentinel and record `Err` 6; a success must report fresh success.
The four-check input-zero negative control returns exact mask 15. Known
invalid constants and all 20 incompatible direct `ByRef` pairs are rejected,
and a failed emission keeps the earlier LLVM output.

Newest run: 46 groups, seed as in entry 6. Evidence:
`ube integer types 205c50f9-ac87-49a0-8bdb-30c8e92d1fd9`.

## 8. Fixed arrays and records (2026-11-10)

Done: `Type` records with scalar fields and fixed rank-one arrays, including
arrays of records, checked field and index access, `ByRef` borrowing, and
independent copies of records and of arrays with the same known bounds. The
storage is fixed and owned, not taken from the heap at run time.
`AGGREGATES.md` is the contract.

Checked by `tests/aggregate-storage/check.ps1` (script since removed):

- UBE source keeps ASCII/UTF-8 bytes, token spans and linked tree records,
  walks them, copies independent values and uses nested fields, record
  equality, aliases and parameter bounds. Four checks run at O0/O2 with
  volatile input; changing the tree-start input returns the exact
  negative-control mask 1.
- Invalid reads, destination indexes and `ByRef` arguments record `Err` 9,
  keep the destination and skip the remaining operands and arguments. Enabled
  and active handlers are exercised. Singleton arrays at both `LongLong`
  extremes stay usable through `ByRef` with run-time indexes.
- Inspection asserts nominal identities, field ownership and offsets,
  declaration scopes, array shapes and resolved accesses. Bracketed
  intrinsic-name types stay nominal, and escaped type names keep the
  AST/SYMBOL/BOUND record framing.
- Negative cases reject unsupported aggregate paths and check the limits on
  array elements, flattened records, recursive layout visits, total module
  storage and copy-snapshot frames. A failed emission keeps the earlier
  output.

The first run was `rtk proxy powershell -NoProfile -File bootstrap/tests/aggregate-storage/check.ps1`
and passed 38 groups. The count became 35 with entry 10, because three
rejection cases were then accepted: dynamic declarations, copies between
different bounds and copies with unknown bounds.

Newest run: 35 groups, seed as in entry 6. Evidence:
`ube aggregate storage a179a448-b6a4-44cf-8a20-a7d144e54c11`.

## 9. Counted buffers and the first UBECore source (2026-11-10)

Done: exact binding of the `Intrinsic` declarations `Array.Length` and
`Memory.CopyBytes`, and `AppendBytes` as ordinary UBECore source. The
operations use fixed arrays and allocate nothing. A primitive that answers
`False` is kept apart from a statement that failed. `COUNTED-BUFFERS.md` is
the contract.

Checked by `tests/counted-buffers/check.ps1` (script since removed):

- The gate binds the real UBECore project and compiles its portable sources
  with independent fixtures. Five native checks run at O0/O2: copying, usable
  primitive status, append success and failure, append validation, and a
  conversion that fails before the call. A changed volatile input produces
  exactly mask 5, which detects the copy and append observations.
- Assertions cover varied and negative bounds, finite-record lengths, a
  `LongLong`-minimum singleton, overlap in both directions, self-copy,
  zero-count endpoints, extreme `Long` spans, unchanged destinations, sticky
  `Err`, continued eager evaluation after `False`, and the jump to a handler
  when a statement really fails. A narrowing argument failure records `Err` 6
  and keeps the receiving `Boolean`, separately from a primitive `False`.
- Binding assertions tell renamed and case-folded primitive roles from
  ordinary source procedures of the same name. Seventeen malformed or
  unsupported binding cases pass, as do the different treatment of `Main` in
  an executable and in a library, and the keeping of the earlier output after
  a failed emission.

Newest run: 25 groups, seed as in entry 6. Evidence:
`ube counted buffers b5027ffc-775c-40fe-8a9c-2b7316426f49`.

## 10. Dynamic arrays and kept element aliases (2026-11-10)

Done: dynamic rank-one arrays of scalars and finite records,
`Array.TryResize`, `Array.TryCopy`, and independent array assignment with
changed bounds. `DYNAMIC-STORAGE.md` is the contract.

Decision: when an array is resized or replaced during a call, an element that
was passed `ByRef` keeps the original element storage alive until the call
ends.

Two fixes came with it. Borrow slots are reused per statement; before that
they added up per expression and the frame grew. The backend deadline probe
checks the elapsed time and the exact time-out diagnostic; before that an
earlier import-tool failure could pass that assertion wrongly.

Checked by `tests/dynamic-storage/check.ps1`: real UTF-8 bytes and token
records, keeping of the index intersection, neutralization, independent
copies, prepared aliases across later arguments, callee and right-hand-side
changes, abandonment, local cleanup, allocation retry, release of owners and
borrows, failure paths with prepared addresses, the real charged-byte quota,
and zero live allocations after disposal. Fault injection on the target checks
retry and recovery from a failed release without test flags in production
code. The 64 MiB quota includes allocation headers and page rounding. The
quota of 4,096 live blocks exists but this gate does not reach it.

Newest run: 41 groups, seed as in entry 6. Evidence:
`ube dynamic storage 669a3029-2461-4c0c-9ab8-c18c2c5ac6f6`.

## 11. Host error-handler correction (2026-11-10)

Done: the `Unexpected` handler of `BootstrapMain` resumes at a separate
reporting label before it enables `On Error Resume Next`. This leaves the
active VB6 handler, so a second error during diagnostic output is suppressed
and the process exits 1.

Run (script since removed):

`rtk proxy powershell -NoProfile -File bootstrap/tests/host-error-recovery/check.ps1`

Result: passed four synthetic cases that use the real recovery tail of `Main`.
The old tail lets a reporting error escape to the test caller (exit 77). The
corrected tail exits 1 both with and without that second error. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube host error recovery c0a7e73e-52f8-41f5-8e65-1d0c2da66e5c`.

## 12. Counted file input and output

Done: reading and writing files as counted bytes. `FILE-IO.md` is the
contract. The `File.*` signatures were compared with the two removed contracts
at revision 1376e39f.

Decisions:

- A writable file is created exclusively, through `File.TryCreateNew`.
- Bytes are packed and unpacked within a fixed bound, because a `Byte` is
  held in an i64 cell.
- The read, open, close, write and flush signatures use the existing
  `Intrinsic` attribute mechanism. The parser and the binding dump did not
  change.
- Run-time alias checks compare the real addresses of scalar outputs before
  writing them.
- Ordinary UBECore source, `TryReadAllBytes` and `TryWriteAllBytes`, holds the
  policy for progress, cleanup and publication.

Limits at that time: an array held at most 4,096 elements, so a transfer was
bounded by that, although the role allows 65,536 bytes. Each file owns a
12,296-byte scratch payload charged at 16,384 bytes, and transfers allocate no
new scratch. The registry holds 64 file owners.

Checked by `tests/file-io/check.ps1`: UBE source at O0/O2, independent bytes
on disk, empty and full 4,096-byte files, partial progress, end of file and
growth, rejection of a zero write, keeping of data after a read failure,
exclusive creation, sticky `Err`, exact signature binding, invalid output
aliases, and explicit cleanup before `Raise`. Fault injection observes real
calls and allocations, including a retry after one failure and primary `Err` 7
surviving cleanup `Err` 57 with a kept token. All native scenarios require
balanced file owners and allocator blocks after disposal. The 64-owner limit,
slot reuse, stale and foreign tokens and the refusal to dispose live files are
exercised. The same generated program passes the production
`--build`/link/entry path; creating again keeps the earlier bytes. A changed
run-time input must make the oracle fail. Packing stores are counted: the
short-write case packs 4,810 bytes for a 256-byte result, so no zero-copy cost
is claimed. Exhaustion of the process-wide token counter and concurrent I/O
are not tested.

Newest run: 56 groups. Evidence: `ube file io 34d64f2b-84cb-4b2b-b2d2-997c894b8ba9`.
`tests/open-file-bytes/README.md` records this run and names its seed:
`C:\Users\Ubehage\AppData\Local\Temp\ube system primitives 74f4f9c9-eb02-4e20-a63e-871e3d04c435\build\UBE-Bootstrap.exe`.

## 13. Source scanning

Done: `Do` loops, subtraction, `Or` and `Not` in the bootstrap, and a scanner
written in UBE that scans kept UTF-8 bytes, with a portable UTF-8 helper.
`SOURCE-SCANNING.md` is the contract. The scanner keeps its state in storage
owned by the caller and has no changeable global state.

Decisions:

- At that time a failed `If` or `Do` condition skipped the whole construct.
  The rule of today is in `../lang-doc/language-spec.md`, section 3.4.
- The scanner helpers pass a failure on explicitly to the public status and
  diagnostic boundary. Before that, a failed helper call near the call-depth
  limit could be swallowed and the cursor did not advance. The boundary writes
  its emergency diagnostic without another helper call, so reporting needs no
  extra call-depth slot.

What the scripts in `tests/source-scanning/` check:

| Script | Checks |
|---|---|
| `check.ps1` | Real file reads, all seven token fields, byte and UTF-16 positions, BOM, continuations, exact diagnostics for malformed input, and the byte and token bounds. It scans the checked-in Arithmetic example and rejects a token kind changed on disk. The control-flow source returns exactly zero at O0/O2 and exactly 22 for the changed run-time input. |
| `syntax-check.ps1` | Focused parser and binder cases, with exact constant values and located negative diagnostics. |
| `utf8-check.ps1` | Strict scalar encodings, widths, overlong, surrogate, out-of-range and truncated sequences, invalid offsets and array bounds, zeroed widths on failure and kept `Err` on success. A negative volatile-input control is rejected at exact case 1. |
| `allocation-check.ps1` | Four injected allocation stages each fail the allocation and the retry: first token growth, expanded growth, final shrink and publication copy. Count stays zero, all seven earlier sentinel token fields survive, `Err` is 7, and the successful retry keeps that `Err`. Two owners are kept before disposal and no allocation is live after it. Depths 249 through 256, with quoted and ordinary source, finish within five seconds. Positive and negative source lower bounds are rejected before publication. A failure diagnostic from an entered scanner call carries one-based UTF-16, line and column coordinates. |

Newest runs:

| Script | Passed | Evidence |
|---|---|---|
| `check.ps1` | 86 groups | `ube source scanning d5824b74-6c33-4f56-aff4-b1e9847a5380` |
| `allocation-check.ps1` | 42 | `ube scanner allocation 2ec3087c-0826-42ed-a245-808f45b0fab5` |
| `syntax-check.ps1` | 13 | `ube scanning syntax 2e85da1b-be12-4779-bebf-f67c6f059421` |
| `utf8-check.ps1` | 37 assertions at O0/O2 and negative control | `ube utf8 widths 9f3c232b-18e0-4935-9729-f1701bb8ef5f` |

Seeds: `check.ps1` used
`C:\Users\Ubehage\AppData\Local\Temp\ube project loading dbd30a59-26f6-43b5-a9d9-e3b4c6143261\build\UBE-Bootstrap.exe`;
the other three used the seed of entry 4.

## 14. Module parsing and source storage

Done: the scanner, token helpers and parser written in UBE build syntax trees,
owned by the caller, for the modules the bootstrap accepts, including their
own source. Binding, layout and code generation still ran in the VB6 bootstrap
at that time. A `Type` that refers to itself was covered as syntax only.
`MODULE-PARSING.md` is the contract.

Decision: a candidate tree is published only on success. A failure keeps the
earlier node storage and resets the public count and root.

Limits at that time: source and array capacity 1,048,576 bytes or elements;
65,536 tokens and nodes; syntax depth 48; file transfers of at most 65,536
bytes; 64 MiB live heap; 4,096 live allocations; 256 run-time frames;
4,096-byte path bound.

Checked: tree links and reachability, source spans, independent trees,
precedence, declarations, calls, control flow, malformed tokens and bounded
nesting. The changed-source control fails at the exact expected assertion.
Allocation tests inject a failure at all three growth allocations and at
publication, then check kept storage, released temporaries and a successful
retry. Depth tests end within their deadlines with complete or kept output.
Separate O0/O2 assembly checks of production code alone exclude a hidden
stack-probe dependency. The source-storage gate covers real large files,
transfer boundaries and quota rejection.

Recorded runs (the three `module-parsing` scripts were since removed):

| Script | Passed | Evidence |
|---|---|---|
| `module-parsing/check.ps1` | 27 cases, 6,394 assertions at each O0/O2 | `ube module parsing fe191433-bff1-475e-9d9b-9b036037622a` |
| `module-parsing/token-check.ps1` | 4 native runs, 929 tokens, 34 comparisons | `ube syntax tokens 43b0917a-e2fe-4a95-83f8-e0fb1c8690ff` |
| `module-parsing/allocation-check.ps1` | 26 | `ube parser allocation 254cc188-7518-4d37-8687-ceeed368d2a9` |
| `source-storage/check.ps1` | 16 | `ube source storage 2d484b1d-fb3e-41ca-9eb0-e6c0cb074333` |

Seeds: `module-parsing/check.ps1` used the `dbd30a59` seed of entry 13. The
other three used
`C:\Users\Ubehage\AppData\Local\Temp\ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324\build\UBE-Bootstrap.exe`.

The `source-storage` run in this table is not the newest recorded one.
`tests/open-file-bytes/README.md` records a later run of the unchanged
`source-storage/check.ps1` on 2026-11-13, in which all 16 checks passed.
Evidence: `ube source storage 7bac15d7-7be9-472e-be33-c14fd86a1b36`.

## 15. Declaration binding

Done: `ProjectSyntax` keeps the ordered modules in flat source, token and node
pools owned by the caller. `DeclarationBinder` collects scoped declaration
identities and resolves declared scalar and nominal types, signatures and the
executable entry. `Type`s that refer forward, to themselves or to each other
resolve as edges of a nominal graph. These are declaration facts; they say
nothing about run-time layout. No new VB6 host feature or UBECore primitive
was needed, and no changeable global compiler state was added.
`DECLARATION-BINDING.md` is the contract.

This pass accepts an unresolved call inside a body. Bodies are checked by the
next pass (entry 16).

Limits at that time: the earlier parser corpus measured 1,203 symbols and
18,008 nodes. The binder keeps the 16,384-symbol boundary. The project pools
allow 128 modules, 1 MiB of bytes in total, 262,144 tokens and 65,536 nodes
under the 64 MiB heap quota. These bounds are independent; they do not promise
that all maxima can be allocated at once.

Checked:

- `check.ps1`: real compiler and library declarations, identity and scopes,
  visibility, parameter and field order, entry selection, nominal recursive
  graphs, original diagnostic coordinates in a second module, repeatability
  and isolation. It accepts exactly 16,384 symbols and rejects 16,386 with the
  symbol-limit diagnostic. Invalid spans, windows and package names and
  parent/sibling cycles are refused without replacing older results. Changing
  `Friend` to `Public` fails exact assertion 814. Assembly of production code
  alone, at both optimization levels, does not depend on the stack-page helper
  of the test driver.
- `allocation-check.ps1`: all eight allocation sites fail, with retries. All
  16 old symbol fields are kept, the public count and entry are reset, and the
  next attempt succeeds. Native depth refusal is tested through depth 256.
- `append-check.ps1` (script since removed): all nine scanner, parser and
  arena allocation sites fail; depth refusal and ten metadata corruptions are
  tested; a failure is injected after new byte and token tails were written.
  Every committed prefix and count stays unchanged.
- All disposal checks require zero live allocations. The guard of four million
  lookup steps has no test at its exact threshold.
- `handler-scope-check.ps1`: the state of `On Error` belongs to one call of a
  procedure, also in recursion. A called procedure does not take over or
  change the handler of its caller, and a return needs no `On Error GoTo 0`.
  `Err` is separate from that state. The gate shows reset isolation between
  caller and callee, active recursive handlers, default state on recursive
  entry, return without reset, and shared sticky `Err`. Changing the volatile
  recursion depth fails exact assertion 23. No runtime change was needed.

Newest runs:

| Script | Passed | Evidence |
|---|---|---|
| `declaration-binding/check.ps1` | 31 cases, 19,239 assertions at each O0/O2 | `ube declaration binding a4b72661-24fc-46ee-9870-bdd150385251` |
| `declaration-binding/allocation-check.ps1` | 34 allocation/depth checks | `ube binder allocation fc834448-1d00-4331-b0e9-84647d98ab22` |
| `declaration-binding/append-check.ps1` | 56 allocation/depth/corruption checks | `ube project append c3b617ff-dc8b-45c7-9541-528cc7ffc2f5` |
| `declaration-binding/handler-scope-check.ps1` | O0/O2 success and exact negative control | `ube handler scopes fc10a9cf-046d-4eca-81e4-fdc45c6ff82f` |

Seeds: `check.ps1` used the `dbd30a59` seed of entry 13. The other three used
`C:\Users\Ubehage\AppData\Local\Temp\ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324\build\UBE-Bootstrap.exe`.

A run of `check.ps1` once passed its unchanged 30-second Clang deadline while
other tests loaded the machine. The unchanged gate passed when run again. No
assertion was relaxed.

## 16. Expression and constant binding

Done: `ExpressionBinder` checks references, calls, assignments, result and
argument conversions, `ByRef` storage, labels and conditions over the kept
multi-module syntax. `ConstantValues` evaluates exact checked integer and
Boolean constants, including the signed 64-bit extremes and overflow of an
intermediate width. The binder reuses the name index of `DeclarationBinder`
and the decoding of `SyntaxTokens`. Its result has 15 fields per node and is
published atomically. Inputs, scratch state and outputs are owned by the
caller. No VB6 host feature or UBECore primitive was added.
`EXPRESSION-BINDING.md` defines the API, the limits and the diagnostic codes.

Decisions and limits at that time:

- Semantic depth is bounded at 64 and name-lookup work at 4,000,000.
- A constant that needs a constant of another module is not supported. An
  ordinary read of a checked constant in a later module works.
- Recursive nominal equality is a Boolean type fact, not a statement about
  run-time layout.
- An `Intrinsic` declaration gets no trusted authority in this pass. Its
  presence, or the replacement of a whole array, makes the binder give up its
  proofs about reference bounds.

Checked: the expression gate includes real compiler and library bodies,
invalid programs, independent projects, malformed pools, and exact
changed-input rejection at assertion 759. O0/O2 assembly of production code
alone excludes a hidden dependency on the stack helper of the large test
driver. Fault injection covers all 15 observed allocation sites, keeps all
older result fields, retries successfully and returns live allocations to zero
after disposal. Depth probes cover selected boundaries from 0 through 256. The
constant gate passes its changed-input control. These gates check the facts of
the front end and the handling of failures; they do not run user programs.

Newest runs:

| Script | Passed | Evidence |
|---|---|---|
| `expression-binding/check.ps1` (since removed) | 60 cases, 22,697 assertions at each O0/O2 | `ube expression binding 540bc176-999b-4a1d-9371-b9b3b6295a32` |
| `expression-binding/allocation-check.ps1` | 48 fault/depth checks, two baseline measurements | `ube expression allocation daa221f0-e029-4454-af07-082d01fe9b90` |
| `constant-values/check.ps1` | 97 vectors at each O0/O2 | `ube constant values 191526cb-bf92-4d30-a25f-20b96e0a8559` |

Seeds: `expression-binding/check.ps1` used the `dbd30a59` seed of entry 13.
The other two used
`C:\Users\Ubehage\AppData\Local\Temp\ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324\build\UBE-Bootstrap.exe`.

## 17. Intrinsic roles and aggregate layout

Done: `PrimitiveRoles` validates the signatures of the admitted `Intrinsic`
procedures (eleven at that time), their metadata targets, their empty bodies
and the nominal identity of array copies. It publishes role IDs only at
procedure declaration nodes. An ordinary name gives no primitive authority.
`AggregateLayout` computes finite record widths and field offsets and the
sizes of fixed, dynamic and borrowed arrays from declaration and expression
facts that it validates again. It rejects cycles, too much storage and
malformed shape metadata. Both passes use private scratch state and atomic
outputs owned by the caller. No new host operation or UBECore primitive was
needed. `SEMANTIC-STORAGE.md` defines the APIs, the result mapping and the
diagnostics.

Checked:

- `semantic-storage/check.ps1`: all real compiler and library sources, precise
  diagnostics in a second module, two-module storage totals, the exact limits
  of 128 cells, 64 visits and 65,536 cells, malformed primitive placement, and
  array shape subtrees that are complete but invalid. Its changed-role control
  fails exact assertion 432. Assembly of production code alone passes the
  hidden-stack-helper checks at both optimization levels.
- `semantic-storage/allocation-check.ps1` (script since removed): fault
  injection covers all 10 observed allocation sites of the primitive pass and
  all 27 of the layout pass at both optimization levels. Each injected
  allocation and its retry fail, older output fields survive, the public count
  becomes zero, the next successful attempt keeps sticky `Err`, and disposal
  leaves zero live blocks. Depth probes at 0, 192, 224, 240, 248, 252, 254,
  255 and 256 require success at the low boundaries and controlled refusal at
  the high ones.

Newest runs:

| Script | Passed | Evidence |
|---|---|---|
| `semantic-storage/check.ps1` | 77 cases and 24,535 assertions per optimization level | not recorded |
| `semantic-storage/check.ps1`, an earlier run | 54 cases / 17,487 assertions per O0/O2 | `ube semantic storage cf81f8ae-e4c1-4fea-9ec3-e5a0104f06ac` |
| `semantic-storage/allocation-check.ps1 -Pass Primitive` | 38 allocation/depth checks plus two baseline measurements | `ube semantic allocation ba1b2e59-ee73-4bf9-914b-51bc4b325ddb` |
| `semantic-storage/allocation-check.ps1 -Pass Layout` | 72 allocation/depth checks plus two baseline measurements | `ube semantic allocation 64234d5b-3b19-49d7-a836-1df9c3836f00` |

Between these two runs of `check.ps1` a run with 16 roles passed 60 cases /
19,315 assertions per level. `tests/path-primitives/README.md` records its
evidence: `ube semantic storage 0648921c-27e1-4117-9d4d-a9390e62d072`. The allocation runs used the `dbd30a59` seed of
entry 13. The source snapshots of the gate matched the working sources; the
comparison ignored only line endings and trailing blank lines.

## 18. Native lowering written in UBE (2026-11-13)

Done: `NativeLowering` validates the ordered project again by itself and emits
everything the bootstrap accepted at that time: checked scalar values, calls
and `ByRef` modes, error flow local to one call, records, arrays and pins,
primitive wrappers, module initialization, contexts and the executable entry.
`UBE-LOWERING.md` is the contract.

Decisions:

- Output streams to a private stage owned by the caller, under the existing
  byte, line and work limits. The caller closes or discards the stage and uses
  guarded backend publication. The emitter never publishes a destination.
- The VB6 host scanned all symbols and nodes again for each procedure.
  Per-scope indexes removed those scans; the budget of ten million steps did
  not grow. A regression with 400 procedures passes O0/O2 with deterministic
  output and exact negative controls, and the IR of three complex corpora did
  not change.
- The UBE emitter first carried constant operands and direct frame addresses
  across calls. This gave a 10,680-byte O0 frame in the unchanged integration
  bridge. Pure constants are now scheduled after the module-ensure call, and
  stable scalar frame addresses after the right-hand side is evaluated.
  Dynamic arguments, indexed and global lvalues and pins keep their original
  evaluation order. No test shim or reduced fixture was used.
- Path setters of generated process fixtures were split into bounded helpers,
  because their large literal setters exceeded the O0 stack-frame policy. All
  supplied bytes and process assertions are unchanged.

Checked by `tests/native-lowering/` (folder since removed):

- `check.ps1` reads the original source files at native run time. At O0 and O2
  it passes 18 existing source checks, an independently checked 256-byte file
  round trip, exact changed-input exit 101, executable exit 42, initializer
  dependencies and failures, refusal and recovery at depth 256, identical IR
  and exact source coordinates. Real compiler and library bodies are lowered
  by UBE and compiled by LLVM at both levels, including system and path
  wrappers emitted by UBE. The objects contained only the reviewed Windows
  imports (ten when the gate was first recorded), with no hidden CRT or
  stack-probe helper.
- `allocation-check.ps1` passes 160 fault cases and two baselines: all 64
  observed allocation sites plus failed retries, five malformed-input or asset
  cases, two I/O failures and nine depth settings at each optimization level.
  Successful LLVM compiles. Every recovered emission matches the hash of its
  baseline. Diagnostics are fresh and all native owners are released.

Newest runs (the seed of these two runs was not recorded):

| Script | Passed | Evidence |
|---|---|---|
| `native-lowering/check.ps1` | all O0/O2 behaviour, real compiler and library lowering, LLVM object compilation and reviewed import checks | `ube native lowering e8fe024b-d7cd-4f7f-b166-db031b23cfa2` |
| `native-lowering/allocation-check.ps1` | 160 fault cases and two 64-allocation baselines at O0/O2 | `ube lowering failures 4b45d766-298f-47da-a4d7-550ec1bb448a` |

Focused gates for byte text, LLVM writing and formatting, planning, scalar
values, contexts and intrinsics also passed. Of these, `byte-text` and
`llvm-format` remain; the others were removed on 2026-11-30.

The generated compiler assets were checked on 2026-11-13 with

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tools/runtime-text.ps1
rtk proxy powershell -NoProfile -File bootstrap/tools/llvm-templates.ps1
```

Formatter gate (`tests/llvm-format/check.ps1`): the newest recorded run passed
all 119 formatter entries. `tests/path-primitives/README.md` records its
evidence: `ube llvm format 31281b53-d73d-40e4-a53e-28c8343ecddb`. An earlier
run passed all 116 formatter templates and generator controls:
`ube llvm format b6588b2e-eda8-4694-bc62-9dbec5fcf412`.

Since `native-lowering/check.ps1` was removed, three runtime gates have no
producer for the lowered IR they take with `-LoweredIR`:
`../runtime/tests/callnew/fault-check.ps1`,
`../runtime/tests/resource-concurrency/check.ps1` and
`../runtime/tests/array-declaration/check.ps1`. They need a new producer
before they can run.

## 19. Library and driver modules for the compiler

Done: the modules that the compiler driver needs, written as ordinary UBE.
Each has a gate with its own `README.md` under `tests/`.

| Module | What it does | Gate | Newest result | Evidence |
|---|---|---|---|---|
| `WindowsArguments` | Counted argument quoting and raw argument parsing | `windows-arguments` | O0/O2: 15 exact quoting vectors and Windows OS round trips, ten append refusals, 4,524 raw-parser comparisons per level against `CommandLineToArgvW`, source/destination aliasing, malformed input, and all observed allocation sites with failed retries and recovery. Changed-input controls return exact 99/100. Disposal leaves zero observed live blocks. | `C:\Users\Ubehage\AppData\Local\Temp\ube windows arguments cf89c26b-8198-40be-9c0c-7a93c9bcc33f` |
| `ProjectManifest` | Bounded manifest parser that keeps source spans and publishes metadata atomically. It does not establish physical path containment or file identity. | `project-manifest` | 52 manifest vectors, seven decoded-value vectors and all three parser allocation sites with failed retries/recovery at O0/O2, plus an exact changed-input control | `C:\Users\Ubehage\AppData\Local\Temp\ube manifest 4c5480d7-bbc6-4064-8e48-8d56a0d79983` |
| `CommandOptions` | Accepts the emit and build command forms through `WindowsArguments` | `command-options` | 28 command/diagnostic vectors at O0/O2 and all 19 observed allocation sites with failed retries, preserved request fields, recovery and zero live blocks | `C:\Users\Ubehage\AppData\Local\Temp\ube command options 754ae4d5-0126-43b2-b9ca-4ad2faee0d1e` |
| `SystemPrimitives`, `StandardStreams` | `SystemPrimitives` exposes two validated roles for the command line and the standard streams. `StandardStreams` owns ordinary bounded write progress. Both are registered in UBECore and work in both emitters. | `system-primitives` | exact source; 36 fault/progress/ownership assertions (in its README) | source: `ube system primitives c31b8269-3968-446c-bd6b-1bd9f7e704c5`; fault/progress: `ube system primitives 496bb53c-1e66-4bd2-8af5-78756be305b3` |
| Path roles | `File.TryFinalPath` (same owner), `Path.TryFullPath`, `Path.TryCompareOrdinal` | `path-primitives` | 58 fault/boundary/owner cases (in its README) | in `tests/path-primitives/README.md`: source gate and bootstrap build `ube path primitives 0d868d63-27a3-45a4-9e74-2f8aa888b7cd`; all 58 fault/recovery cases `ube path primitives 37a15f4d-a9ed-4699-be28-a8b63abf383f` |
| `WindowsPaths` | Ordinary path policy in the Windows library. It compares complete directory prefixes by the Unicode ordinal rules of the OS. | `windows-paths` | 78 vectors per O0/O2, every measured helper allocation/retry, recovery and changed-path control | `ube windows paths e38aa247-c44c-4342-a91a-1d74cede02e0` |
| `WindowsImages` | Checks the bounded AMD64 executable framing of the backend. It is not a complete PE validation. | `windows-images` | 24 image/bounds/read/close/allocation cases per O0/O2 and changed-file control | `ube windows images bf420a5e-1d3a-479b-ad64-33448308a8c5` |
| `ProjectLoader` (UBE) | Keeps ordered canonical source paths. It parses a module only after containment was checked against the same open file owner. | `project-loading-ube` | 15 cases and all 155 observed allocation sites with failed retries/recovery per O0/O2 | `ube project source 12de2101-ed85-47a6-81ba-efc315f640c7` |
| `FileBytes.TryReadOpenBytes` | Shares the read/probe loop and leaves the owner open. `TryReadAllBytes` still closes before final publication. | `open-file-bytes` | nine cases plus both allocation sites/retries and recovery | `ube open file a47377a8-6df4-4d27-ab78-5f1dddea2af3` |

Commands of the first three rows:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/windows-arguments/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube emission scopes 6d5a8c9e-4fb3-4bfd-9f36-88882244ddca\build\UBE-Bootstrap.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/project-manifest/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube emission scopes 6d5a8c9e-4fb3-4bfd-9f36-88882244ddca\build\UBE-Bootstrap.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/command-options/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube system primitives 74f4f9c9-eb02-4e20-a63e-871e3d04c435\build\UBE-Bootstrap.exe"
```

Seeds of the other rows:

- The system seed, built for the `system-primitives` row, is
  `C:\Users\Ubehage\AppData\Local\Temp\ube system primitives 74f4f9c9-eb02-4e20-a63e-871e3d04c435\build\UBE-Bootstrap.exe`.
- The path seed, used for the path roles, `windows-paths` and
  `windows-images`, is
  `C:\Users\Ubehage\AppData\Local\Temp\ube path primitives 0d868d63-27a3-45a4-9e74-2f8aa888b7cd\build\UBE-Bootstrap.exe`.
  It includes the shared read helper of `FileBytes`.
- For the `project-loading-ube` and `open-file-bytes` rows this record gives
  no seed. The command and the recorded runs of each gate are in its own
  `README.md` under `tests/`.

The `project-loading-ube` run in the table is not the newest. Its
`tests/project-loading-ube/README.md` records the newest run:
`ube project source 54eadedd-e949-4248-a7ff-f5c97937c6a5`.

More facts:

- The `windows-arguments` gate found a reserved local identifier and a missing
  `Err` assignment on invalid UTF-8. Both were corrected.
- The `project-loading-ube` gate checks real compiler modules, ordered source
  bytes, a junction escape without reading the outside source, duplicates,
  diagnostic locations, keeping of an incoming owner, and ownership after a
  failed close. Changed source fails the exact unchanged assertion.
- Contract of `ProjectLoader`: a failed new request invalidates `Counts` and
  `Info.SourceCount`. The arrays stay scratch owned by the caller; they are
  not an old project published atomically. A nonzero incoming owner is refused
  before earlier request fields are invalidated.
- Runtime parity with the path seed: 50,703 bytes, byte sum 4,055,834.

### Processes, tool arguments and guarded publication

Done: building the arguments for native tools, explicit ownership of
processes, and guarded publication of output, each with a focused gate.

Decisions:

- A process owner reuses the bounded owner layout, with a tag for the kind of
  resource. File operations must reject process owners.
- A process starts suspended, with a private explicit list of inherited
  handles, inside a job that contains it.
- A process is complete when its root has exited and no descendant is active.
  A successful call to end it is not enough.
- The source driver owns cleanup. It protects compiler assets and tools as
  well as project inputs.
- When cleanup fails after a successful atomic publication, the build prints a
  warning. The output is already committed, so the build is not reported as
  failed.

Recorded at the end of this work: the runtime has 95,098 bytes, 133 formatter
templates and 41 reviewed Kernel32 imports. Semantic-storage acceptance passes
77 cases and 24,535 assertions per optimization level. Metadata and namespace
failure acceptance passes 88 cases. No commands or evidence folders were
recorded for these.

## 20. Capacity for the whole compiler source

Done: the limits were raised so that the bootstrap can build the whole
compiler.

- The compiler source needed 74,893 syntax nodes (74,894 with the VB6 project
  root). The largest module had 7,748 nodes.
- The limit on nodes of a whole project was raised to 131,072. The limit for
  one module stayed 65,536. A focused test of the exact limit and of the
  refusal above it passed.
- The next full build passed that boundary and stopped with a controlled
  error at the output limit of the native IR. Evidence:
  `C:\Users\Ubehage\AppData\Local\Temp\ube compiler first native build`.
- The complete IR measured 9,810,828 bytes and 269,156 lines. Only the line
  bound was raised, to 500,000. The byte bound of 16 MiB stayed.

Run: the LLVM writer gate (`tests/llvm-writing/`, since removed) passed all 14
O0/O2 scenarios and its changed-payload control, including exact and
over-limit line and byte cases. Evidence:
`ube llvm writing e261ff6b-d0f4-42c6-a1cd-dc387eeb1d17`.

## 21. Self-build and rebuild comparison (2026-11-13)

Done: the bootstrap built the real compiler, which had 44 modules then. That
compiler built the compiler again, and the result built it once more.
`SELF-HOSTING.md` gives the scope and the acceptance rules. The current
record of the gate is `tests/self-hosting/README.md`.

Decisions:

- `tools/self-host-sources.ps1` copies the compiler modules into one contained
  project, because the bootstrap accepts no `Source` paths to sibling folders
  and no project references. The manifest is written last.
- The comparison zeroes only the four-byte PE COFF `TimeDateStamp` field at
  offsets 128..131. No executable code or other metadata is normalized.
- The comparison run below reuses the two builds made before it. Its report
  does not conclude from equal files who built them. Without the reuse
  parameters the same script makes both builds itself.

Source packaging:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passed 245 assertions for exact source copies, deterministic order/hashes,
contained paths, explicit additional sources, refusal to replace an existing
destination and refusal through a junction ancestor with the target sentinel
unchanged. Evidence: `C:\Users\Ubehage\AppData\Local\Temp\ube self-host sources 39be4e99-e2bd-427c-80c0-b3b4261ed1b8`.

Build and comparison commands (default O2):

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube llvm writing e261ff6b-d0f4-42c6-a1cd-dc387eeb1d17\build\UBE-Bootstrap.exe" -Destination "C:\Users\Ubehage\AppData\Local\Temp\ube compiler bounded native build"
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler bounded native build\UBE.exe" -Destination "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build one"
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build one\UBE.exe" -Destination "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build two"
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler bounded native build\UBE.exe" -FirstGenerationDirectory "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build one" -SecondGenerationDirectory "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build two"
```

Result: all three builds succeeded. Both packages match the repository source
and asset bytes. Both self-built compilers emit identical 11,349,661-byte
LLVM, SHA256
`4B50601911EDD1CEEE88C5E6E89966F822C66F8C50209F569A3CEE511CE84ACF`. The native
executables differ at offset 128 only, inside the `TimeDateStamp` field. With
that field zeroed the images are byte-identical, SHA256
`A86BCD238FEBA41C7F6249CFAF9084C9C7C1E11F45976B6E5978E3762FABFBD1`. Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild 88b30588-00d5-4f3c-b649-ffdd273efda0\report.txt`.

## 22. The same test programs through all three compilers (2026-11-13)

Done: one set of test programs passed through the bootstrap, the first
self-build and the second self-build.

The set had six families: returns, ordered modules, initializer and source
error flow, dynamic arrays, file ownership and bytes, and records with aliases
and checked failures. A values family was added later (see below). Checked:

- Both O0 and O2 native results must return 42. Changing the return fixture
  must change the IR and return 43.
- Exact success markers; located diagnostics for malformed source; missing
  inputs and assets; keeping of inputs and hard links.
- Backends that are missing, exit nonzero, write no output, or really time out
  after 30 seconds; no private stage left behind; recovery with the real
  backend.
- Records copy independently. Element aliases keep the original storage
  through a resize. Overflow and bounds failures keep the assignment
  destination and recover through handlers.

Commands:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build one\UBE.exe" -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube llvm writing e261ff6b-d0f4-42c6-a1cd-dc387eeb1d17\build\UBE-Bootstrap.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build two\UBE.exe" -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube llvm writing e261ff6b-d0f4-42c6-a1cd-dc387eeb1d17\build\UBE-Bootstrap.exe" -CompilerOnly
```

The values family was added after the full runs. It was run separately, by
repeating each command with `-ValuesOnly`, and is now part of the default full
set.

| Invocation | Assertions | Evidence |
| --- | ---: | --- |
| Full CLI, bootstrap and the first self-build | 620 | `ube compiler conformance 484727fb-c58e-491f-8172-43d78c40671d` |
| Full CLI, second self-build | 326 | `ube compiler conformance 981dcafe-f764-4346-b0b4-5b9dd4b83ea2` |
| Added values family, bootstrap and the first self-build | 75 | `ube compiler conformance f3076943-78a8-44af-8f9b-74597a8ed53e` |
| Added values family, second self-build | 39 | `ube compiler conformance f6844a13-b541-424e-844c-7b81c1b06291` |

These 1,060 assertions include harness checks. The tested executable SHA256
values are
`314A2F14BCE8ADB9EE67F6590C684D76AF2ADAD1EB0C1398D78C52DC7429F134`
and `1F2FB318A24677DA4E504003EC7311C26481CEB4DFACBFF74F001087C6023F3D`.

## 23. Checks of the public manual

Pages of the manual in `../docs/` were changed together with entries 12 to 15.

Newest run of the static check:
`rtk proxy powershell -NoProfile -File docs/assets/tools/validate-docs.ps1`
passed 274 pages.

The changed pages were also rendered in a local Firefox. Each run had its own
checklist, and a run checked only what its row says.

| With entry | Pages | How rendered | Checked | Not tested | Evidence |
|---|---|---|---|---|---|
| 12 | the two changed pages | Installed Firefox 159.0.1, directly from file URLs, with isolated temporary profiles and `--headless --no-remote --screenshot --window-size 1440,4500` | Exit zero and screenshot existence were asserted. Visual inspection checked the qualification text, the failure table, the counted-file section and the local styles. Reciprocal relative link targets were asserted and both destination files rendered. | Clipboard interaction and literal link clicking | `C:\Users\Ubehage\AppData\Local\Temp\ube file docs 6590a904-2a7b-485b-bdfc-1330128432ef` |
| 13 | Errors, Do, Loop and Resume | Headless Firefox, through file URLs, with isolated temporary profiles | Readable changed prose, intact headings and code blocks, local styles and Copy-button initialization. The new links resolve to the rendered Errors and Do pages. | Click and clipboard behaviour, full accessibility | `ube scanner docs 2668e63c-0386-422d-9e43-b103252c8c3f` |
| 14 | the file-limit page | Local headless Firefox | Readable changed file-limit prose and table, intact layout, loaded CSS and Copy controls. The `Intrinsic` link destination resolves. | Literal clicks, clipboard operation, accessibility | `ube parser docs 91da26cf-5b8d-40e6-b9f2-0cdd4426a0be/files.png` |
| 15 | the two changed handler pages | Local Firefox file renders | Readable prose, no overlap, local CSS and Copy controls | Literal link clicks, clipboard, accessibility | `ube handler docs 2aff2cc6-adb0-4966-8ed6-5b697490a55c/errors.png` and `on.png` |

## Gates retired on 2026-11-30

Each of these gates compiled its own fixed list of compiler and library
modules through a probe program. The lists and expectations had fallen behind
the sources, so the probes no longer compiled. What they protected is covered
by `tests/self-hosting/check.ps1` (the seed and the compiler side by side,
1004 assertions), by `tests/self-hosting/rebuild-check.ps1`, and by the gates
under `../compiler/tests`, `../runtime/tests` and `../std-lib/tests`.

Removed folders: `counted-buffers`, `host-error-recovery`, `llvm-writing`,
`module-parsing`, `native-backend-ube`, `native-context`, `native-intrinsics`,
`native-lowering`, `native-planning`, `native-tool-arguments`, `native-values`.

Removed scripts in folders that remain, with the probe files only they used:
`expression-binding/check.ps1`, `declaration-binding/append-check.ps1`,
`resource-metadata/fault-check.ps1`, `semantic-storage/allocation-check.ps1`.
Also removed: `aggregate-storage/check.ps1`; the rest of that folder followed
on 2026-12-05.

The removal of `native-lowering/check.ps1` left three runtime gates without
input; see entry 18.

## Scripts removed on 2026-12-05

Each of these was a one-off experiment, tested the refusal of something the
compiler now accepts, or could no longer run.

Removed folders:

| Folder | What it was |
|---|---|
| `vb6-llvm` | The experiment of entry 1, with the VB6 alias-spelling probes |
| `emission-scopes` | A one-time comparison of an old and a new seed |
| `aggregate-storage` | Only fixtures were left, and only `emission-scopes` used them |

Removed scripts in folders that remain:

- `failure-flow/check.ps1` with `probe.ll`: the prototype of entry 2.
- `native-escapes/check-host.ps1` with `HostProbe.bas`: it needed an input
  from `expression-binding/check.ps1`, removed on 2026-11-30.

Removed outside this folder:

- `../runtime/tests/storage-profile/`: all seven scripts (`prepare`, `run`,
  `read`, `descriptor-check`, `descriptor-stripes`, `lock-experiment`,
  `procedure-counts`), a one-off experiment. Its `README.md` stays as the
  record of the results.
- `../runtime/tests/managed-text/admission-check.ps1`: expected `String` to be
  refused.
- `../runtime/tests/floating-point/rejection-baseline.ps1`: expected `Single`
  and `Double` to be refused.
- `../compiler/tests/class-members/baseline-check.ps1`: expected class fields
  and methods to be refused.
- `../compiler/tests/ide-context/admission-check.ps1`: expected `IS_IN_IDE` to
  be refused.

Renamed: `../compiler/tests/loop-control/vb6-order-check.ps1` is now
`vb6-order-probe.ps1`. It observes VB6 itself, so it is a probe and not a
gate. `tools/run-gates.ps1` does not run it, because its name does not contain
"check".

The removed files are in the Git history before these dates.
