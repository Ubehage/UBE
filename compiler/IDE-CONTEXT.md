# IDE execution context

Owner-approved direction: expose `IS_IN_IDE` as a global, read-only Boolean
compiler-supplied constant. It describes the program's IDE execution context,
not whether the compiler was launched from an editor, optimization is disabled,
or debug information is present. Normal standalone execution is False; execution
hosted by the UBE IDE is True. It must not be a writable shared compiler global:
the final compiler retains the value in each compilation's context.

The UBE compiler implements both contexts and the guarded Windows launch contract
below. A repository-owned host fixture qualifies launch/debug lifetime behavior;
the GUI IDE and source-level debugger remain future work.

The VB6 bootstrap implements its host equivalent now. `BootstrapMain.Main`
resolves the value on each startup through a `Debug.Assert` helper; the assertion
always succeeds in the IDE and is omitted from built executables. A public
read-only `IS_IN_IDE` property exposes the cached value. The local `ExitProcess`
wrapper calls the Windows API, declared as `NativeExitProcess`, only outside
the IDE. Existing callers still exit Main immediately after the wrapper returns.
This is sequential VB6 host state, not the final compiler's concurrency design.

The focused native/IDE regression is in `../bootstrap/tests/host-ide/check.ps1`.
The test substitutes command input/output but retains actual Main, its helpers
and the remaining bootstrap modules. It checks all completion paths and includes
an isolated negative control that restores the old unconditional termination.

## Implementation findings and approved launch behavior — 2026-11-27

The implementation follows this approved integration boundary.
`CompilationRequest.TryCompile` already owns request-local inputs and arenas;
the execution-context selection belongs there and must travel with those facts.
Initial inspection found direct scanning/parsing in
`ProjectSyntax.TryAppendModuleInDomain` and no conditional compilation in either
compiler path. The UBE path now selects conditional source before parsing, as
recorded below. A binder-only False constant would not complete this item.

The tracked IDE folder contains design and planning entry points, but no current
IDE application or launch/debug protocol. References in IDE/TODO.md to an
application/workplan do not identify files present in this checkout. The locked
IDE design requires compiler and user-program processes outside the IDE process.

The owner explicitly approved the separate guarded IDE-run artifact boundary
on 2026-11-27. The accepted behavior is:

- Ordinary builds bind `IS_IN_IDE` to Boolean False, including conditional
  compilation. Launching the compiler from an editor does not change it.
- An explicit IDE-run compilation request binds it to Boolean True. This
  request state is private to that compilation; source code cannot assign,
  redeclare or override the supplied symbol.
- An IDE-run artifact requires a live host launch session before any source
  initializer or entry procedure executes. Without that session it reports an
  actionable launch error and does not run source code. A standalone build is
  required to run independently; it uses False.
- Implement and test the minimal host/session boundary against a repository-owned
  host fixture, preserving the future IDE's process isolation. Do not claim that
  this fixture constitutes a finished IDE or debugger. Exact transport and
  lifecycle checks must be reviewed against the accepted launch behavior before
  implementation; a persistent environment flag alone is not a live session.

This preserves a true compile-time constant and prevents a copied IDE artifact
from silently executing True outside its intended host. Making the same artifact
switch to False at runtime cannot undo branch removal by `#If IS_IN_IDE Then`.
It would require a different language/build contract, not just another binding.

The Windows host/session contract uses a unique named job
`Local\UBE.IDE.<32 hexadecimal digits>`, with kill-on-last-handle-close and no
breakaway flags. A host creates a non-inheritable job handle, rejects name
collisions, and uses `PROC_THREAD_ATTRIBUTE_JOB_LIST` to put the target into the
job atomically during process creation. It retains the sole lasting job handle
through run/debug execution and supplies the name in the target's private
`UBE_IDE_SESSION` environment block. It must not mutate shared host environment
state or pass the job handle to children. Ending the session closes that handle.

Before runtime-context allocation or source initialization, a hosted executable
opens a non-inheritable query handle, validates actual process membership and
the kill/no-breakaway flags, then closes that transient handle successfully.
Failure reports `E_IDE_CONTEXT` and exits 125 without running source. A stale
environment value or unrelated named job does not satisfy membership. This is
a cooperative lifetime contract, not authentication or a hostile-process sandbox;
an additional retained job handle would extend the session and violates the host
contract. Atomic job assignment requires Windows 10/Server 2016 or later.

Explicit `--build-ide` and `--emit-llvm-ide` requests select True and include the
guard. Ordinary command forms and the existing compilation API default to False.
Hosted library artifacts without an executable entry are rejected. The host
fixture exercises this boundary without representing a finished IDE or debugger.

Acceptance must cover both values in ordinary and conditional expressions,
write/redefinition/ByRef rejection, normal builds started from an editor,
missing/invalid/ended host sessions before source initialization, deterministic
diagnostics and output preservation, simultaneous opposing-context requests,
and the existing self-host/conformance/concurrency gates. The root README and
GitHub main must be updated after completion, as requested by the owner.

### Admission baseline

The qualified Exit Loop compiler `68e264aa/generation-2/UBE.exe` was invoked
with `--emit-llvm <sample.UBE> <sample.ll>` through
`rtk proxy powershell -NoProfile -Command` for three isolated native-envelope
samples. A literal-zero Main emits successfully. A Main reading `IS_IN_IDE`
is rejected with `E_COMPILE`, operation/code/reason `0/2/10`, at `builtin.bas:5:4`.
A file starting `#If IS_IN_IDE Then` is rejected with `E_LOAD`, `8/3/2`, at
`conditional.bas:4:1`. Both rejections exit 1 and retain exact preexisting
output sentinels. Evidence and asserted output-preservation results are in
`%TEMP%/ube ide context admission OBfiu1/report.json`. These are admission
baselines, not successful implementation tests.

The reproducible baseline gate was
`compiler/tests/ide-context/admission-check.ps1`, run with
`-CompilerExe <qualified-UBE.exe>`. It was removed on 2026-12-05, because it
expected `IS_IN_IDE` to be refused and the compiler now accepts it.

It passed on the same 68e264aa second self-build compiler: a successful control,
both exact unsupported-feature diagnostics, sentinel preservation, identical
control LLVM after each rejection, and no leaked publication stage. Evidence:
`%TEMP%/ube ide admission 683c9131-1f1a-448d-b6b0-ccb626b8d139/report.json`.
The report records the compiler hash. This gate intentionally expected the old
admission boundary; it must not be presented as implementation acceptance.

### Initial integration map (historical)

- Pass the selected target context through request-owned loading/binding facts;
  neither `CommandOptions.CommandRequest` nor the current manifest has such a
  selection. Optimization and DebugInformation must not determine it.
- Add conditional selection before `ProjectSyntax.TryAppendModuleInDomain`
  invokes the scanner/core parser. Preserve the existing normative file-local
  constants, unshadowable supplied symbols, inactive-branch behavior, source
  coordinates and opaque assembly payload rules rather than admitting only a
  hard-coded `#If IS_IN_IDE` spelling.
- `ExpressionBinder.LookupName`, its name/member expression path, and
  `ConstantDependency` need deliberate predefined-constant handling. Merely
  setting `ConstantKnown` with SymbolIndex zero is rejected by existing later
  checks. Reject redefinition at symbol registration, not after ordinary lookup
  has already shadowed the supplied identifier. Writable facts govern writes
  and direct ByRef admission.
- Existing Boolean facts (`KwBoolean`, -1/0, not writable) and native constant
  emission suffice; no new native expression opcode is needed. The selected
  value must be resolved into immutable expression facts before native workers
  start, preserving the current concurrency model.
- Preserve ordinary grouped ByRef semantics: direct writable-reference use of
  IS_IN_IDE rejects, but a parenthesized expression may supply a temporary under
  the existing language rule. (Changed on 2026-12-04: a value that is not a
  variable reaches a ByRef parameter as a copy, as in VB6, so `Take IS_IN_IDE`
  is accepted like `Take (IS_IN_IDE)`; `tests/untyped-declarations/README.md`.) Do not create a synthetic zero-node BoundSymbol:
  declaration indexing requires real syntax-backed identities. Explicit
  predefined expression facts must pass both ConstantDependency and the ordinary
  name-value guard. Registration checks must distinguish lexical declarations
  from separate namespaces such as labels and qualified fields.
- Bootstrap integration points are `ProjectLoader.ProjectContext`,
  `SourceParser.ParseProject`/`LexSource`, and `SourceSemantics`. The VB6
  `BootstrapMain.IS_IN_IDE` describes the compiler's host and must never be used
  as the target program's value.

### Conditional-compilation dependency checkpoint (historical)

`ConditionalExpressions.bas` evaluates the separate directive grammar using
existing constant arithmetic, text operations and request-owned symbols.
`ConditionalSource.bas` performs per-file branch/constant selection, registered
in the compiler package and wired into normal project loading. The loader now
supplies IS_IN_IDE from an explicit per-load Boolean, retained in each parsed
module and checked for consistency before append/binding. Default loading is
False; appended support inherits that same context. Ordinary binder integration
and concurrent frontend isolation pass the focused gates below. There is no
new IDE-run command at that historical checkpoint. The completed commands and
host protocol are described above.

The new SourceScanner range/selection APIs retain original source bytes and
physical byte/UTF-16 positions, recognize opaque Asm blocks and share the
ordinary comment/continuation rules. Verification:

- `rtk proxy powershell -NoProfile -File compiler/tests/conditional-compilation/scanner-check.ps1 -CompilerExe <68e264aa generation-2/UBE.exe>`: 30 O0/O2 executions pass, including changed observations and escaping-helper failure controls. Evidence: `ube conditional scanner 07137975-4114-41e3-a303-f037d47e13ec`.
- `rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1 -BootstrapExe <d798 seed>`: all 90 existing groups pass. Evidence: `ube source scanning 57176708-c059-4450-8fe2-bb03f077a0aa`.

The selection gate passes 25 authored cases at O0/O2 and four negative-control
runs (`ube conditional selection be6ab975-58cc-4175-bd08-a22f03cd1177`). The
integrated project gate passes six native runs and original-coordinate failure,
output preservation and deterministic recovery checks on dd683241 second self-build
(`ube conditional projects 7e114939-875c-4f3d-a035-945b8dc045c5`). Run the
respective `selection-check.ps1` and `project-check.ps1` in
`compiler/tests/conditional-compilation` with `-CompilerExe` set to that compiler.
The repeated compiler build passes with identical LLVM and native differences
limited to the COFF timestamp; exact hashes are recorded in Progress.md.
These qualify the conditional frontend dependency, not the full hosted execution contract.
The first broad selection-test package contained both the CLI Main and the
test Main; correcting that harness exposed O0 stack-probe calls in the broad client.
The new directive dispatch was separated from source traversal without changing
its branch operations. Selection tests now compile their real dependency
closure. Current integrated evidence follows.

### Standalone and frontend checkpoint (before hosted integration)

The 35885756 second self-build compiler passes repeated self-build comparisons and
the expanded project gate: 12 native O0/O2 runs, four builtin write/reference/
redefinition rejections with preserved outputs, original source coordinates and
deterministic recovery (`ube conditional projects
ab3debff-1f0e-46a9-9f9a-8ec93305df09`). Full/None debug settings do not select an
IDE context. A grouped ByRef expression uses a temporary as required by the
existing language definition; direct writable-reference use rejects.

`compiler/tests/ide-context/binding-check.ps1 -CompilerExe <dd683241 second self-build>`
passes all six O0/O2 runs for 13 source cases evaluated False/True/False, including
changed-value and escaping-failure controls (`ube context binding
14358ed5-42f4-45d9-bb40-b20201d7173e`). Field/label namespaces are preserved;
a matching package named IS_IN_IDE resolves in qualified receiver position,
while the bare identifier remains the supplied Boolean.

`compiler/tests/ide-context/loading-check.ps1 -CompilerExe <dd683241 second self-build>`
passes six O0/O2 runs with default False, explicit opposing values, append
inheritance, mixed-context rejection and exact Unicode coordinates. Two workers
perform eight independent loads each after a both-ready rendezvous (`ube context
loading 812dad30-79e6-4695-936a-0c2072c250a4`). This tests frontend requests; it
does not implement a hosted executable or a launch session.

Broad expression binding passes 84 cases/37587 assertions at both O0/O2 and the
changed-source control. Common CLI conformance passes 1004 assertions across
the 4c2a480f seed and the new compiler. The corrected e0874b0b seed additionally
passes 510 seed conformance assertions and the complete current-source compiler
concurrency gate, including native backend timeout/recovery. Exact commands,
compiler hashes and capacity-regression evidence are recorded in Progress.md.
Final hosted execution and regression acceptance are recorded below.

### Final hosted acceptance — 2026-11-27

The final compiler is the second self-build of `ube compiler rebuild
5c66c361-60ad-4cae-9670-1c1ab27e8e10`, SHA256
`3BB5B9E82A39BBEC607F5ED07926FF3B8E30A3B54EA03CD129FAD8E52D492116`.
`compiler/tests/ide-context/session-check.ps1 -CompilerExe <final compiler>`
passes 35 checks: O0/O2 ordinary False and hosted True, rejection before source
initialization, missing/malformed/stale/unrelated sessions, invalid job flags,
collision refusal, delayed resume with the session retained, and termination
when the host closes while the target is running or suspended. Evidence:
`%TEMP%/ube ide session 619cd81c-46a9-4a8a-91a5-d36c1392bd57`.

The full `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe
<e0874b0b seed>` passes existing isolation/failure/publication/backend checks
and six context cases: independent baselines and simultaneous opposing values
in both assignment orders at O0/O2. Exact LLVM comparisons prove distinct
conditional selection and the guard only for True, before context initialization.
Evidence: `ube concurrent compilation 883b78b0-7350-404a-9f10-d6c7d372c654`.

Successive self-builds match LLVM byte-for-byte and native images except the
COFF timestamp. Final compiler-only conformance passes 518 assertions. Exact
commands, source provenance and further focused acceptance are in Progress.md.
All PowerShell gates use `rtk proxy powershell -NoProfile -File`.

The final `compiler/tests/conditional-compilation/project-check.ps1
-CompilerExe <final compiler>` passes 28 recorded checks, including both-context
write/direct-ByRef/shadow/directive rejection, ordinary library emission and
both hosted library rejections (E_BACKEND 0/1/1) with unchanged outputs. Evidence:
`ube conditional projects 6ca3c0b6-2604-4713-9dcf-e6b5ffd0fa1c`.

## Records moved from compiler/Progress.md on 2026-11-30

These sections were moved here unchanged when `Progress.md` was reduced to the
active task.

### Completed: IS_IN_IDE — 2026-11-27

The global read-only Boolean now works in ordinary expressions and conditional
compilation: standalone False and explicit IDE-hosted True. The approved Windows
guard validates a live named-job session before runtime or source initialization.
A repository host fixture qualifies running and paused/resumed lifetimes; the
GUI IDE and source-level debugger remain future work.

Final compiler: %TEMP%/ube compiler rebuild 5c66c361-60ad-4cae-9670-1c1ab27e8e10/generation-2/UBE.exe
SHA256: 3BB5B9E82A39BBEC607F5ED07926FF3B8E30A3B54EA03CD129FAD8E52D492116.
Use this path for <final compiler> below. All commands use
`rtk proxy powershell -NoProfile -File`:

- `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <b64b7e2f/UBE.exe>`:
  PASS, 35568/35874 ms; matching source/asset ledgers, identical LLVM SHA256
  7CB5DC83E83F29B9E121250652BA4DF39EE401471E292FBC34BC6693BA423BFD,
  native differences only at COFF timestamp offset 128. Evidence: final compiler
  directory above. Warm compiler b64b7e2f was built from qualified 35885756 and
  current sources; this repeat gate establishes final qualification.
- `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <final compiler> -BootstrapExe <e0874b0b seed> -CompilerOnly`:
  PASS 518 CLI assertions, deterministic O0/O2 results and failure/output preservation;
  evidence ube compiler conformance 6edf8722-e32e-4531-b2ab-f008e9a4c71a.
  The earlier 510 seed assertions below are explicitly reused.
- `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <e0874b0b seed>`:
  PASS existing checks plus six context cases, simultaneous opposing requests
  in both assignment orders at O0/O2, exact LLVM and entry-guard placement;
  evidence ube concurrent compilation 883b78b0-7350-404a-9f10-d6c7d372c654.
- `compiler/tests/ide-context/session-check.ps1 -CompilerExe <final compiler>`:
  PASS 35 checks including exact startup rejection, initializer protection,
  delayed resume and host-close termination; evidence
  ube ide session 619cd81c-46a9-4a8a-91a5-d36c1392bd57.
- `compiler/tests/conditional-compilation/project-check.ps1 -CompilerExe <final compiler>`:
  PASS 28 recorded checks: 12 native controls, both-context readonly/redefinition
  rejection, ordinary library emission, both hosted library rejections with
  E_BACKEND 0/1/1, preserved outputs, Unicode locations and deterministic recovery;
  evidence ube conditional projects 6ca3c0b6-2604-4713-9dcf-e6b5ffd0fa1c.
- `bootstrap/tests/command-options/check.ps1 -BootstrapExe <e0874b0b seed>`:
  PASS 36 vectors at O0/O2, 19 allocation failure/retry sites and negative control;
  evidence ube command options ec5d4810-4967-4f31-85b3-19b2e1814e35.
- `bootstrap/tests/self-hosting/package-check.ps1`: PASS 350 packaging assertions;
  evidence ube self-host sources 126a6382-70f0-4026-a5c2-1b9a2cd51d9c.
- `runtime/tests/ide-context/guard-check.ps1`: PASS six O0/O2 runs, 16 API-fault
  cases per positive, changed-expectation and bypassed-membership controls;
  evidence ube IDE guard 21f7d6c8-6a49-4633-b79d-7a32f588aa85.

Runtime/template/import parity passes: 256588 runtime bytes/sum20872313;
328 templates/48744 bytes/sum3905817; 45 imports. Focused evaluator, selector,
binding, scanner, capacity and regression evidence follows with provenance.

Public example checks pass four O0/O2 expected/changed runs on the final compiler
(ube conditional example 81e96d35-e378-4a12-be6e-1ef38e65d874). Documentation
validation passes 278 pages/4799 references/191 word pages and 13 navigation unit
groups. Browser rendering, clicked local-file navigation and clipboard behavior
remain unverified because browser access is unavailable.

Next handoff: continue the existing complete-language-and-product-support area
in Roadmap.md. Remaining object/event lifetime, foreign-boundary, library and
debugger requirements remain open; this completion does not claim full language
support. Publish the reviewed implementation and concise README update to main
as requested, excluding the owner's unrelated AGENTS.md edit.

### IS_IN_IDE implementation history — 2026-11-27

The owner requested completion of the existing `IS_IN_IDE` item, followed by
a concise README update and push to GitHub main. The preceding Exit Loop work
was published as commit 966b7a9. Its contract and the proposed guarded IDE-run
artifact behavior are in [IDE-CONTEXT.md](IDE-CONTEXT.md).

Initial inspection finds no conditional-compilation implementation and no
tracked current IDE launch/debug protocol. The existing request-local compiler
pipeline is the integration point. A compile-time True artifact needs a defined
host-only launch boundary to avoid silently executing True standalone. Owner
approval of that architectural boundary was subsequently granted. Independent conditional
compilation work proceeds under the existing normative directive grammar:
request-local expression evaluation reusing ConstantValues/ConstantText, and
scanner selection that retains original byte/UTF-16 coordinates. No host protocol
or IDE-run build behavior was implemented before that approval. The owner has now
approved the separate live-host-guarded executable boundary. Implementation uses
the named-job lifetime contract recorded in IDE-CONTEXT.md; compilation context
remains request-local and existing standalone calls default to False.

The reproducible `compiler/tests/ide-context/admission-check.ps1` gate (removed
on 2026-12-05, see above) passed on the preceding qualified compiler: positive control, two exact unsupported
diagnostics, preserved outputs and identical recovery. Evidence is
`%TEMP%/ube ide admission 683c9131-1f1a-448d-b6b0-ccb626b8d139/report.json`.
This proves the starting boundary only; it is not feature acceptance.

Initial delegated ownership: counted_tests owns ConditionalExpressions.bas,
the necessary existing ConstantValues operator support and expression tests;
foreach owns reusable SourceScanner logical-line/range support and scanner
tests. Root owns directive selection, project integration, builtin binding and
documentation. All state must remain request-local. Existing core precedence
must not be changed to match the separate conditional-expression grammar.

Independent implementation checkpoint: SourceScanner has the logical-line,
range and selected-source APIs; the evaluator and ConditionalSource selector
are registered in production packages and wired into project loading for
file-local conditional constants. Target execution-context injection and the
ordinary IS_IN_IDE builtin were absent from that checkpoint. The ordinary binder shares constant text parsing and
formatting helpers with the directive evaluator instead of duplicating them.

Focused evaluator gate passes 56 cases at O0/O2 with changed expectations,
exact diagnostic columns, invalid-input recovery and both zero/sticky Err
preservation (`ube conditional expressions 3467539e-a25e-4b59-a5c7-5ade465aacce`).
The hardened scanner gate passes 30 O0/O2 executions, with changed expected
observations and escaping-helper failure controls (`ube conditional scanner
07137975-4114-41e3-a303-f037d47e13ec`). Production SourceScanner is unchanged
from the passing 90-group scanner regression.

The first selector gate passes all 25 source cases at O0/O2, plus escaping-failure
controls (`ube conditional selection 965e2b34-5cd9-4a5e-9844-f989cdb7e1fd`).
Its original nonzero-return control was too weak: selection-check.ps1 now
changes the first expected source byte and requires assertion exit 2. The
stronger six-run gate passes at O0/O2 (`ube conditional selection
be6ab975-58cc-4175-bd08-a22f03cd1177`). The real dependency closure is copied
once per gate, keeping every optimization/control run on the same sources.
Constant-values (137 vectors) and constant-text (19 literals plus span/growth/
concatenation/order) regressions pass. Expression-binding passes 84 cases and
37,587 assertions at both O0/O2, with the changed expression rejected at
assertion 759 (`ube expression binding 8026555f-de65-4f4e-b39c-8cfac1f8f45a`).
The gate captures input sources and applies noinline/optnone only to its
assertion Main; production LLVM is unchanged and remains optimized at O2.
Both production assembly checks pass without stack-probe references.

The conditional frontend checkpoint passes the repeated self-build gate in
`ube compiler rebuild dd683241-8d4f-4bfe-a789-c225b8567806`: builds 35130/36649 ms,
identical source ledgers and native assets, byte-identical LLVM SHA256
`3A0B6311F9D9B90186B2B01D18803B080D25D65B7D92B592485E702763A012A6`, native
differences only at COFF timestamp byte 128. Second self-build SHA256 is
`34FA412EBFDEBBEBC27AA9E3692158A2B9092C2C51DFCCDFD3B5F3F0BC2AF3B5`.
On that compiler, project-check.ps1 passes six native O0/O2 controls plus
original-coordinate rejection, output preservation and corrected deterministic
emission (`ube conditional projects 7e114939-875c-4f3d-a035-945b8dc045c5`).
This qualifies the conditional frontend checkpoint, not the full IS_IN_IDE goal.

The same dd683241 second self-build compiler passes all 518 common CLI assertions:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
-CompilerExe <dd683241 generation-2/UBE.exe> -BootstrapExe <0c4aedea build/UBE-Bootstrap.exe>
-CompilerOnly`. Evidence: `ube compiler conformance
c1fec3cc-bc43-4543-8897-e6c195371fc7`. This checks deterministic O0/O2 emission
and native results, malformed input, output identity and preservation across
backend failure/timeout. The unchanged seed corpus result is explicitly reused.

Current-source concurrency is not yet qualified. Running
`rtk proxy powershell -NoProfile -File bootstrap/tests/concurrent-compilation/check.ps1
-BootstrapExe <0c4aedea build/UBE-Bootstrap.exe>` stops before assertions in
`ube concurrent compilation e3a3ad06-4cc4-411f-a109-a2032b97f26c`: the bootstrap
reports E_LIMIT, syntax node limit exceeded, at NativeManagedLayout.bas:106:15
while binding the enlarged compiler-plus-probe package. Investigate the existing
bootstrap capacity strategy narrowly before changing any compiler architecture.

Current unqualified implementation adds IsInIDE to parsed module facts and
explicit TryLoadWithContext/TryAppendModuleWithContext/TryScanWithContext APIs.
Default loads select False; appends inherit context and reject mixed contexts.
Conditional selection receives the same Boolean as ordinary binding. No command
selects True and no host protocol is introduced pending owner approval. Focused
binder and loader tests are being added before a new compiler qualification.
The seed failure was aggregate (the isolated reported module has 862 AST nodes).
The bootstrap now grows its project node array with checked Long arithmetic;
per-module, token and depth guards remain. The fresh seed in `ube source parsing
4c2a480f-c671-40b6-9e29-fe22c134c4f7/build/UBE-Bootstrap.exe`, SHA256
`05913A847293A4E46045FD7547367B5A5BBEA969EA4E44CE9F7073B4650FC696`, passes
`bootstrap/tests/source-parsing/check.ps1 -BootstrapExe <that seed>`: 46 cases,
including exact 90013/131072/131073/180025-node trees and rejection/recovery.
Evidence: `ube source parsing f368869e-58e9-48a2-b45d-66b14ab8ab84`. A stale
While rejection was corrected to assert its already-supported AST, retaining
an invalid loop-exit rejection. Concurrency must still be rerun on this seed.

The updated source package passes 350 assertions with
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
(`ube self-host sources d4858faf-f51c-484d-a62a-6664f4587aea`). The first focused
builtin binder O0 build exposes two unavailable stack-probe references in
ResolveReference/BindAssignedValue (4120/4200-byte frames). Their member-selection
and scalar-assignment bodies were extracted into ResolveMemberValue and
BindScalarAssignment. Moved-body comparison passes after indentation/result-name
normalization (`ube binder extraction 74e42e2a-80fd-4a83-99b5-90d1a1dfb006`);
stack checks are not suppressed. The subsequent O0 build succeeds, but the first
binder assertion fails in `ube context binding
3dd42a9e-52b1-4430-8c9d-3be6f2ace822`: instrumentation identifies diagnostic 9/3
because the fixture supplied an empty package name. The fixture now supplies
a valid package name; production code is unchanged. The rerun passes all six
O0/O2 executions: 12 cases each evaluated False/True/False, changed-value exit 1
and escaping-failure exit 99 (`ube context binding
1bb29981-6b07-4b83-8980-5515010aa833`). The captured O0 assembly has no stack-probe
references. Run `compiler/tests/ide-context/binding-check.ps1 -CompilerExe
<dd683241 generation-2/UBE.exe>`. Broader binding regression still needs renewal.

The loader/concurrent-context fixture exposed a separate 4712-byte O0 frame in
ProjectManifest.TryParse. Its key/value application body is now ApplyValue,
with exact moved-body comparison (`ube manifest extraction hOlz6e`). The existing
manifest gate passes 53 vectors at O0/O2, changed-input rejection, seven decoding
cases and all seven allocation/growth/publication fault sites with recovery and
zero live blocks. Command: `rtk proxy powershell -NoProfile -File
bootstrap/tests/project-manifest/check.ps1 -BootstrapExe <4c2a480f seed>`.
Evidence: `ube manifest 63a3b96b-903e-43a4-9b26-19533b55a7ac`. Its stale .cls
rejection was replaced with .cls acceptance and .frm rejection, matching existing
class support. The loader/concurrent-context fixture passes all six O0/O2 runs
(positive 0, changed observation 1, escaping helper failure 99) in `ube context
loading 812dad30-79e6-4695-936a-0c2072c250a4`. Each of two opposing-context workers
completes eight fresh loads after a both-ready rendezvous and checks distinct
100/101 source values with Err zero. The gate also checks default False,
append inheritance, mixed-context/redefinition rollback, and exact Unicode
coordinates. Command: `compiler/tests/ide-context/loading-check.ps1 -CompilerExe
<dd683241 generation-2/UBE.exe>`. This proves concurrent frontend loading, not
hosted native artifact behavior.

A package named IS_IN_IDE retains its qualified namespace: LookupName selects
the matching package only in member-receiver position, keeping bare IS_IN_IDE
as the supplied Boolean. The expanded 13-case binder gate passes all six O0/O2
executions (`ube context binding 14358ed5-42f4-45d9-bb40-b20201d7173e`). Broad
expression binding also passes 84 cases/37587 assertions at both O0/O2, its
changed grouped-argument control at assertion 759, and both production no-probe
assembly checks (`ube expression binding dca3a83b-3922-441b-aaed-170c7d4e76d9`),
using the 4c2a480f seed with `bootstrap/tests/expression-binding/check.ps1`.

The renewed repeated build passes in `ube compiler rebuild
35885756-89b9-40ca-8649-111f08843c75`, using dd683241 second self-build as initial
compiler. Builds take 37969/37056 ms, all source/asset ledgers match, LLVM is
byte-identical with SHA256
`4EB91034C06D24C88DB7A764DE7D15978BC45BA89F00DB2A1C0B552400A29F5E`, and the
native files differ only at COFF timestamp byte 128. Second self-build SHA256 is
`78663AB109FB58E421826EE18BE8CCEF541341656549BA01E8EFFF0D907C782A`.
On that compiler, the expanded conditional project gate passes 12 native O0/O2
runs, four builtin rejection/output-preservation cases, located source errors
and deterministic recovery (`ube conditional projects
ab3debff-1f0e-46a9-9f9a-8ec93305df09`). Standalone tests include Full/None debug
settings, ordinary constant initializers and grouped ByRef temporary execution.

Full conformance passes 1004 assertions across the 4c2a480f seed and this compiler
(`ube compiler conformance d5355b2c-c76d-4f79-adfb-1bd14131b00a`), including both
backend timeout/output-preservation paths. Run `bootstrap/tests/self-hosting/check.ps1`
with `-CompilerExe <35885756 second self-build>` and `-BootstrapExe <4c2a480f seed>`.
The renewed current-source concurrency gate stops before its runtime assertions:
`ube concurrent compilation 60bc5b95-1deb-4ce8-860c-b255f81273be/process-2.stderr`
reports bounded native escape analysis failure. The seed's NativeEscapes still
rejects NodeCount above 131072; aligning that guard with actual retained storage
and adding a focused above-ceiling escape-analysis regression is in progress.

The seed escape guard now checks actual retained syntax/binding storage rather
than the obsolete node ceiling. `bootstrap/tests/native-escapes/capacity-check.ps1`
passes ownership at 131072/131073/180025 nodes, malformed input preservation/retry,
and restored-cap/wrong-owner negative controls. Fresh seed:
`ube escape capacity e0874b0b-5f73-44cd-8072-0af838a0162f/seed/UBE-Bootstrap.exe`,
SHA256 `91C0A590791FD1120D558EA165C42B47103524BC87DE4B1C500FA1799699D467`.
It emits the retained full compiler package successfully. The matching existing
host escape gate also passes against dca3a83b's escapes.UBE (`ube host escapes
0d0f0ffb-8482-43d6-ab5c-b0fbed26ed96`). Full concurrency and seed-only common
conformance have been rerun using this seed; the UBE compiler itself is unchanged.
Seed-only conformance now passes all 510 assertions (`ube compiler conformance
ae168a65-d29f-4b83-9ebb-31b5621553f3`), including backend timeout preservation.
The current-source concurrency gate passes completely (`ube concurrent compilation
38fc6f0f-0f71-4a18-85eb-b1c5f70c8031`): worker/request isolation, cancellation,
fresh failures, checked quotas, competing publication, retained-close retry,
simultaneous native backends and isolated timeout/recovery. Command:
`rtk proxy powershell -NoProfile -File bootstrap/tests/concurrent-compilation/check.ps1
-BootstrapExe <e0874b0b seed>`.

The source profile and public conditional/lexical articles now distinguish the
qualified standalone behavior from pending hosted execution. The extracted
manual example passes four O0/O2 expected-6/changed-7 executions (`ube conditional
example 4c425246-2310-45bf-a30e-92b1b00d11d1`; exact path is recorded in the docs
verification record). Static documentation checks pass 278 pages/4797 references/
191 word pages and 13 navigation unit groups. Browser access is unavailable;
visual layout, clicked local-file navigation and clipboard checks remain
unverified. No finished IDE or hosted artifact behavior is claimed.

Pre-approval completion audit (superseded by the owner's approval): standalone Boolean behavior, conditional integration, write
rejection, frontend context isolation, repeated self-build, common conformance
and existing compiler concurrency have evidence above. Actual IDE-hosted True
execution and rejection of out-of-context hosted artifacts remain unimplemented.
The proposed live-host/separate-artifact boundary in IDE-CONTEXT.md still awaits
the owner's architectural decision, requested earlier and pending through
multiple goal turns. No production command selects True. Independent work is
complete at this checkpoint; the goal is blocked on that decision, not complete.
After approval, implement the accepted host boundary and its focused acceptance,
renew affected qualification, complete documentation verification, then update
the root README, commit and push main and verify the remote commit as requested.
No completion commit/push has been made for this item. The preceding Exit Loop
publication remains 966b7a9; the owner's AGENTS.md modification is untouched.

After approval, implementation adds explicit --build-ide/--emit-llvm-ide commands,
a request-local TryCompileWithContext entry, guarded native launch templates and
the named-job runtime check. Command parsing passes 36 exact vectors at O0/O2,
all 19 allocation failure/retry sites and the changed-command control (`ube
command options ec5d4810-4967-4f31-85b3-19b2e1814e35`). Runtime/templates/import
parity passes at 256588 bytes/sum20872313, 328 templates/48744 bytes/sum3905817,
and 45 imports. Hosted native execution tests and renewed qualification are pending.

