# Architecture decisions

This file lists the architecture decisions that are in force. Each entry gives
the decision, the reason, and where it is implemented.

The language itself is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md). That document
wins wherever this file disagrees with it.

"Register entry" below means an entry in
[`spec-audit/decision-register.md`](spec-audit/decision-register.md). The
register shows what evidence exists for each decision. Where the owner's own
words are on record, they are quoted here.

**The earlier compiler is removed.** Commit 76066fc (2026-12-06) removed the
earlier compiler, bootstrap, runtime and library code for the rewrite to
[Target-Design.md](Target-Design.md); the Git tag `old-compiler-final` keeps
it. Nothing below is built now. Every "Where", gate and record path below
(`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`,
`compiler/CONCURRENCY.md`, `bootstrap/`, `runtime/`, `std-lib/src/`, `std-lib/LEASE-CONTRACT.md`,
`std-lib/tools/build-runtime.ps1`, `compiler/llvm/`) names a file in that tag
(`git show old-compiler-final:<path>`). Target-Design.md replaces any decision
here that it contradicts: among them how the library is found (5.9), the
runtime as library code written in UBE and `Asm` (sections 2, 4, 8), and
output publication (6.16).

| Decision | Built in the earlier compiler (removed) |
|---|---|
| [Automatic standard-library discovery](#automatic-standard-library-discovery) | Partly |
| [Runtime primitive authority](#runtime-primitive-authority) | Partly |
| [Concurrent output ownership](#concurrent-output-ownership) | Partly |
| [Source libraries are compiled into the program](#source-libraries-are-compiled-into-the-program) | For the standard library only |
| [`Static` variables](#static-variables) | Not built |
| [Integer division with `Currency` and `Decimal`](#integer-division-with-currency-and-decimal) | Not built |
| [The `LongLong` literal suffix](#the-longlong-literal-suffix) | Built |
| [Runtime ownership](#runtime-ownership) | Not started |

## Automatic standard-library discovery

**Decision.** A project lists only its own source files. The compiler knows
where the standard library is. It finds the library declarations that a program
needs, and what those declarations depend on, by itself.

- `compiler/Compiler.UBE` is the one exception. It keeps explicit `Source`
  entries for the standard library, so that the bootstrap can build it.
- Standard-library names are ordinary declarations. The normal rules for
  package visibility and for ambiguous names apply to them.
- Discovery does not give a project the authority of the runtime-support
  domain (see [Runtime primitive authority](#runtime-primitive-authority)).
- Modules that are specific to one target follow the target of the compilation,
  not the machine the compiler runs on.
- The installed source manifest and the source files are the authority. After
  editing a library source file, nothing else has to be updated. No stored
  index is required. If a cache is added later, it must be optional, and the
  compiler must rebuild it when it is missing, out of date or damaged.
- Library code that a program does not use must not become part of the program
  only because it exists in the library location.

**Reason.** A user should not have to keep a list of standard-library files in
every project. Register entry B15 (2026-11-28).

**Where.** `--stdlib <manifest>` selects a library catalog for one compilation
request. The default is `library/UBECore.UBE` beside the running compiler; see
`old-compiler-final:std-lib/README.md`. `old-compiler-final:compiler/src/ProjectLoader.bas`
loads the library declarations. The gate is
`old-compiler-final:compiler/tests/standard-library/check.ps1`.

**Checked by the gate.** An ordinary project with no library `Source` entry;
qualified and unqualified library names; a project declaration winning over a
library one; private library members refused; an edited library source taking
effect; the diagnostics for an ambiguous name, a wrong library name and a
missing catalog; unused library code not emitted; library files protected from
being overwritten as output. The recorded run is in `old-compiler-final:compiler/RECORDS.md`,
section "Finding the standard library automatically".

**Not finished.** `old-compiler-final:compiler/Roadmap.md` lists this item as in progress. Open,
as `old-compiler-final:compiler/RECORDS.md` names it:

- requests through the compilation interface at the same time with different
  catalogs;
- nominal types and classes from the library;
- `Friend` visibility;
- a project that itself lists a source of the catalog. The two declarations
  are in separate domains today; which identity they share is not decided.

## Runtime primitive authority

**Decision.** The owner, 2026-11-28: UBE should be "as low-level and versatile
as possible, but avoid obvious security issues."

How this is applied:

- Low-level byte-buffer operations, calls to native code and custom algorithms
  stay available to ordinary source.
- Ordinary source must not be able to create an invalid `String` or to get
  around the safety of live objects.
- There is no "unsafe" source mode.
- An `Intrinsic` role is restricted only when its safety rule cannot be checked
  at its public boundary. A checked operation that keeps a useful low-level API
  is preferred to forcing callers through one high-level algorithm.

The rules for intrinsic roles:

1. A role that ordinary project source may use must keep the managed-memory and
   value rules for every argument it accepts. An invalid argument gives the
   documented controlled result. The checked array and buffer operations stay
   available.
2. A role that trusts its caller is "support-only", unless a checked boundary
   can enforce its rule. Such roles trust the caller to keep the collector
   phase and root rules, or to publish only valid values. The roles to review
   are at least: the `Managed.*` snapshot, mark, seal, reclaim and workspace
   operations; the operations that build and publish `Text` candidates; and
   the `Object` monitor operations that need a separately held precise root.
   For each role, record the safety checks it enforces, or the exact reason why
   ordinary access cannot be safe. A name prefix decides nothing.
3. A support-only declaration needs the validated support provenance as well as
   its complete signature. Provenance means that the source file is one of the
   reviewed support files, checked by its exact identity. Renaming, copying,
   requalifying or importing the declaration from an ordinary project does not
   give this authority. Making a wrapper `Private` is not enough, because the
   role could be declared again elsewhere.
4. Text creation and collection stay callable through the ordinary checked UBE
   APIs. A custom text algorithm may work on any bytes and then use a checked
   boundary to make a valid `String`. The Unicode algorithms stay in UBE; they
   are not moved into native code. If a UBECore wrapper that is packaged as
   source needs a support-only role, a narrow validated operation is offered
   through the support integration. The public `Text` API must not break.
5. A maintainer of the compiler can rebuild the reviewed support files and
   their identities. That is an explicit installation of compiler support. A
   project's source or path never gives it.

This decision does not make `Declare` calls or assembly safe.

**Reason.** A review probe showed project source building a `String` that
contained byte 255 through the public `TextPrimitives` module, and publishing
it, at optimization levels 0 and 2.

**Where.** `old-compiler-final:compiler/src/PrimitiveRoles.bas` checks role metadata, signatures
and support provenance. `old-compiler-final:runtime/support-linkage.md`
defines the private support lookup domain.
`old-compiler-final:std-lib/src/portable/TextPublication.bas` is the checked publication boundary.
The gate is `old-compiler-final:compiler/tests/primitive-authority/check.ps1`.

**Checked by the gate.** The public library builds and works; invalid bytes are
not published and the destination keeps its value; a restricted role declared
again with its exact signature, under another name, or in a copied support
module is refused before any output is published; a changed installed support
file is refused; user-written byte and text construction still works. What the
gate checks is listed in `old-compiler-final:compiler/tests/primitive-authority/README.md`. The
recorded run (52 assertions) is in `old-compiler-final:compiler/RECORDS.md`, section "Checked
publication and collection under allocation pressure".

**Not finished.** The gate was made stronger after its recorded run, and that
form has not been run (`old-compiler-final:compiler/RECORDS.md`). The final integration gates
are open. `old-compiler-final:compiler/Roadmap.md` lists the runtime value and collector rules
as paused work.

These tests check that a restricted role is refused. They do not need to
corrupt the memory of a process on purpose.

## Concurrent output ownership

**Decision.** Two builds must not write the same output file at the same time.
The second build is refused.

- A request takes exclusive ownership of its output destination before it does
  any work that can later publish to it.
- Another request for the same destination gets a distinct, controlled
  "output conflict" result. The existing output file is kept.
- Ownership is held until a successful commit, or until the cleanup of a failed
  request is complete. A cancellation does not release ownership while workers
  or the backend can still touch the candidate file. Every completed cleanup
  path releases it.
- The destination is identified by its physical identity: the real parent
  directory plus the file name, compared by the rules of the target file
  system, with the existing alias checks. For an output that already exists,
  the file identity is checked too, so that another name for the same file
  cannot get around the rule.
- The reservation uses native resources that the process owns. It does not use
  a timestamp file, a background service, a registry setting or a network
  service. A process that ends abruptly must not leave a reservation behind.
- The rule covers UBE build processes that cooperate. It cannot stop another
  program from writing the file. The checks made immediately before
  publication stay in place.
- A refused request is not queued and not retried. An IDE that wants to build
  the newest edit cancels the earlier build, waits for it to finish, and then
  sends the new request.

**Reason.** "Last finisher wins" lets an old build replace a newer one.
Register entry B13 (2026-11-28).

**Where.** `old-compiler-final:compiler/CONCURRENCY.md`, section
"Same-output ownership". Named leases:
`old-compiler-final:std-lib/LEASE-CONTRACT.md`. Message for
code 19: `old-compiler-final:compiler/src/CompilerMessages.bas`. Gates:
`old-compiler-final:bootstrap/tests/output-publication/`.

**Not finished.** The gate with several requests at the same time has not been
run on the finished whole. Cases to check:

- hold a first request before its commit and send a second one for the same
  path: conflict, and the earlier output is unchanged;
- the same with normalized-path aliases, directory links and aliases of an
  existing file;
- reversed delays, to show that scheduling does not change who owns the output;
- independent outputs, cancellation, backend failure, failed cleanup and retry,
  process exit, and a new successful request after release.

That the published file is always complete is a separate check.

## Source libraries are compiled into the program

**Decision.** The owner, 2026-11-28: "Code from the standard-library (and other
linked source libraries), will be considered a native part of the program. Not
a seperate library."

- A source library that a project references is compiled into the native
  program. It does not become a DLL.
- The program has one memory manager for all of its source. Allocation, precise
  roots and collection use the support of the program. A source package does
  not build a collector of its own.
- Package identity and visibility stay as compile-time boundaries. The module
  state, initialization and cleanup of a package keep their own identities
  inside the program.
- Internal UBE calls keep the managed context that the program owns. A source
  package never gets that context through a process-wide "current program"
  variable. Separate root invocations may keep separate contexts.
- Object identity, `ByRef` and by-value rules work across packages as inside
  one package. Cycles of objects that cross a package boundary are collected.
- A source package inside a program has no unload operation of its own.
- If compiled code is cached later, the cache must not change these rules. A
  consumer must check that cached code fits its support, and rebuild the code
  when it does not.
- Explicit native library outputs and calls to foreign libraries are separate
  capabilities. [`../lang-doc/foreign-abi.md`](../lang-doc/foreign-abi.md)
  describes that boundary.

`../lang-doc/language-spec.md` section 4 states the same for the standard
library: there is no runtime DLL, and library code is compiled into the
program.

**Reason.** If each source library had its own heap, object identity, `ByRef`
aliasing and the collection of cycles across packages would each need a bridge.

**Where.** The standard library is compiled into every program today. Linking
another source library through a project `Reference` has not been verified.

**Still to be checked.** Two source libraries exchange scalars, Unicode text,
custom values, `ByRef` aliases and shared objects. Cycles across the package
boundary are collected. The program needs no DLL for a source `Reference`.
Package lookup and visibility are still enforced. Two separate root contexts
stay isolated.

**Not defined yet: the foreign boundary.** Before anyone may claim a stable
foreign ABI, these must be defined and tested:

| Subject | What is missing | Evidence needed |
|---|---|---|
| Status and result slots | Stable status numbers; exact exported names and calling convention; signatures for copying a diagnostic; rules for initializing and committing outputs; how a failure is mapped | A separately compiled C client checks success, a new failure (also one with `Err.Number` zero), stale handles, and outputs unchanged on failure |
| UTF-8 views and owned output values | Exact pointer, length and buffer-query signatures; capacity units; overlap rules; acquire and release operations; what the caller must do under concurrent change | Empty text, text with embedded NUL, Unicode text, buffers that are too small, lengths that overflow, independent leases |
| `Decimal`, `Date` and typed or custom values | Versioned field encodings and layouts; accessor signatures; schema hashes; permitted direct record offsets and alignment | Byte vectors checked from another language, recursive managed values, independent copies, rejection of a wrong schema |
| Thread transition, callbacks and orderly unload | Context admission and registration; how a callback is kept and released; the unload and drain states, including re-entry and calls that race with shutdown | Bounded tests with several clients: rejection after closure, admitted calls drained, no removed code callable after a successful shutdown |

The benchmark programs and the compiler's self-build gates do not cover these
cases.

## `Static` variables

These are language rules. `../lang-doc/language-spec.md` does not state them,
and this section is their full record. Register entries B10, B11 and B12
(2026-11-28); the owner's words are not on record. The rules were written for
declarations with a value (`Static x As T = value`), which are not part of UBE
(`language-spec.md` section 6). They move to
[`../lang-doc/language-details.md`](../lang-doc/language-details.md), which
has a short note in its "Unsorted" part, when the owner has confirmed or
dropped them. The compiler has no `Static` today.

**Who owns the storage.** A `Static` local in a member of a class belongs to
one object. All calls, also recursive ones, and all threads that use that
object share it. Different objects have different `Static` locals. Destroying
an object and creating it again does not bring the old values back. A `Static`
local in a procedure of a standard module belongs to the program for as long
as it runs. `Static` on a whole procedure makes every ordinary local of that
procedure a `Static` local; it does not change parameters, results or
temporaries, and it does not make a member of a class shared between objects.
This is what VB6 does. A VB6
class test returned the sequence 1,2,1,1: two calls on object A used the same
`Static` local, the first call on object B started at one, and after A was
destroyed and created again it also started at one. Evidence:
`%TEMP%/ube vb6 static ownership 806c4edc-13c1-440b-87f9-f38c56d222ab`, exit
code 1211.

**A failed initialization is tried again.** A failure to allocate memory, or a
failing function or I/O operation in the initializer, can succeed later.

| State | What a use that needs the value does |
|---|---|
| Not started | One thread starts a new attempt. The candidate storage is neutral and precisely rooted. |
| Initializing | Other threads join this attempt and wait for its result. The runtime holds no internal lock while UBE initializer code runs. |
| Ready | Every thread uses the fully published value. Ordinary assignments are allowed. |
| Attempt failed | The statement of every thread in that attempt fails with the error of that attempt. A later, separate use may start a new attempt. |

- Success publishes the complete value, and the waiting threads see it.
- Failure drops the unpublished candidate and does the compiler-owned cleanup.
  The failure of the attempt is recorded separately from `Err.Number`. Every
  thread in the attempt gets the same failure on its own thread, also when the
  error number is zero. A later successful attempt does not remove the failure
  that is owed to the waiters of an earlier attempt.
- A failed use is not retried inside its own statement. The failed statement is
  abandoned as usual. A later statement may start a new attempt.
- Side effects that an attempt already completed are not undone. A retry can
  repeat them.
- Only a successful initialization makes the state Ready, and Ready is
  permanent. Assigning `Nothing` to a Ready object variable does not run the
  initializer again.
- The neutral storage left after a failure is not a usable result.
- Initialization happens when the declaration is reached. A read, a write or a
  `ByRef` use that reaches the storage before it is initialized starts the
  initialization first. A later access that needs a value that is still not
  initialized is a new, separate use.
- The storage that records an attempt, its result and its waiters is reserved
  before the initializer starts and before a waiter is admitted. If that
  storage cannot be had, the access fails in a controlled way; the initializer
  is not started and no half-admitted wait exists.
- The result of a failed attempt stays available until every thread in that
  attempt has received it or has cancelled its wait. A new attempt may start
  before that.
- If the thread that owns an unfinished attempt reaches the same initialization
  again, the result is a controlled "initialization reentry" error. It does
  not wait for itself and does not see partial state.
- The owning object and the managed values of the candidate stay precisely
  rooted during initialization and waiting.
- An initializer that handles an inner failure and completes normally has
  succeeded.
- Cycles of dependencies or locks between threads in user code are not
  detected.

**A waiting thread that is asked to stop.** A thread that waits for another
thread's initializer, and receives a stop request, has its statement fail with
an "initialization wait cancelled" error on its own thread. The initializer and
the other waiters continue. The cancelled thread stops taking part in the
attempt and continues as after any failed statement; it is not ended by force.
Its stop flag stays set. Cancellation and completion compete for one
transition, and only the winner's result is delivered. A stop flag that is
already set refuses entry to a blocking wait; it does not make a Ready value
invalid. Ordinary waits are different: they return `False` on a stop request
(`../lang-doc/language-spec.md` section 3.2).

**Before this is built:** the error numbers must be chosen.

**Cases to check:** two first users share one attempt; after an injected
failure both see that failure, and a later separate use retries exactly once;
an old waiter held while a retry succeeds still gets the old failure; re-entry;
managed roots; complete publication; later values after success; repeated
failures; error number zero; an old `Err` after a success; no rebuilding after
an explicit `Nothing`; ownership per object; prompt cancellation of a wait
while the initializer survives; races between cancellation and completion.

## Integer division with `Currency` and `Decimal`

The language rule is now `../lang-doc/language-spec.md` section 3.11, decided
by the owner on 2026-12-05 ("It should be native 64bit."). It replaces the
earlier register entry B14 (2026-11-28, no owner words), which always gave a
`LongLong`. What VB6 does is measured in
`../compiler/vb6-measurements/EXPRESSIONS.md` (E11). The compiler does not
implement `Currency` or `Decimal` today. The details below remain the
implementation plan where they agree with section 3.11.

**Decision.** For `\` and `Mod`, when either operand is a `Single`, a
`Double`, a `Currency` or a `Decimal`:

- Each operand is rounded to the nearest whole number, with ties to the even
  number. Then it is checked against the range of a signed 64-bit integer and
  converted to `LongLong`. No narrower integer type and no floating type may
  be used on the way, because that could change the conversion or its range.
- The result has the kind VB6 gives it (`Long`) when it fits, otherwise
  `LongLong` (section 3.11). It does not allow a combination of operand types
  that is otherwise forbidden.
- Operands are evaluated once, left to right, and the first failure ends the
  statement. An operand that is not a finite number, or that is out of range,
  fails before the division.
- A divisor that rounds to zero is a division-by-zero error.
- After the conversion, division cuts off toward zero, and a remainder that is
  not zero has the sign of the dividend.
- The smallest `LongLong` divided by -1 is an overflow. The smallest `LongLong`
  `Mod` -1 is zero, and `Err` is left as it was.
- An operation on constants that is known to be invalid is an error when the
  program is built only in a `Const`, an `Optional` default or an `Enum` value,
  as in VB6; elsewhere it fails when it runs, by `language-spec.md` section
  3.4.
- Addition, subtraction, multiplication and `/` with `Currency` and `Decimal`
  are not changed. The scaling of `Currency` and the storage of `Decimal` are
  not changed. No new conversion from or to pointers is added.

**Reason.** One integer domain for these operators. The alternative was a
separate, wider integer domain for `Decimal`, which would need its own table of
mixed operands and results.

**Cases to check:** result types as well as values; ties; the largest and
smallest `LongLong` before and after rounding; `Decimal` 10^20; negative
dividends and divisors; divisors that round to zero; mixed whole and fractional
kinds; the smallest value `Mod` -1 and divided by -1; the same answers at build
time and at run time; the order of errors; an old `Err` after a success; the
destination unchanged after a failure.

## The `LongLong` literal suffix

The rule is in `../lang-doc/language-spec.md` section 3.3: a `LongLong` literal
ends in `&&`, for example `42&&` and `9223372036854775807&&`.

Details of the decision (register entry B8, 2026-11-28):

- `&&` was chosen because it is easy to type on every keyboard.
- `^` is only the exponentiation operator. It is not a literal suffix, and no
  old suffix spelling is kept.
- Inside a string nothing changes: `"&&"` is two ampersands.
- A based spelling such as `&H7FFFFFFFFFFFFFFF&&` is accepted by the scanner as
  before.

**Reason.** `^` could not be both a suffix and an operator. VB6 reads `2^3` as
8, `2^-2` as 0.25 and `3^+2` as 9; with `^` as a suffix UBE could not. Evidence
folders under `%TEMP%`:
`ube operator suffix review 10e65c1f-8213-44b8-bf1e-3b7965172374` and
`ube compact power differential 09823e3d-1a61-42c1-9801-fa81484aa37f`.

**Where.** The compiler's own source uses the suffix (for example
`old-compiler-final:compiler/src/ConstantValues.bas`). The record of the change is in
`old-compiler-final:compiler/RECORDS.md`. The gate for the kinds of numbers is
`old-compiler-final:compiler/tests/number-kinds/`.

## Runtime ownership

**Decision.** The native runtime that every compiled program links is part of
UBECore. It is not a separate component. The bootstrap and the compiler do not
own it. Register entry B16 (2026-11-30).

1. **Move ownership.** The runtime text becomes UBECore source. The
   `ube.target.*` layer goes in the platform folder (`std-lib/src/win-lib/` for
   Windows). The rest goes in the portable part. The text is no longer written
   inside VB6 modules. The bootstrap and the compiler read it from UBECore.
2. **Rewrite in UBE over time.** Each runtime piece moves from LLVM text to
   ordinary UBE when the language can express it. A small part is expected to
   stay below UBE for good, such as program start-up and the first memory
   allocation.

**Where.** Step 1 is done in part (2026-12-05): the runtime text is plain LLVM
in `old-compiler-final:std-lib/src/win-lib/runtime/`, assembled by `old-compiler-final:std-lib/tools/build-runtime.ps1`,
and no longer tied to the seed's copy. Not yet done: splitting the
`ube.target.*` layer from the portable part, and the nine direct calls below.
Step 2 is open. The items are in `old-compiler-final:compiler/Roadmap.md`.

**The runtime as measured on 2026-11-30** (`old-compiler-final:compiler/llvm/windows-runtime.ll`):

- 6,534 lines of hand-written LLVM text: 237 routines and 48 imported Windows
  functions.
- Its source was not UBE. The text was written inside VB6 modules
  (`old-compiler-final:runtime/bootstrap/*.bas`, and the `Native*Runtime.bas` and
  `SourceEmitter.bas` modules in `old-compiler-final:bootstrap/src/`), and a script copied it
  into the `.ll` file. Since 2026-12-05 it is plain LLVM text in UBECore (see
  "Where").
- It already has two layers. 48 routines named `ube.target.*` are thin wrappers
  around operating-system calls (memory, files, paths, directories, processes,
  threads). Of the other 189 routines, 180 reach the operating system only
  through those wrappers.
- Nine routines call the operating system directly, mostly `Sleep` and
  `GetTickCount64`. They must go through the target layer first:
  `ube.ide.session.check`, `ube.lease.acquire.pinned`, `ube.managed.begin`,
  `ube.managed.enter`, `ube.monitor.yield`, `ube.thread.drain`,
  `ube.thread.entry`, `ube.thread.registry.lock` and `ube.thread.wait.core`.

**Order of work.**

- Step 1 starts only when the test gates pass, so that the move can be checked
  against them. The emitted runtime text must stay byte-identical. The
  self-build comparison and the conformance suite must pass.
- For step 2, the wrappers for files, paths, directories and processes need
  only `Declare` and buffer passing. They come first. Threads also need
  `AddressOf`. Managed memory, arrays, text and variants need raw pointer
  access and come last. `old-compiler-final:compiler/Roadmap.md` says which of these language
  features exist.

**Open details.**

- The file format and folder layout of the runtime text inside `std-lib/`.
- Whether `old-compiler-final:runtime/tests/` moves to `std-lib/tests/` in the same change.
- How the bootstrap reads the runtime text when it no longer compiles it in as
  VB6 modules.
