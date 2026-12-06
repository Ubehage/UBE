# UBE Compiler Instructions for Agents

This folder contains the UBE compiler written in UBE. Its design and the order
in which it is built are in `../project-docs/Target-Design.md`; the steps and
the task in hand are in `Roadmap.md` and `Progress.md`.

## Before you write any code

1. Read `Progress.md`, all of it: its rules, its work order and "Working on
   the VB6 machine".
2. Work only on the first open item of its work order.
3. Name the gate that will test your code, and how it runs on the VB6
   machine, before you write the code. If nothing can test it now, do not
   write it: stop and ask.
4. Your work is finished only when that gate has passed on the VB6 machine,
   with the commands and results recorded in `Progress.md`.
5. VB6 runs only on the VB6 machine (`UBE Build W11`), never on the owner's
   PC.

## Golden rules for coding
- **Never duplicate functionality**
  If a needed function already exists in the compiler or standard library, do not write a new identical (or almost-identical) routine.
- **The shared source is valid VB6 within the profile**
  Every module except the hosts is shared with the VB6 bootstrap and keeps to the profile of Target-Design 5.7. Host-specific code goes in a host module (UBE host in `host/`, VB6 host in `../bootstrap/host/`), never behind `#If` in shared source.
- **Multithreaded compiling is a project priority**
  All compiler code must be thread-safe and follow the speed rules for many threads of Target-Design 5.7. Shared source reaches threads only through `HostWork` and never knows how many threads run it; the VB6 host runs it on one thread.
- **Keep the compiler minimal**
  The compiler holds only the core of Target-Design 2.1-2.2. Native datatypes, intrinsics and runtime functionality belong in the standard library in `../std-lib/` (`UBECore.UBE`), when moving them there does not cost runtime performance.
- **Nothing is generated or assembled by a script**
  The compiler is built from `Compiler.UBE` by the compiler, or from `../bootstrap/UBE-Bootstrap.vbp` by VB6 (Target-Design 5.1-5.10).


## Roadmap and progress tracking

`Roadmap.md` contains the overall development plan, milestones, dependencies, and remaining work required to complete the compiler.
`Progress.md` contains the detailed implementation plan and current progress of the task being worked on, and nothing else.
The record of a finished feature lives in its own document in this folder or in the `README.md` of its test folder. `../Hierarchy.md` defines what each planning file holds.

Agents must:
- Keep both files accurate and consistent.
- Update progress as tasks are completed.
- Record newly discovered tasks, dependencies, and blockers.
- Document important implementation decisions.
- Ensure that another agent or a new session can resume interrupted work without having to rediscover previous decisions.
- When a task is completed, move its evidence and decisions from `Progress.md` to the feature's own record, update `Roadmap.md` with a link to it, and leave `Progress.md` holding only the next active task.

The earlier compiler is kept under the Git tag `old-compiler-final`. A routine
from it may be ported where it fits the new design (Target-Design 11.2);
nothing is kept because it existed.
