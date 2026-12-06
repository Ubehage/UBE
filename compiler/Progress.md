# Compiler: the task in hand

This file holds only the task that is being worked on, its plan, its state
and what is needed to resume it. `../Hierarchy.md` says what each planning
file holds. The steps and what is finished are in [Roadmap.md](Roadmap.md).

## The task in hand: the rest of step S2

The VB6 bootstrap, the first part of step S2 of
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 11.3, is finished and verified on the VB6 virtual machine (2026-12-06).
Its record, evidence and fixes are in
[`../bootstrap/README.md`](../bootstrap/README.md), "Verification".

Next in S2 (11.3), not started:

1. The library's first modules in `../std-lib/src/portable/`:
   `WholeArithmetic` (the library's `Whole`, Target-Design 5.6), then
   `OperatorRules` and `SoftFloat` (6.9). The first one makes
   `../std-lib/UBECore.UBE` a valid project. `OperatorRules` and `SoftFloat`
   join the `.vbp` and `Compiler.UBE` (5.10).
2. The front end as shared source, P0-P7b (6.2-6.12), with diagnostics (6.20)
   and `/dump`, and `HostWork.RunWork` with `CompilerWork.DoWork` at the
   first parallel job.
3. The S2 gates of 11.3, ending with the seed running its own shared source
   through P0-P7b with zero diagnostics, and the seed's front-end time
   recorded.

S1 (the VB6 comparison suite) runs alongside (11.3).

## Carried over from the bootstrap

- **A valid build is refused for now.** `CompilerCommand.Run` checks the
  command line and finds the root, the project and LLVM, then refuses every
  valid build with "the compiler's passes are not built yet" and exit code 2.
  That refusal is the one place where the first pass plugs in, and the step
  that adds the first pass removes it. The gates that expect it change in the
  same step: `command-line`, `chain` and `internal-errors` (`$notBuilt` and
  the "passes are not built yet" patterns).
- **`HostWork.RunWork` and `CompilerWork.DoWork` are missing on purpose.** VB6
  cannot build a call to a procedure that does not exist, and a stub module is
  not allowed.
- **`../std-lib/UBECore.UBE` has no `Source` line** until the library's first
  module; `../lang-doc/project-files.md` requires one.
- **`HostLimits` holds the design's values** (256 blocks, 512 expression
  levels) until the seed's stack use per nesting level is measured on the
  walks of S2 (Target-Design section 12).
- **The `UBEnnnn` codes of Target-Design 6.20** do not cover the command line
  yet.
- **S1a, still open:** whether saving the project from the IDE on a clean VB6
  keeps `VersionCompanyName=""` (5.2). This needs File > Save in the IDE on
  the VB6 machine.

## Working on the VB6 machine

VB6 runs only on the VirtualBox machine `UBE Build W11` (the owner,
2026-12-06: "Wait for the VB6 machine."; "It is yours, you have full ownership
of it. I will never click in it, I will only watch. Run it hidden when you
can."). It runs Windows 11 Pro 24H2 64-bit, with VB6 at the same path as in
`../VB6.md` and LLVM 23.1.3 in `C:\Program Files\LLVM\bin`. Its snapshot
"Prepared for builds" is the clean starting point.

- Start it with `VBoxManage startvm "UBE Build W11" --type headless`. It logs
  in by itself as `Ubehage`.
- Run commands with `VBoxManage guestcontrol "UBE Build W11" run --username
  Ubehage --password ""`. From Git Bash, set `MSYS_NO_PATHCONV=1` and write
  guest paths in single quotes; the arguments after `--` do not include the
  program's own name.
- Copy the repository in with `git archive --format=zip HEAD` and
  `guestcontrol copyto`, unpack it with `Expand-Archive` to
  `C:\Users\Ubehage\UBE`, and run the gates there.
- When done, shut it down from inside (`shutdown.exe /s /t 0` through
  `guestcontrol`), then restore "Prepared for builds". Never take a snapshot
  while it runs: a live snapshot hung for over 12 minutes on 2026-12-06.
- VB6 there shows a harmless "Data View" automation-error box at every start;
  the gates' dismisser closes it.
- Every VB6 an agent starts is closed again on every path (`/make` only, or
  the gates' `-IdeLoad` check on a copy).
