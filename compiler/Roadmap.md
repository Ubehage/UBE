# UBE compiler roadmap

**Where to start:** the active task is in [Progress.md](Progress.md). The work
in hand is the section "Align the compiler with the language definition"
below, taken in order. The language is defined by
[`../lang-doc/UBE-language.md`](../lang-doc/UBE-language.md); sections of this
file written before 2026-11-30 speak of an "approved" or "frozen" language
that has since been replaced, and are kept as a record of what was built.

The owner authorized a restart on 2026-11-10. This plan keeps the minimal
compiler/library boundary. It does not carry forward completion claims from
removed implementations.

The final UBE-written compiler must be multithreaded, with all compiler code
thread-safe from its initial design. This is mandatory independently of the
IDE; the VB6 bootstrap may remain sequential. Ownership, dependency ordering
and shared-state rules are in the development plan's concurrency requirement.

## Bootstrap and self-hosting

- [x] Apply the owner's 2026-11-28 correction: runtime If/ElseIf errors record
  Err and follow the False branch. Both emitter paths and focused O0/O2 gates
  are corrected; repeated self-build comparisons, 90 scanner groups and 1004
  common conformance assertions pass, as does the final compiler's focused gate. This
  narrow task does not resume unrelated architecture work. See `Progress.md`.

- [x] Owner-requested stopping point, 2026-11-28: the approved suffix migration
  is complete and tested; broader review fixes are paused with a handoff. Resume from the
  dated handoff at the top of `Progress.md` and root `Workplan.md`; do not infer
  that the overall architecture goal is complete from passing suffix tests.

- [~] Resolve standard-library declarations and their dependencies automatically
  from the configured target library location. The owner explicitly permits
  Compiler.UBE's source list for bootstrap compatibility. Ordinary projects use
  the compiler-relative catalog or request-owned `--stdlib` path. Editable source
  remains authoritative, with no required generated-index maintenance. Focused
  lookup/edit/visibility and unused-code gates pass; complete API-isolation and
  integration acceptance remains pending. Preserve ordinary visibility and
  separate validated runtime-support provenance.

- [~] Close the architecture review cancellation gaps across substantial compiler
  work. Native backend stop checks pass O0/O2 pre-launch/child-running cancellation
  and recovery gates. Scanner/parser/conditional/read and emission checkpoints
  have focused tests and negative controls. Binder/layout/planner integration
  and final concurrent-request qualification remain open; exact scope and
  evidence are in `Progress.md` and `tests/scanner-cancellation/README.md`.

- [x] Provide `compiler/Compiler.UBE` as the authoritative ordered source project.
  Packaging resolves its explicit sibling-library inputs into self-contained
  build manifests. Direct builds await library resolution. Commands and evidence
  are in [Progress.md](Progress.md); build instructions are in [README.md](README.md).

- [x] Prove the owner-selected VB6 bootstrap path using the gate in
  [Progress.md](Progress.md).
- [~] Define compiler/UBECore ownership and inventory VB6 runtime names before
  selecting the bootstrap subset. See [LANGUAGE-SURFACE.md](LANGUAGE-SURFACE.md)
  and [library inventory](../std-lib/INVENTORY.md).
- [x] Specify the minimum source subset needed by the UBE-written compiler.
  Enumerate syntax, types, storage, errors, library dependencies and target
  facilities, plus positive and negative acceptance cases. The initial planned
  admission set and measured self-hosting dependencies are documented in
  `../lang-doc/bootstrap-profile.md` and `../bootstrap/SELF-HOSTING.md`.
- [x] Qualify the native failure-flow prototype: the command in Progress.md
  passed eight assertions at O0/O2 and rejected both negative controls.
- [x] Compile matching UBE source through the real pipeline.
  [ACCEPTANCE.md](ACCEPTANCE.md) separates native feasibility from compiler
  conformance. The native gate passed 23 groups, including all eight actual
  source-oracle checks at O0/O2 and the input-zero negative control.
- [x] Start the VB6 bootstrap with `.UBE` project loading and multiple ordered
  modules. Qualify bounded loading and manifest/source-header diagnostics before
  feeding the same retained sources to the parser. The 54-case gate in
  Progress.md passed.
- [x] Implement the bounded lexer/parser with retained syntax trees, source
  spans and malformed/unsupported-input diagnostics. The 37-case syntax gate
  and all 54 loading regressions passed on the same VB6 build.
- [x] Implement name resolution and scalar type checking over the retained
  trees, including entry validation, module visibility and official Err binding.
  The bounded semantic gate passed 76 cases, plus all parser/loading regressions.
- [x] Implement the bootstrap subset with bounded input handling, controlled
  failures, source locations and deterministic output.
  The initial bounded scalar profile now compiles to native Windows x64, with
  checked error flow and output-preserving backend invocation. The same build
  passed 23 native, 76 semantic, 37 parser and 54 loading groups/cases.
  The measured source/storage/library extensions below now support the actual
  compiler self-build and common conformance gate recorded in Progress.md.
  Byte, Integer and LongLong storage and checked conversions are now complete,
  motivated in `../bootstrap/DEPENDENCIES.md`. The integer dependency gate passed
  46 groups, including 113 boundary cases at O0/O2, and all earlier gates pass.
  Fixed rank-one arrays and finite scalar-field records now provide bounded
  source buffers and retained token/tree storage; the admission boundary is
  `../bootstrap/AGGREGATES.md`; the aggregate-storage gate passed 38 groups.
  Validated Array.Length/Memory.CopyBytes bindings and ordinary UBECore
  AppendBytes source now pass the 25-group counted-buffer gate at O0/O2.
  Those counted operations allocate nothing. Dynamic scalar/finite-record
  growth, independent copies and owner-approved original-storage aliases now
  pass the 41-group dynamic-storage gate at O0/O2; see DYNAMIC-STORAGE.md in
  bootstrap for the ownership and allocation boundary.
  Managed text and broader aggregate ownership remain separate dependencies.
  Counted file input/output now adds explicit owned tokens, exclusive creation,
  bounded OS byte packing and ordinary UBECore read/write progress algorithms;
  its gate and limits are in `../bootstrap/FILE-IO.md` and Progress.md.
  The source-scanning dependency now adds Do/Loop, Exit Do, subtraction, Or/Not
  and the first UBE-written scanner with portable UTF-8 validation. Its 82-group
  file/token gate, 42 allocation/depth checks, 37 UTF-8 cases and 13 syntax cases
  pass alongside prior regressions; scope is in SOURCE-SCANNING.md in bootstrap.
  The UBE-written module parser now retains indexed syntax trees and parses
  actual compiler/library modules, including its own source. Its storage
  dependency admits 1 MiB sources/arrays and 65,536 tokens/nodes, with bounded
  transfer buffers and checked allocation quotas. Contracts and limits are in
  bootstrap/MODULE-PARSING.md; exact native evidence is in Progress.md.
  UBE-written project storage and declaration binding now retain ordered module
  pools and resolve scoped symbols, declared types, procedure signatures and
  executable entry identity. Native acceptance covers real compiler modules,
  nominal recursive references, malformed input, symbol limits and preserved
  results after failure; scope is in bootstrap/DECLARATION-BINDING.md.
  UBE expression/reference binding and exact checked constant evaluation now
  check actual compiler/library bodies, argument modes, assignments, labels,
  nominal field/index access and source-located failures. The existing name
  index is shared; no new host feature was needed. The contract and native
  gates are in bootstrap/EXPRESSION-BINDING.md and Progress.md.
  Reviewed intrinsic-role validation and finite aggregate layout are now
  implemented as distinct UBE passes; scope and qualification are tracked in
  bootstrap/SEMANTIC-STORAGE.md and Progress.md. Names alone grant no authority;
  finite layout rejects recursive storage without rejecting nominal graph
  identities in the earlier declaration pass.
  UBE-written native lowering now generates the complete admitted profile from
  freshly checked facts. Whole-program O0/O2 execution, deterministic IR, actual
  compiler/library code generation and 160 failure-injection cases pass; see
  bootstrap/UBE-LOWERING.md and the evidence in Progress.md. The same VB6 host
  gained per-scope emission indexes after a measured work-budget regression;
  no language subset or resource bound was weakened.
- [x] Compile the UBE-written compiler and rebuild it with its own output.
  The ordinary UBE command/project driver and guarded backend now produce two
  successive self-builds. Their LLVM is byte-identical; native images differ
  only in the documented PE timestamp. Common positive, negative and recovery
  conformance passed through the bootstrap and both UBE outputs. Concrete
  scope and acceptance: ../bootstrap/SELF-HOSTING.md; exact evidence: Progress.md.
- [x] Implement and qualify concurrent compilation in the UBE-written compiler:
  execute independent project work in parallel, isolate simultaneous requests,
  and pass the concurrency gate in ACCEPTANCE.md. Preserve the same semantics
  and deterministic results in single-worker and multi-worker execution.
  The bounded one/two-worker gate passes, including simultaneous requests,
  failure/cancellation, publication and recovery. Final fixed-workload timing
  measured a 9.63% reduction with two workers. Successive self-builds and the
  shared conformance corpus pass; commands, evidence and limits are in Progress.md.

## Align the compiler with the language definition

The language is defined by [`../lang-doc/UBE-language.md`](../lang-doc/UBE-language.md)
since 2026-11-30: Visual Basic 6 plus the owner's additions. The items below
bring the compiler, the bootstrap and their own sources in line with it. They
are ordered so that each can be finished, verified and pushed by itself. Items
further down in this file that rest on the earlier specification are superseded
where they disagree with this section.

- [x] **VB6 source headers.** Accept a source file that starts the way VB6
  writes it (`Attribute VB_Name = "…"`, and `VERSION 1.0 CLASS` for a class)
  with no `UBE SOURCE` line. Then convert this repository's own sources and
  remove the `UBE SOURCE` header from the compiler and the bootstrap. Done
  2026-11-30; the test is `tests/source-headers/check.ps1`.
- [x] **VB6 names and declarations.** Type-declaration characters on names
  (`Dim s$`, `Mid$`), and `Const MAX = 10` without `As`. `Option Explicit` stays
  always on. Done 2026-11-30; the record is `tests/type-characters/README.md`.
- [x] **Remove the forms that are not VB6** from the compiler and from its own
  source: declaration initializers (`Dim x As T = value`, 68 uses in the
  compiler and UBECore), `IsNot`, `Exit Loop`, `Exit While`, and yes/no library
  results typed `Long` instead of `Boolean`. Done 2026-12-01; record:
  [tests/non-vb6-forms/README.md](tests/non-vb6-forms/README.md).
- [x] **The VB6 statements still missing**: `Select Case`, `With`, `Property`
  procedures, `Enum`, `Optional`, `ReDim` and `Erase` as statements,
  `Declare` with `ByVal` at the call site, `GoSub`/`Return`, `On … GoTo`, and
  the numbered-file statements (`Open`, `Close`, `Line Input #`, `Input #`,
  `Print #`, `Write #`, `Get`, `Put`, `Seek`). Done 2026-12-02; record:
  [VB6-STATEMENTS.md](VB6-STATEMENTS.md), which names the record of each
  statement and what each left open. `ParamArray`, `Optional` on a `Variant`
  and `IsMissing` need `Variant` in full and are moved to "VB6 values".
- [ ] **VB6 values**: `Date` as a day count, `Currency`, `Variant` in full,
  fixed-length `String`, default properties, late binding on `Object`, VB6's
  implicit conversions and arithmetic result types. Also: the type of a
  whole-number literal without a character (done, fourth step below),
  declarations without a type (`Dim x` is a
  `Variant`), the `@` type character, type characters on the members of a
  `Type` declaration, and whether VB6 accepts `Name` and similar statement
  words as ordinary names. Found on 2026-12-01: a hexadecimal literal
  (`&HFF`) was refused (0/8/20; done, fourth step below) and `UBound` is not known (0/2/10; done on 2026-12-04, below). Moved here
  from the statements item on 2026-12-01: `ParamArray` (8/3/50), `Optional`
  on a `Variant` (0/8/90) and `IsMissing`. Found on the same day: a literal or
  an expression passed to a `ByRef` parameter is refused unless it is written
  in parentheses (0/10/12; VB6 passes a temporary; done on 2026-12-04,
  below), and a default value that
  calls a library function on constants (`Len("abc")`) is refused (0/11/27).
  Found with `ReDim` and `Erase` on 2026-12-01: `ReDim` of a name that is not
  declared is refused (0/2/10; VB6 declares a local array, of `Variant` when
  no type is written); an array declared with a size that is passed to a
  procedure can be resized there and is left without elements by `Erase`
  (VB6: error 10, and `Erase` keeps the size); `On Error Resume Next` and
  `On Error GoTo 0` do not clear `Err` as they do in VB6 (the owner confirmed
  on 2026-12-05 that every `On Error` statement clears `Err`, and `WasError`
  is not built: `../lang-doc/UBE-language.md` section 3.4). Found with
  `Property` on 2026-12-01: a `Property Get` or `Function` without a type is
  refused (8/2/8; VB6 returns a `Variant`), and `Static` before a procedure is
  not accepted. Found with `Declare` on 2026-12-01: `LongPtr` is not a type
  yet; `Err.LastDllError`, `AddressOf`, `VarPtr` and `StrPtr` do not exist;
  the elements of an array and the fields of a `Type` take eight bytes each,
  so an array of `Long` cannot be handed to a library as a packed buffer; a
  `ByRef … As String` parameter and a `String` result of a library procedure
  are refused (0/8/93; VB6 passes a `BSTR`); a `Type` is handed to a library
  as a copy made for the call, so a library that keeps its address does not
  work, a `Type` variable for an `As Any` parameter is refused (0/8/93), and
  `Len` and `LenB` of a `Type` do not exist; and
  the compiler does not refuse a declaration that follows a procedure, as VB6
  does. Found with `GoSub` on 2026-12-01: one call of a procedure holds at
  most 126 `GoSub`s that have not returned (error 28 after that; VB6 held
  100,000), because they are kept in the frame.
  Done on 2026-12-02 as the first step: a `Single` and a `Double` become
  text as VB6 writes them, with the system's decimal sign
  ([tests/number-text/README.md](tests/number-text/README.md)).
  Done on 2026-12-03 as the second step: a text becomes a number as VB6
  reads it, with the system's decimal and grouping signs
  ([tests/text-number/README.md](tests/text-number/README.md)). Found with
  it: VB6 passes over the currency sign in such a text (belongs with
  `Currency`); a text for a number in a `Const`, in `#If` and as the default
  of an `Optional` parameter is still read by the compiler with a full stop
  (what VB6 does there is not probed); `Val`, `CDbl`, `CLng` and the other
  conversion functions do not exist.
  Done on 2026-12-03 as the third step: the conversion functions `CBool`,
  `CByte`, `CInt`, `CLng`, `CLngLng`, `CSng`, `CDbl`, `CStr`, `CVar`, `Hex`,
  `Oct`, `Str`, `Val`, `Int` and `Fix`, as VB6 gives them, and a `Boolean`
  given to a `Byte` is 255
  ([tests/conversion-functions/README.md](tests/conversion-functions/README.md)).
  Found with it: reading a text with a very large or small exponent as a
  `Single` or `Double` takes about a second (`BinaryFloat.TryParseDecimal`
  works with whole decimal expansions; the compiler reads numbers in a program
  with the same code), which needs a faster reader; each conversion function
  takes its value in a `Variant`, where the compiler could convert in place
  when it knows the kind of the argument; `CCur`, `CDate`, `CDec`, `CVErr` and
  `Null` in these functions wait for their values.
  Done on 2026-12-03 as the fourth step: a number written in a program and
  the result of an operator on two numbers have the kind VB6 gives them, and
  `&H` and `&O` numbers are read
  ([tests/number-kinds/README.md](tests/number-kinds/README.md)). Found with
  it, and still open: a
  division by a zero written in the program (`1 / 0`) is refused when the
  program is built (0/11/25), where VB6 raises error 11 when the statement
  runs (a result too large for the kind of its numbers, `30000 + 30000`,
  was refused too; since 2026-12-03 it has the next wider kind, section 3.10
  of `../lang-doc/UBE-language.md`); and `Long` arithmetic takes three
  more values than `LongLong` arithmetic in an unoptimized build (the operands
  are cut to 32 bits and the result widened again), which brought five
  procedures of the compiler over the frame limit named below. Changed on
  2026-12-04 after the owner's decision of 2026-12-03: `+`, `-`, `*`, `\`,
  `Mod` and the minus sign on a `Byte` or an `Integer` work as a `Long`, so
  `i * 1000` is not error 6 (section 3.11 of `../lang-doc/UBE-language.md`;
  same record).
  Done on 2026-12-04 as the fifth step: a `Boolean` and a text in
  arithmetic (`True + 1`, `-Flag`, `"5" + 5`), `Xor`, `Eqv` and `Imp`
  everywhere, `And`, `Or` and `Not` on a value with a fraction, the plus
  sign, and `&17`, an octal number without `O` (same record; it lists where
  the result is not VB6's). Found with it, and still open: `Not` after
  another operator (`1 + Not 2`) is refused (8/2/12; VB6 accepts it); a text
  beside a number in a `Const` (`Const Ten = "5" + 5`) is refused (0/11/24;
  what VB6 does there is not probed); the minus sign, `Not` and arithmetic on
  a `Variant` were refused (0/8/14; done on 2026-12-04, below).
  Done on 2026-12-04 as the first part of the sixth step: `LBound` and
  `UBound`, with the number of the dimension
  ([tests/array-bounds/README.md](tests/array-bounds/README.md)). Still
  open beside them: more than one dimension (8/3/14), an array as a member
  of a class or a `Type` (0/8/11), and `Option Base`.
  Done on 2026-12-04 as the second part of the sixth step: every operator
  works on a `Variant`, with the kinds and errors VB6 gives
  ([tests/variant-operators/README.md](tests/variant-operators/README.md)).
  The UBECore module `VariantOperators` works the result out.
  Done on 2026-12-04 as the third part: `Empty` and `Null` as values, Null
  in every operator, error 94 for Null given to a declared type, and Null
  as a condition that is not true
  ([tests/variant-values/README.md](tests/variant-values/README.md)). Found
  with it: `Hex`, `Oct` and `Str` answer Null with error 94 where VB6 gives
  Null (they give a `String` here); `Null` and `Empty` in a `Const` are
  refused (0/11/27; VB6 not probed); `TypeName`, `IsNumeric` and
  `IsObject` do not exist.
  Done on 2026-12-04 as the fourth part: a variable, an array, a parameter,
  a `Function` and a `Property Get` without a type are a `Variant`; a value
  that is not a variable reaches a `ByRef` parameter as a copy (it was
  refused, 0/10/12); and a variable of a declared type can be handed to a
  `ByRef` parameter that is a `Variant` and gets what the procedure gave it
  ([tests/untyped-declarations/README.md](tests/untyped-declarations/README.md)).
  Found with it, and still open: `For` with a counter that is a `Variant` is
  refused (0/3/21); an element of an array, a member or an object variable
  of a declared type for a `ByRef` parameter that is a `Variant` is refused
  unless written in parentheses (0/10/12); a variable of a declared type
  gets its value from such a parameter when the call has returned, not
  inside the procedure, and not when the call fails; `For Each` over an
  array that was never given a size runs no times (VB6: error 92); a name
  that is not declared is refused also without `Option Explicit` (0/2/10;
  VB6 makes it a `Variant`); `DefInt` and its kin are refused (8/3/37);
  `Static` does not exist. Found and corrected: the variable of a `For Each`
  kept the last element after a loop that ran to its end (VB6: it holds
  nothing).
  Done on 2026-12-04 as the fifth part: `Optional` on a `Variant`, with or
  without a default, and `IsMissing`
  ([tests/optional/README.md](tests/optional/README.md), "A Variant that was
  left out"). Found with it, and still open: `CStr` of a value that was left
  out is error 13 (VB6: the text `Error 448`), and `IsMissing` is `True` for
  every error value, which matters once `CVErr` exists; `Resume` does not
  exist (8/3/4). Still open of
  `Variant` in full: an object in a `Variant` beside an operator (error 13; VB6
  reads its default property);
  `ParamArray`; and the compiler
  calls the library for every operator on a `Variant`, also where it knows
  the kind of the other side.
  Found with the numbered-file statements on
  2026-12-02: `Get` and `Put` do not
  take an array or a `Type` value; a `Variant` variable in `Input #` and
  `Get` is read as the kind of value it holds; `FreeFile(1)` is refused
  because a library procedure cannot have an `Optional` parameter; and
  `Width #`, `Input$`, `Lock` and `Shared` do not exist.
- [ ] **VB6 strings.** A `String` that can be changed in place (`Mid(...) =`)
  and that VB6 code can measure and index as VB6 does. Needs a design note
  first, because the runtime stores text as UTF-8 today.
  Found with the numbered-file statements on 2026-12-02: files are read and
  written as UTF-8 and text read from a file must be valid UTF-8, so a
  `String` cannot hold the bytes of a binary file as it can in VB6.
- [ ] **VB6 object lifetime.** `Class_Terminate` runs as soon as the last
  reference is gone; objects that only refer to each other are still cleaned
  up. Needs a design note first, because the runtime has a tracing collector
  today.
- [ ] **Design, with the owner, then build**: self-referencing types,
  extensible native types, inline assembly.

- [ ] **Update the documentation website** (`../docs/`) to the language
  definition. Recorded at the owner's request on 2026-11-30; to be done later,
  not now. What it involves:
  - Bring back pages the earlier clean-up removed where VB6 has the thing:
    `Print #` as a file statement, and `Print`, `Spc` and `Tab` as what they are
    on objects such as `Debug` and forms.
  - Remove or rewrite pages for what is no longer part of UBE (`Interface`,
    `AndAlso`, `OrElse`, `IsNot`, `Exit Loop`, `Inline`, `Adaptive`, `Bytecode`,
    variable hooks, the `UBE SOURCE` header and the rest of the list in
    `UBE-language.md` section 6).
  - Add pages for the owner's additions as they are designed and built.
  - Switch the docs tools (`docs/assets/tools/validate-docs.ps1`,
    `check-validator.ps1`) from `lang-doc/grammar/ube.ebnf` to
    `lang-doc/grammar/language.ebnf`; only then can the old grammar be removed.
  - Keep the site's rule that every page says whether a feature is implemented.

Carried over from the clean-up, to finish alongside:

- [ ] Name the diagnostic numbers in the modules that do not report through
  `Reject`. The survey is in `RECORDS.md`, in the paused clean-up notes.
- [ ] Two gates fail from unfinished earlier work. All three that failed had
  a test setup older than the automatic lookup of the standard library; the
  setups were repaired on 2026-12-05, and what is left is this:
  - `compiler/tests/debug-capability` passes again (127 assertions). Its
    probe lacked the `support` folder beside it.
  - `runtime/tests/managed-text/support-install-check.ps1` now gets as far
    as its 26th compile and fails there: it expects a program with only
    numbers to compile when `support\Managed.UBE` is missing, and the
    compiler answers E_ASSET 2/3/0. Since the library is looked up for every
    program, `ManagedSupport.NeedsSource` sees the library's own text and
    classes and always answers yes. Decide whether only what the program
    uses should count (then a small program again needs no support), or
    whether the expectation is out of date.
  - `bootstrap/tests/concurrent-compilation` lacked the `library` folder
    beside its test program. With it, the first cases pass and the case
    "work quota boundary two workers" fails (report line
    `0,1,5,6,56,1,1,117,...`). Not diagnosed. When it passes, the gate will
    build the whole compiler about 39 times; make it cheaper first.
- [ ] Make the expensive gates cheaper without testing less. The audit of
  2026-12-05 (`../bootstrap/RECORDS.md`, "Scripts removed on 2026-12-05")
  found: several gates build each test program six times, where four of the
  builds only prove that the test can fail; `expression-binding/allocation-check`
  does 54 clang builds and `source-scanning/check` about 88, one per case;
  four gates each build the whole compiler for one small probe and could
  share one; `conversion-functions` spends 147 of 166 seconds running its
  program, because `BinaryFloat.TryParseDecimal` is slow on extreme
  exponents. `runtime/tests/managed-text/fault-check.ps1` and
  `runtime/tests/variant/storage-check.ps1` are run by nothing: they need
  an emitted program that no script gives them.
- [ ] A procedure whose frame is larger than a page (4 KB) does not link in
  an unoptimized build: `undefined symbol: __chkstk`, reported as
  E_BACKEND 0/102/1. The runtime has no stack probe. Any user's program with
  a long procedure meets this; so far the compiler's own source and the test
  programs are kept below the limit by splitting procedures. Met again on
  2026-12-01 by a test program for `Declare` and by the compiler's own
  `NativeExpressions.EmitCall`. Only the gates that build the compiler's
  source unoptimized (`emission-cancellation`, `request-cancellation`) notice
  the second kind; the ordinary build is optimized and does not.
- [ ] `compiler/tests/ide-context/loading-check.ps1` fails now and then: the
  optimized program returns 4, which is its check of two threads parsing at
  the same time (`ParallelRequests` in `loading-probe.bas`). Found on
  2026-12-01 during the `Declare` verification; it also happens with the
  sources and compiler of commit 3bac781 (3 runs of 10), so it is
  older than `Declare`. Either the test's waiting or the thread safety of
  parsing is at fault; the cause is not known yet.

Paused earlier work. Notes are in `RECORDS.md`, section "Unfinished work moved
from compiler/Progress.md on 2026-11-30":

- [~] Code clean-up of the compiler and UBECore (named constants, then
  readability, behavior unchanged). Started 2026-11-30 and paused when the
  language was redefined.
- [~] Architecture-review follow-up from 2026-11-28: cancellation across
  compiler phases, runtime value and collector invariants, refusal of
  overlapping builds to one output, the debug-capability regression. The list
  is in `../Workplan.md` under "Architecture review follow-up".

A constraint to keep in mind: the bootstrap accepts at most 524,288 tokens per
project (`MaximumProjectTokens` in `../bootstrap/src/SourceParser.bas`). The
limit was 262,144 until 2026-12-01, when `Property` procedures took the
compiler past it and it was raised.

## Complete language and product support

- [ ] Make the native runtime part of UBECore, as the owner decided on
  2026-11-30. First move ownership: the runtime text becomes UBECore source,
  split into the per-platform `ube.target.*` layer and the portable rest, and is
  no longer authored inside VB6 modules. Then rewrite pieces in UBE as `Declare`,
  `AddressOf` and pointer types become available. Starts after the test baseline
  is settled. Decision, measurements and open details:
  [Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#runtime-ownership).

- [ ] Make `String` literals static, so that evaluating one allocates nothing,
  and let the compiler source hold its fixed text in place. Today a literal is a
  managed allocation on every evaluation, so the compiler keeps its text in
  [the text catalog](text/README.md) instead. This needs static text in the
  managed runtime and a literal-only `String` subset in the bootstrap. When it
  is done, the catalog and its generated module can be retired.

- [x] Align existing arithmetic parsing and evaluation with the owner's
  2026-11-28 VB6 grouping decision. The corrected normative order is
  multiplication/division above integer division above Mod, with left-associative
  powers. Include both compiler paths, conditional expressions and constant/runtime
  agreement; requalify affected numerical algorithms, self-hosting and concurrency.
  Native VB6 oracles establish the target behavior; both compiler paths now pass
  corrected O0/O2 arithmetic gates. Numerical-library checks, successive self-builds,
  1004 common conformance assertions and the existing concurrency gate pass.
  Exact commands/artifact scope: Progress.md. This does not qualify full grammar
  conformance or the separately approved same-output conflict-refusal policy.

- [~] Implement the frozen grammar and semantic contracts, with ordinary
  algorithms in UBE libraries and only irreducible operations as intrinsics.
  Completed increment: checked integer multiplication, integer division and Mod,
  supporting portable UTF-8 scalar encoding/decoding in UBECore. Both compiler
  paths pass O0/O2 arithmetic and exhaustive scalar-codec gates, with renewed
  self-hosting, common conformance and concurrency regression evidence.
  Managed String and the typed UBECore text library now pass native O0/O2
  value/conversion/failure tests with precise tracing, allocation retry,
  deep cycles, worker roots and retained array payloads. Final self-builds,
  common conformance and concurrent compilation pass; scope is in
  `../std-lib/TEXT.md`, with exact evidence in Progress.md.
  Single/Double now pass literals/storage, constant and runtime arithmetic,
  comparisons, admitted scalar/text conversions, arrays/records and worker
  captures. Independent O0/O2 numerical/failure gates, renewed self-host fixed
  point, common conformance and concurrent compilation pass. The scoped
  resource-growth changes and remaining limits are in `FLOATING-POINT.md`.
  `Exit Loop` is qualified: Do/While/counted For and focused O0/O2 execution
  pass in both compiler paths; UBE also passes floating counters and focused
  scalar/String/Variant/record/object For Each controls and exact enumeration
  lease/root cleanup. Final self-host, common conformance, concurrency and
  clause-by-clause acceptance pass on corrected compiler 68e264aa.
  Scope and evidence: `LOOP-CONTROL.md`.
  Class references and source SyncLock now pass focused native and exact
  monitor-release controls, including recursive invocation isolation.
  Ordinary class instance fields, Sub/Function methods and Me now pass 28
  O0/O2 execution, collector, allocation and diagnostic checks. Repeated
  self-builds, 518 conformance assertions and full concurrency pass. Scope and
  exact evidence: `CLASS-MEMBERS.md`; array fields, initialization hooks,
  properties, events, interfaces and asynchronous field aliases remain open.
- [x] Implement the existing owner-approved `IS_IN_IDE` workplan item.
  Read-only Boolean False/True, conditional selection, guarded host lifetime
  and simultaneous opposing compilation contexts pass O0/O2 acceptance.
  Repeated self-build, conformance and full concurrency gates pass. The host
  fixture qualifies the launch contract; the GUI IDE remains future work.
  Scope and evidence: `IDE-CONTEXT.md` and `Progress.md`.
- [~] Prove managed memory, checked arithmetic, conversions, native threads,
  object/event lifetimes and foreign boundaries with focused acceptance tests.
  The admitted String/scalar/finite-aggregate profile is qualified; objects,
  events, finalizers and broader foreign boundaries remain separate clients.
- [ ] Deliver source-level debug information and compiler services for the
  native IDE, using the compiler's required thread-safe parallel implementation.
- [ ] Qualify optimization, diagnostics, malformed-input recovery and target
  portability independently; LLVM target availability alone is not evidence.
- [ ] Meet release requirements, sample requirements and offline documentation
  coverage, with implemented and planned behavior clearly distinguished.

The immediate task and exact evidence belong in [Progress.md](Progress.md).
