# IDE execution context (`IS_IN_IDE`)

This is the record of `IS_IN_IDE`, of conditional compilation (`#If`), which
was built for it, and of the way a program built for the IDE is started. The
work was finished on 2026-11-27.

**Not built yet:** the IDE itself and the source-level debugger. The host
used in the tests is a test fixture.

`IS_IN_IDE` is not described in `../lang-doc/language-spec.md`. It is entry
B27 of `../project-docs/spec-audit/decision-register.md`.

Words used here: the *seed* is the VB6-built bootstrap compiler. *O0* and
*O2* are the unoptimized and the optimized build. A *request* is one
compilation of one project. A Windows *job* is a group of processes that
Windows can end together.

## What the compiler does

### The constant

- `IS_IN_IDE` is a global, read-only `Boolean` constant that the compiler
  supplies.
- It says whether the program runs hosted by the UBE IDE. It does not say
  whether the compiler was started from an editor, whether optimization is
  off, or whether debug information is present.
- An ordinary build gives it the value `False`, in expressions and in
  conditional compilation. Starting the compiler from an editor does not
  change that. The debug settings Full and None do not change it either.
- A build for the IDE gives it the value `True`.
- Source code cannot assign to it, declare it again or shadow it. This is
  refused when the name is registered.
- Passed to a `ByRef` parameter, it reaches the procedure as a copy, like
  every value that is not a variable
  (`tests/untyped-declarations/README.md`).
- A package named `IS_IN_IDE` keeps its own name space: `LookupName` selects
  the package only where a member follows (`IS_IN_IDE.Member`). The bare name
  is the supplied constant. Labels and fields with this name are separate
  too.
- The value belongs to one request. It is not a shared writable variable of
  the compiler, so two requests with opposite values can run at the same
  time. It is resolved into unchanging expression facts before workers
  start.

### Where the value travels

- `CompilationRequest.TryCompile` uses `False`.
  `CompilationRequest.TryCompileWithContext` takes the value.
- `ProjectLoader.TryLoadWithContext`,
  `ProjectSyntax.TryAppendModuleWithContext` and
  `ConditionalSource.TryScanWithContext` carry it. Each parsed module keeps
  it, and it is checked to be the same before a module is appended or bound.
  A module appended later (library support) inherits it. Mixed values are
  refused.
- Conditional selection gets the same value as ordinary binding.

### Conditional compilation

- `ConditionalExpressions.bas` works out the expression of a directive. It
  uses the existing constant arithmetic and text operations
  (`ConstantValues`, `ConstantText`) and symbols that belong to the request.
  The binder shares these helpers and does not have copies of them.
- `ConditionalSource.bas` selects branches and constants for each file. It
  runs before the parser.
- `SourceScanner` has range and selection interfaces that keep the original
  source bytes and their byte and UTF-16 positions, so messages name the
  place in the file as written. They recognize `Asm` blocks as opaque and use
  the ordinary rules for comments and line continuation.
- The precedence of operators in ordinary expressions was not changed for
  the directive grammar.

### Building for the IDE

- `--build-ide` and `--emit-llvm-ide` select `True` and add the guard
  described below. The ordinary command forms use `False`.
- A library (a project without an entry procedure) built for the IDE is
  refused with `E_BACKEND` 0/1/1.

### The launch contract (Windows)

A program built for the IDE runs only inside a live session of a host.

The host:

- Creates a job with a unique name, `Local\UBE.IDE.<32 hexadecimal digits>`,
  with kill-on-last-handle-close and without the breakaway flags. It refuses
  a name that exists already.
- Holds a job handle that cannot be inherited, and uses
  `PROC_THREAD_ATTRIBUTE_JOB_LIST` to put the program into the job in the
  same step that creates the process.
- Gives the name to the program in the variable `UBE_IDE_SESSION` of the
  program's own environment block. It does not change its own environment
  and does not pass the job handle to a child.
- Keeps the only lasting handle of the job while the program runs or is
  debugged. Closing the handle ends the session, and Windows ends the
  program.

The program, before it allocates its runtime context and before any source
start-up code or entry procedure runs:

- Opens a query handle of the job that cannot be inherited.
- Checks that the process really is a member of the job and that the job has
  the kill flag and no breakaway flags.
- Closes that handle.
- On any failure it reports `E_IDE_CONTEXT` and exits with 125 without
  running source code. An old value in the environment, or a job with that
  name that the process is not in, does not pass.

Limits of the contract:

- It is a contract between cooperating programs about lifetime. It is not
  authentication and not protection against a hostile process.
- A second kept handle of the job would lengthen the session. That breaks
  the contract.
- Putting a process into a job at creation needs Windows 10 or Server 2016,
  or later.

### The seed

The seed has the same for itself as a VB6 program. `BootstrapMain.Main`
finds out at each start whether it runs in the VB6 IDE, through a helper
called by `Debug.Assert` (the assertion is carried out in the IDE and left
out of a built executable). A public read-only property `IS_IN_IDE` gives
the kept value. The local `ExitProcess` wrapper calls the Windows function,
declared as `NativeExitProcess`, only outside the IDE; callers leave `Main`
right after it. This value describes the seed's own host. It is never used
as the value for the program being compiled.

## Decisions

- **A program built for the IDE is a separate artifact with a guard**
  (2026-11-27). Reason: `IS_IN_IDE` is a constant when the program is built,
  and `#If IS_IN_IDE Then` removes a branch from the program. The same file
  cannot switch to `False` later. Without the guard, a copied IDE build
  would run with `True` outside the IDE without anyone noticing. A value in
  the environment alone is not a live session.
- **The compiler and the user's program run in processes outside the IDE
  process.** The host fixture keeps that separation.
- **No procedure may need a stack probe.** In an O0 build three procedures
  had frames above one page and needed `__chkstk`, which the runtime does
  not have: `ResolveReference` and `BindAssignedValue` (4120 and 4200 bytes;
  their member selection and scalar assignment moved to `ResolveMemberValue`
  and `BindScalarAssignment`), and `ProjectManifest.TryParse` (4712 bytes;
  its key and value part moved to `ApplyValue`). The moved bodies were
  compared with the originals
  (`ube binder extraction 74e42e2a-80fd-4a83-99b5-90d1a1dfb006`,
  `ube manifest extraction hOlz6e`). Stack checks were not switched off.
- **The seed's size limits follow real storage.** The larger compiler source
  passed two limits of the seed. The seed now grows its project node array
  with checked `Long` arithmetic; the limits for one module, for tokens and
  for depth remain. The seed's `NativeEscapes` checks the storage that is
  really kept, not the old ceiling of 131072 nodes.

## Verification

All commands use `rtk proxy powershell -NoProfile -File`. Evidence
directories are under `%TEMP%`.

The compiler that was checked (`<final compiler>` below):
`%TEMP%/ube compiler rebuild 5c66c361-60ad-4cae-9670-1c1ab27e8e10/generation-2/UBE.exe`,
SHA256 `3BB5B9E82A39BBEC607F5ED07926FF3B8E30A3B54EA03CD129FAD8E52D492116`.

The seed (`<e0874b0b seed>` below):
`ube escape capacity e0874b0b-5f73-44cd-8072-0af838a0162f/seed/UBE-Bootstrap.exe`,
SHA256 `91C0A590791FD1120D558EA165C42B47103524BC87DE4B1C500FA1799699D467`.

### Final gates

- `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <b64b7e2f/UBE.exe>`:
  PASS, 35568/35874 ms; matching source/asset ledgers, identical LLVM SHA256
  7CB5DC83E83F29B9E121250652BA4DF39EE401471E292FBC34BC6693BA423BFD,
  native differences only at COFF timestamp offset 128. Evidence: final compiler
  directory above. Warm compiler b64b7e2f was built from qualified 35885756 and
  current sources.
- `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <final compiler> -BootstrapExe <e0874b0b seed> -CompilerOnly`:
  PASS 518 CLI assertions, deterministic O0/O2 results and failure/output preservation;
  evidence ube compiler conformance 6edf8722-e32e-4531-b2ab-f008e9a4c71a.
  The seed's own 510 assertions passed in a separate run
  (`ube compiler conformance ae168a65-d29f-4b83-9ebb-31b5621553f3`).
- `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <e0874b0b seed>`:
  PASS existing checks plus six context cases, simultaneous opposing requests
  in both assignment orders at O0/O2, exact LLVM and entry-guard placement;
  evidence ube concurrent compilation 883b78b0-7350-404a-9f10-d6c7d372c654.
  The LLVM comparison shows that the two requests selected different
  branches and that only the `True` build has the guard, before the context
  is set up.
- `compiler/tests/ide-context/session-check.ps1 -CompilerExe <final compiler>`:
  PASS 35 checks including exact startup rejection, initializer protection,
  delayed resume and host-close termination; evidence
  ube ide session 619cd81c-46a9-4a8a-91a5-d36c1392bd57. What the gate checks
  is described in [tests/ide-context/README.md](tests/ide-context/README.md).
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

Runtime, template and import parity at that time: 256588 runtime
bytes/sum20872313; 328 templates/48744 bytes/sum3905817; 45 imports.

### Gates of the parts

These ran on earlier self-builds of the same day; the final gates above ran
after them.

The compiler named `dd683241` below is the second self-build of
`ube compiler rebuild dd683241-8d4f-4bfe-a789-c225b8567806`: builds
35130/36649 ms, byte-identical LLVM SHA256
`3A0B6311F9D9B90186B2B01D18803B080D25D65B7D92B592485E702763A012A6`, native
differences only at COFF timestamp byte 128. Its SHA256 is
`34FA412EBFDEBBEBC27AA9E3692158A2B9092C2C51DFCCDFD3B5F3F0BC2AF3B5`.

| Gate | Result | Evidence |
|---|---|---|
| Directive expressions (`compiler/tests/conditional-compilation/expression-check.ps1`) | 56 cases at O0/O2 with changed expectations, exact diagnostic columns, invalid-input recovery and both zero/sticky Err preservation | `ube conditional expressions 3467539e-a25e-4b59-a5c7-5ade465aacce` |
| `compiler/tests/conditional-compilation/scanner-check.ps1 -CompilerExe <68e264aa generation-2/UBE.exe>` | 30 O0/O2 executions pass, including changed observations and escaping-helper failure controls | `ube conditional scanner 07137975-4114-41e3-a303-f037d47e13ec` |
| `compiler/tests/conditional-compilation/selection-check.ps1` | 25 authored cases at O0/O2 and four negative-control runs. The control changes the first expected source byte and requires assertion exit 2 | `ube conditional selection be6ab975-58cc-4175-bd08-a22f03cd1177` |
| `compiler/tests/ide-context/binding-check.ps1 -CompilerExe <dd683241 second self-build>` | all six O0/O2 runs for 13 source cases evaluated False/True/False, including changed-value and escaping-failure controls | `ube context binding 14358ed5-42f4-45d9-bb40-b20201d7173e` |
| `compiler/tests/ide-context/loading-check.ps1 -CompilerExe <dd683241 second self-build>` | six O0/O2 runs (positive 0, changed observation 1, escaping helper failure 99): default False, explicit opposing values, append inheritance, mixed-context and redefinition rollback, exact Unicode coordinates. Two workers with opposite values each complete eight fresh loads after both are ready, and check distinct 100/101 source values with Err zero | `ube context loading 812dad30-79e6-4695-936a-0c2072c250a4` |
| `bootstrap/tests/expression-binding/check.ps1` with the 4c2a480f seed (the script was deleted later, in commit `a5243e7`) | 84 cases/37587 assertions at both O0/O2, its changed grouped-argument control at assertion 759, and both production no-probe assembly checks | `ube expression binding dca3a83b-3922-441b-aaed-170c7d4e76d9` |
| Constant values and constant text | 137 vectors; 19 literals plus span/growth/concatenation/order | |
| `bootstrap/tests/source-scanning/check.ps1 -BootstrapExe <d798 seed>` | all 90 existing groups pass | `ube source scanning 57176708-c059-4450-8fe2-bb03f077a0aa` |
| `bootstrap/tests/source-parsing/check.ps1 -BootstrapExe <that seed>` (seed `ube source parsing 4c2a480f-c671-40b6-9e29-fe22c134c4f7/build/UBE-Bootstrap.exe`, SHA256 `05913A847293A4E46045FD7547367B5A5BBEA969EA4E44CE9F7073B4650FC696`) | 46 cases, including exact 90013/131072/131073/180025-node trees and rejection/recovery | `ube source parsing f368869e-58e9-48a2-b45d-66b14ab8ab84` |
| `bootstrap/tests/native-escapes/capacity-check.ps1` | ownership at 131072/131073/180025 nodes, malformed input preservation/retry, and restored-cap/wrong-owner negative controls | `ube escape capacity e0874b0b-5f73-44cd-8072-0af838a0162f` |
| The seed's escape gate against the `escapes.UBE` of `dca3a83b` | passes | `ube host escapes 0d0f0ffb-8482-43d6-ab5c-b0fbed26ed96` |
| `bootstrap/tests/project-manifest/check.ps1 -BootstrapExe <4c2a480f seed>` | 53 vectors at O0/O2, changed-input rejection, seven decoding cases and all seven allocation/growth/publication fault sites with recovery and zero live blocks | `ube manifest 63a3b96b-903e-43a4-9b26-19533b55a7ac` |

`../bootstrap/tests/host-ide/check.ps1` checks the seed's own behaviour in
and outside the VB6 IDE. It replaces command input and output but keeps the
real `Main`, its helpers and the other modules. It checks every way `Main`
can end and has a negative control that puts the old unconditional
termination back.

### The manual

The example in the manual passes four O0/O2 expected/changed runs on the
final compiler (ube conditional example 81e96d35-e378-4a12-be6e-1ef38e65d874).
Documentation validation passes 278 pages/4799 references/191 word pages and
13 navigation unit groups. Not verified: how the pages look in a browser,
navigation by clicking in local files, and the clipboard. No browser was
available.

## Known problem

`compiler/tests/ide-context/loading-check.ps1` fails now and then. It is
listed as open in `Roadmap.md`.
