# Managed support: library code the compiler calls by itself

Some operations of the language are ordinary UBE code in the standard
library: joining two strings, converting text to a number, the collector,
waiting for an object lock. The compiler must be able to call that code in
every program, also when the program does not mention the library. The
modules that hold this code are called *managed support*.

This document describes how the compiler loads managed support, keeps it
apart from the program's own names, and calls it. The rules of managed memory
are in [`../lang-doc/managed-memory.md`](../lang-doc/managed-memory.md); the
runtime side is in [managed-memory.md](managed-memory.md).

Managed support uses no source package, no key in a project file, no language
attribute and no implicit library reference.

## The files

| File | Purpose |
|---|---|
| `managed-support-sources.txt` | The ordered list of the support modules. Today 20 files, all in `../std-lib/src/portable/`. |
| `package-managed-support.ps1` | Copies those files, byte for byte, into a compiler package, records their hashes and writes the installed project file. It refuses a destination that exists. |
| `managed-source-identities.ps1` | Generates `../compiler/src/ManagedSourceAssets.bas` from the same list, or verifies it. |

- The one source of each module is the file in the standard library.
  Packaging copies it. No second copy of an algorithm is kept.
- No test source and no model source is in the list.
- The installed project file is `support/Managed.UBE` beside the compiler.
  The compiler build (`../bootstrap/tools/build-compiler.ps1`) installs it.
- The compiler finds managed support only at that fixed place. It never looks
  in the current directory, in the environment, on the network or in the
  search paths of a user's project. Changing the working directory cannot put
  other files in its place.

## When support is loaded

The compiler decides from the parsed program, before it prepares any output.
It loads managed support when the program has one of these:

- a class, `New` or `SyncLock`;
- a string literal, the operator `&` or the operator `^`;
- a declaration with no written type, or with a managed type such as
  `String`;
- an intrinsic declaration whose role begins with `Text.` or `Managed.`, or
  is `Memory.Collect`.

A program that uses only numbers gets no managed support and has no
unresolved collector symbol. Such a program compiles even when the support
files are not installed. When the installed project file is present, the
compiler still protects all its source files from being overwritten as output
(see "Loading and failures").

## A private name space

A user must be able to name a module `ManagedMemory`, `Text` or `Utf8`
without changing what the compiler calls and without a "duplicate module"
error. Simply adding the support modules to the program would break that.

Every parsed module therefore carries a *lookup domain*
(`ProjectSyntax.ParsedModule.LookupDomain`):

| Domain | Modules |
|---:|---|
| 0 | The project's own source files |
| 1 | Managed support |
| 2 | The standard library, loaded as an ordinary library (`ProjectLoader.TryAppendStandardLibrary`). It gets none of the rights of managed support. |

- The compiler's loader sets the domain. Source text cannot set it. The
  ordinary way to add a module (`ProjectSyntax.TryAppendModule`) always uses
  domain 0. An invalid domain is rejected.
- Two modules may have the same name only when they are in different
  domains. Inside one domain a duplicate name is an error as before.
- Inside one domain the normal rules for modules, procedures and `Private`
  hold.
- Support code cannot reach a member of the project, and project code cannot
  reach a member of support. This holds for unqualified names, names
  qualified with a module or a package, type names, constants and array
  bounds.
- The lookup key of a module contains the domain. The compiler does not find
  an ambiguous symbol first and check visibility afterwards.
- `Main` is looked for only in domain 0.
- Project and support share the same tables of sources, tokens, nodes,
  symbols and layouts, with one numbering.

This is a rule of the compiler for its own support. It is not the handling of
references between projects, which is described in
`../lang-doc/project-files.md`.

## The procedures the compiler calls

After binding, the compiler finds 13 procedures in domain 1 by module and
procedure name (`ManagedSupport.RolePlan`):

| Module | Procedure | Used for |
|---|---|---|
| `Text` | `Concat` | Joining strings |
| `Text` | `CompareBinary` | Comparing strings |
| `Text` | `FromInteger` | Whole number to text |
| `Text` | `FromBoolean` | `Boolean` to text |
| `Text` | `ToInteger` | Text to whole number |
| `Text` | `ToBoolean` | Text to `Boolean` |
| `Text` | `FromUtf8` | A `String` from UTF-8 bytes |
| `Text` | `ShownFloating` | `Single` or `Double` to text |
| `Text` | `ToFloating` | Text to `Single` or `Double` |
| `ManagedMemory` | `Collect` | The collector |
| `BinaryFloatPower` | `Evaluate` | The operator `^` |
| `MonitorSupport` | `Enter` | Taking an object lock |
| `TextPublication` | `Publish` | The checked `Text.Publish` |

- For each procedure the compiler checks the exact parameter types, how each
  parameter is passed, the result type, and that the procedure has a body.
- It stores the symbol numbers it found in the plan of the compilation
  request. Generated calls use those numbers. They never look for a user's
  procedure by name.
- The numbers travel with the plan to every worker that emits code. There is
  no shared global table of them.
- These procedures are ordinary UBE code and are compiled like any other.
  They are not intrinsic. Intrinsic declarations inside them are checked in
  the normal way.
- Number algorithms stay UBE code. The compiler has no intrinsic that only
  passes a call on to an algorithm. An intrinsic is for an operation the
  compiler itself supplies (`../lang-doc/language-spec.md` section 3.3).

The plan changes only after every needed procedure was found. A failure
leaves the earlier plan as it was.

## Roles only support may use

These intrinsic roles are bound only for a declaration in domain 1:

`Managed.BeginCollection`, `Managed.EndCollection`,
`Managed.SealCollection`, `Managed.Reclaim`, `Managed.Workspace`,
`Object.MonitorTryEnter`, `Object.MonitorLeave`, `Text.Commit`.

- A copy of a support module in a project is ordinary code and does not get
  these roles.
- The roles that only read the collector's state, and the checked candidate
  operations, are not restricted.
- `Memory.CollectGarbage`, `SyncLock` and the checked `Text.Publish` stay
  available to every program.

`Text.Publish` is bound to `TextPublication.Publish`. That UBE procedure
reads the candidate of the calling thread through the checked operations,
checks the UTF-8 and the scalar count, and calls `Text.Commit` only when both
are right. Checking Unicode stays UBE code. `TextPrimitives` and the public
`Text` module go the same checked way; they do not declare `Text.Commit`.

## Checking the source files

- Before a support file is parsed, its bytes are compared with the identity
  compiled into the compiler (`ManagedSourceAssets`): the length and two
  order-sensitive Adler sums. Line ends are counted in one fixed form, so a
  checkout with LF and one with CRLF give the same identity.
- The check uses the same bytes in memory that are parsed afterwards. The
  file is not opened a second time between check and use.
- The compiler build verifies that `ManagedSourceAssets.bas` matches the
  list.
- The check finds accidental damage. It does not protect against a compiler
  installation that someone changed on purpose.
- `NativeLowering` checks the source spans of the support modules once more
  before it gives them their roles
  (`ManagedSourceAssets.ValidateProject`).

## Loading and failures

`ProjectLoader.TryAppendSupport` loads the installed project file, which must
be of kind `Library`, into the tables of the project.

- It requires the number of sources compiled into the compiler and the
  identity of every source, in order.
- The general helper `ProjectLoader.TryAppendLibrarySources` loads a library
  without these checks. It gives no support identity.
- A failure while loading or binding publishes no partly joined program. The
  project's own tables keep what they held, and LLVM text and executables
  from earlier compilations stay untouched.
- Every installed source file and fixed binary file counts as an input. An
  output path that names one of them, also through another spelling of the
  path or a hard link, is rejected.
- A diagnostic about a support file names that file. The table of paths has
  an entry for each support module, so reporting such a diagnostic never
  reads outside the table.
- Project and support together use the same checked storage and the same
  limits. Support gets no heap allowance of its own.
- The bootstrap follows the same rules for visibility, checking, numbering
  and paths. It must not put native text algorithms in the place of the UBE
  code.

Diagnostics use code 8 with these reasons:

| Reason | Meaning |
|---:|---|
| 80 | The facts handed to the resolver are inconsistent |
| 81 | A needed support procedure is missing |
| 82 | A support procedure has the wrong signature, has no body, or occurs twice |
| 84 | A support source does not match its compiled identity |
| 85 | A role reserved for support is declared outside support |

## At run time

- The collector entry is installed in the program before any module
  initializer of the user and before any managed allocation can run.
- The collector and the code it needs must work without a module initializer
  that allocates. Not built yet: a check in the compiler that rejects support
  which breaks this rule. Today nothing checks it.
- Support code shares the program's heap, thread state, roots and error
  rules. It is not a separately initialized native library and not a second
  program.
- A call into support keeps managed arguments and results rooted like any
  other call.
- The collector callback runs in the mode that cannot start another
  collection ([managed-memory.md](managed-memory.md)).
- If support modules get private module variables later, those are part of
  the same global roots, layouts and shutdown accounting.

## The public `Text` module

Loading managed support does not make `Text.Length`, `Text.FromUtf8` or
`Text.ToUtf8` visible to a program. A program gets them as an ordinary
library module: through the source list of its project or through the
standard library.

- The public library and the compiler-chosen operations use the same UBE
  source.
- The public `Text` procedures call the storage and publication intrinsics
  directly. They do not call into domain 1.
- A helper module such as `Utf8` or `InvariantNumbers` can therefore be bound
  twice in one program: once in domain 0, because the program includes it,
  and once in domain 1. There is still one source and one heap; both work on
  the same program.
- Removing the second generated copy is an optimization. It is allowed only
  where visibility, initialization and module state make sharing provably
  safe.
- One single instance of a library module across domains would need real
  linking of packages. Recognizing a `Text` procedure by its name is not a
  substitute.

## Where it is built

| Part | Module |
|---|---|
| Fixed paths of the installed files, their protection as inputs | `CompilerAssets`, `CompilationRequest` |
| The lookup domain of a module | `ProjectSyntax` |
| Loading the support project file | `ProjectLoader` |
| Domain-aware lookup of modules, types and `Main` | `DeclarationBinder` |
| Domain-aware lookup in expressions, constants and bounds | `ExpressionBinder` |
| Finding and checking the 13 procedures | `ManagedSupport` |
| Roles reserved for support | `PrimitiveRoles` |
| Source identities | `ManagedSourceAssets` |
| One plan for project and support together | `NativeLowering`, `NativePlanning` |

All are in `../compiler/src/`.

## Records

The current results of the managed-support gates are in
[`tests/managed-text/README.md`](tests/managed-text/README.md) and in
`../bootstrap/tests/project-loading-ube/README.md`.

The runs below were recorded on 2026-11-20, when the list held nine source
files and the plan eight procedures. The evidence is under the system
temporary directory. The script `append-check.ps1` of the first entry is no
longer in the repository.

- `bootstrap/tests/declaration-binding/append-check.ps1 -BootstrapExe <cf7c9be7 seed>`:
  56 O0/O2 append groups, now also checking same-name coexistence across domains,
  same-domain rejection, invalid-domain rejection and corrupted-domain refusal.
  Evidence `ube project append a2f19875-b323-44a2-9be6-2f962a03af42`.
- `bootstrap/tests/project-loading-ube/check.ps1 -BootstrapExe <bafe0549 seed>`:
  15 existing loader cases and all 155 allocation sites/retries at O0/O2;
  six added support cases cover colliding project names, missing manifest/source,
  malformed tail, same-domain duplicate, non-Library refusal, exact retained
  prefixes, aligned paths, recovery, and balanced owners. Changed-byte negative
  control also passes. Evidence `ube project source 59ecddfd-fa09-42bb-8c63-1c1f14a763ad`.
- Loader gate `54eadedd-e949-4248-a7ff-f5c97937c6a5`: the original 15 cases
  and 155 fault/retry sites pass again; nine append cases now include the
  complete reviewed closure, wrong source count and altered source rejection,
  with exact prior-prefix preservation and successful recovery at O0/O2.
- `runtime/tests/managed-text/support-package-check.ps1`: nine exact ordered
  source copies/hashes, refusal of existing destination, missing source and
  escaping entry, plus a changed-byte negative control. Evidence
  `ube support package a63149db-5e98-49c4-95b7-cd04773ec8f5`.
- `runtime/tests/managed-text/support-roles-check.ps1 -BootstrapExe <bafe0549 seed>`:
  14 cases at O0/O2 validate exact bound role IDs despite colliding public names,
  folded spelling, numeric-only empty plans, missing/private/wrong-signature
  declarations, body presence, initialization refusal, failed-plan preservation
  and the authoritative Text/ManagedMemory declarations. A changed expected
  role ID fails the independent oracle. Evidence
  `ube managed support roles cdf6b20c-eec0-4ade-9157-e008eb38fff6`.
- Role gate `844ca9d0-e981-4880-be5e-e3a773425394`: 14 role cases, eight
  syntax-selection cases, and 14 actual UBE source-identity cases at O0/O2.
  Identity cases include all nine sources, changed byte, same-sum permutation,
  LF/CRLF equivalence and invalid identity.
- The expanded rerun `2ce6c4ad-7fe6-4bdb-8cae-757fe5c3dc6a` also passes
  twelve private-project provenance cases at O0/O2: valid complete source spans,
  invalid domain/count/offset/length, missing/reordered closure and numeric-only
  absence. This directly exercises the helper called by NativeLowering.
- Support role gate `e6d4c1d7-9531-444b-adc7-12c16a0ecbdb` reruns the fourteen
  role cases, fourteen source identities and twelve provenance cases at O0/O2,
  adding exact `Memory.Collect` support selection and longer-name refusal
  (ten syntax-selection cases total), plus its changed-role negative control.
- `runtime/tests/managed-text/support-install-check.ps1 -CompilerExe
  <ube managed collection compiler stable/UBE.exe>` passed ten
  installed-path protections and a hard-link alias, optional numeric assets,
  missing and corrupt managed assets, retained IR and executable and exact recovery.
  Evidence `ube support install a93185e9-ea73-460c-ae7f-2b2c61edb499`.
- `runtime/tests/managed-text/managed-roles-check.ps1 -BootstrapExe <bafe0549 seed>`:
  75 O0/O2 cases qualify all 20 managed/text/collection primitive declaration roles, exact
  IDs, renamed declarations, wrong arity/passing/rank/types/role names, unchanged
  failed role maps and an independent changed-ID negative control. Evidence
  `ube managed primitive roles 4f613ad8-e1b2-4782-abd9-a3b236f68874`.
  These tests bind declarations; they do not execute the managed primitives.

These gates show that appending, loading, packaging and finding the
procedures work. They do not show that names stay apart during binding (the
expression-binding gates do), that `String` works, or that the compiler
builds itself.
