# UBE Compiler Instructions for Agents

This folder contains the UBE compiler written in UBE.

## Golden rules for coding
- **Never duplicate functionality**
  If a needed function already exists in the compiler or standard library, do not write a new identical (or almost-identical) routine.
- **Multithreaded compiling is a project priority**
  All compiler code must be thread-safe. The VB6 bootstrap may remain sequential.
- **Keep the compiler minimal**
  Move the runtime functions that the compiler itself uses out to the UBECore library in `../std-lib/`.
  Native datatypes, intrinsics and general runtime functionality also belong in UBECore when practical and when moving them does not cost runtime performance.
  `LANGUAGE-SURFACE.md` defines the boundary between the compiler and UBECore.


## Roadmap and progress tracking

`Roadmap.md` contains the overall development plan, milestones, dependencies, and remaining work required to complete the compiler.
`Progress.md` contains the detailed implementation plan and current progress of the task being worked on, and nothing else.
The record of a finished feature lives in its own document in this folder (for example `LOOP-CONTROL.md`) or in the `README.md` of its test folder. `../Hierarchy.md` defines what each planning file holds.

Agents must:
- Keep both files accurate and consistent.
- Update progress as tasks are completed.
- Record newly discovered tasks, dependencies, and blockers.
- Document important implementation decisions.
- Ensure that another agent or a new session can resume interrupted work without having to rediscover previous decisions.
- When a task is completed, move its evidence and decisions from `Progress.md` to the feature's own record, update `Roadmap.md` with a link to it, and leave `Progress.md` holding only the next active task.
