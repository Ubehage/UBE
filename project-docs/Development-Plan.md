# UBE development plan

This file holds the rules for how the compiler is built. The phases of the
project and their exit criteria are in [Roadmap.md](Roadmap.md). The design
being built, and the order of the steps, is [Target-Design.md](Target-Design.md).
The decisions about architecture are in
[Architecture-Decisions.md](Architecture-Decisions.md); where they disagree
with Target-Design.md, Target-Design.md applies.

## What is being built

- The final compiler is written in UBE. It produces native 64-bit code through
  LLVM.
- VB6 is used only for the bootstrap: `../bootstrap/UBE-Bootstrap.vbp` and its
  host modules, with which VB6 builds the real compiler's own source into the
  seed (Target-Design.md 5.4-5.6).
- The compiler is a minimal core. Everything else, the runtime support
  included, is UBECore, the standard library in `../std-lib/`
  (Target-Design.md sections 2, 3, 7 and 8).
- Windows is the first target that is tested.
- This plan adds no dependency, no further compiler generation, no GUI
  framework and no second set of language rules.

Earlier implementations were removed in the restart of 2026-11-10 and in
commit 76066fc of 2026-12-06 (kept under the Git tag `old-compiler-final`).
Their test results count for nothing here. Source may be taken back from the
git history only for a stated reason and after review, never wholesale
(Target-Design.md 11.2).

## Rules for the compiler

- The compiler must reject UBE source that is valid but not yet supported, with
  a diagnostic the user can act on.
- Recovery in the parser, bounded input and controlled failure are part of the
  first implementation of a feature. They are not added later.
- Source positions must survive every stage of the compiler, also where debug
  information is not yet emitted.
- A `.UBE` project with several modules is the normal input. The loaded project
  and its source buffers feed the parser and the later stages. A check that
  only loads a project must never claim that procedure bodies were parsed or
  compiled.
- State belongs to one compilation request. There is no global mutable compiler
  state.
- Do not build what is not designed yet. `../lang-doc/language-spec.md`
  section 8 lists the open points of the language, inline assembly among them.
  [Error-Handling.md](Error-Handling.md), section "Not decided", lists the
  open points for errors at event, callback and module boundaries.

## The final compiler is multithreaded

The compiler written in UBE must be multithreaded, and all of its code must be
safe to run on several threads. This holds from the start and does not depend
on the IDE. The VB6 bootstrap may stay sequential.

- The compiler runs independent work at the same time. This includes
  independent work inside one project with several modules, where the
  dependencies allow it. Starting several single-threaded compiler processes
  does not meet the requirement.
- Work that depends on other work waits for its inputs. Running in parallel
  must not change name resolution, the order of initialization or the meaning
  of the program.
- Mutable state belongs to one compilation request or to one piece of work.
  Sharing data that never changes is preferred. Shared mutable caches, symbol
  data, diagnostics, allocation and the publishing of output need a stated
  owner and synchronization.
- All compiler code, and every library or backend interface that a worker
  uses, must be safe under its documented rules for calls from several
  threads. A dependency that is not safe is isolated, or its calls are made
  one at a time.
- Nothing relies on a process-wide "current project", "current procedure" or
  "last error".
- A failure in a worker goes back to the request that owns it. It must not
  touch the diagnostics or the error state of another request.
- Results and diagnostics are the same whatever the scheduling of the workers.
  A mode with one worker gives the baseline to compare with.
- Being safe on several threads and being usefully parallel are two separate
  things to prove.

Threads come after the first self-build: until step S7 of Target-Design.md
11.3 the compiler runs its work on one thread through `HostWork`
(Target-Design.md 5.6, 6.19). S7's exit gates prove this requirement; the
tests of the sequential bootstrap do not.

This requirement is about the compiler. The threading rules for programs
written in UBE are in `../lang-doc/language-spec.md` section 3.2.
