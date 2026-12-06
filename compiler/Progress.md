# Compiler: the task in hand

This file holds only the task that is being worked on, its plan, its state
and what is needed to resume it. `../Hierarchy.md` says what each planning
file holds. The steps and what is finished are in [Roadmap.md](Roadmap.md).

## The task in hand: the VB6 bootstrap

Started 2026-12-06. First part of step S2 of
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 11.3 ("the VB6 host (all of 5.6 but the chain)"); the chain module is
written too, and its full run belongs to S6. On 2026-12-06 Claude proposed to
tag the last commit, delete the old code from `main`, and start the new
compiler from the VB6 seed; the owner answered: "Please go ahead." and later
confirmed: "I absolutely approved removing all the old code. A pile of poo can
never be turned into a castle." The earlier code was removed in commit
76066fc (tag `old-compiler-final`).

**Done when** VB6 builds the seed from the checked-in `.vbp` with
`VB6.EXE /make` (see `../VB6.md`), the seed is a 32-bit console program that
is large-address-aware, it answers the command line of Target-Design 5.11
with the right exit codes (no compiling yet), and the bootstrap gates that can
exist this early pass through `tests/run-gates.ps1`.

## State

Written; **verification incomplete**: the gates passed once each, but the
gate scripts were changed afterwards and have not been re-run (see Evidence).

What exists:

- **`../bootstrap/`:**
  - `UBE-Bootstrap.vbp`;
  - the host modules `HostEntry`, `HostConsole`, `HostFiles`, `HostProcess`,
    `HostText`, `HostWork`, `Whole.bas` (module `WholeArithmetic`),
    `HostLimits`, `HostClock`, `BootstrapChain`;
  - `README.md` and `bin/README.md`.
- **`src/CompilerCommand.bas`** (shared):
  - the command line of 5.11;
  - the root search and the LLVM search of 5.9, checking that LLVM's major
    version is 23;
  - for a valid command it says the compiler's passes are not built yet and
    exits with code 2.
- **The chain.** The seed with a project is the compiler. With no arguments,
  or only `/root` and `/llvm`, it runs the chain:
  - it finds the root and LLVM and checks that `Compiler.UBE` exists;
  - it runs generations 1 to 3 as child processes, each under a 900-second
    limit;
  - it compares generations 2 and 3 (required), then 1 and 2 (a warning if
    they differ), and only then copies generation 2 to
    `bootstrap\bin\UBE.exe`;
  - it writes `bootstrap.log`.

  Today the chain stops at step 1, because the passes are not built.
- **Project files:** `Compiler.UBE`; `../std-lib/UBECore.UBE` (a `Library`
  with no `Source` line yet, see Gaps).
- **`.gitignore`:** ignores `bootstrap/bin/*` except `README.md`, and
  `*.vbw`.
- **The gate runner** `tests/run-gates.ps1` (restored from the tag and
  adapted), `tests/support/` (the VB6 message-box dismisser,
  `gate-support.ps1`), and six gates.

Decisions taken in this task (also applied to Target-Design):

- The module that holds the type `Whole` is named `WholeArithmetic`. VB6
  refuses a module and a type of the same name: "A module is not a valid
  type", measured with VB6 6.00.9782 `/make`.
- The LLVM search looks at `%ProgramW6432%\LLVM\bin` before
  `%ProgramFiles%\LLVM\bin`, because in the 32-bit seed `%ProgramFiles%`
  names `Program Files (x86)`.
- `clang.exe --version` runs through `HostProcess` with a 15-second limit, so
  a fake `clang.exe` for a test must be an executable, not a `.cmd`.
- Command-line errors exit with code 2 and print `error: <message>`; an
  option error is followed by the usage text.
- `/testfault:<phase>` raises error 5 and `/testfault:<phase>:outofmemory` a
  real error 7. The phases are `optioncheck`, `rootsearch` and `llvmsearch`.
  Errors 7 and 14 are reported as out of memory, 28 as out of stack. The
  production seed refuses `/testfault`.
- Host procedures not listed before in 5.6, kept to host needs:
  - `HostFiles.FolderExists`, `HostFiles.SystemMessage`;
  - `HostProcess.EnvironmentValue`;
  - `HostText.EncodeUtf8`;
  - `HostWork.CurrentPhase`, `HostWork.CurrentItem`;
  - `HostConsole.WaitIfOwnConsole`.

  Byte arrays carry an explicit count, because VB6 has no empty array:
  `ReadAllBytes(Path, Bytes, Count, Message)` and
  `DecodeBytes(Bytes, First, Count, CodePage)`. The UBE host must match.

## Evidence

**Run before the safety changes; re-run pending.** Each gate was run once on
the owner's machine, directly with

```text
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\<gate>\check.ps1
```

not through `run-gates.ps1`. After these runs the gate scripts were changed,
and the changed scripts were only parse-checked, not run:

- every VB6 start is ended in `finally`;
- a VB6 start is refused when VB6 has the same project open;
- the IDE-load check of `seed-builds` became opt-in (`-IdeLoad`) and works on
  a temporary copy.

| Gate | Result | What it checked |
|---|---|---|
| `seed-builds` | 61 of 61 | the project keys of 5.2 and 5.10; that the listed modules exist; ASCII, CRLF and `VB_Name`; `/make` into `bootstrap\bin`; the PE is x86, subsystem 3 and large-address-aware; the project is unchanged after the build; the IDE opened the project without a message (that run opened the real file, which the script no longer does) |
| `project-lists-agree` | 10 of 10 | the `.vbp` and `Compiler.UBE` list the same shared files in order; `UBECore.UBE` is a `Library` named `UBECore` |
| `whole-agrees` | 22 of 22 | 25,219 cases in 318 ms: every operation of `Whole.bas` against PowerShell `[bigint]` and `[long]` |
| `internal-errors` | 27 of 27 | `/testfault` in all three phases: exit code 3, the message, nothing written; a real error 7 reported as out of memory; faults in the chain; the production seed refuses `/testfault` |
| `command-line` | 77 of 77 | every option, valid and invalid; project-file problems; the root search; LLVM missing, found through `PATH` and under the root; fake `clang.exe` programs: versions 22 and 23, a vendor's line, no version, one that fails, one that hangs (stopped after 15 s) |
| `chain` | 49 of 49 | `Compiler.UBE` missing; step 1 failing, with the child's output; the log; no `UBE.exe` written and an earlier one kept; root not found, with the hint of 5.2; `/root` twice; `/llvm` without LLVM |

**The seed.** VB6 `/make` took 652 ms (from the `seed-builds` gate). The seed
is 81,920 bytes and has 79 unique public names.

**Self-build time.** Not measurable yet: there are no passes. It is recorded
from S3 on (Target-Design 11.1).

## Gaps

- **`HostWork.RunWork` and `CompilerWork.DoWork` are missing on purpose.**
  VB6 cannot build a call to a procedure that does not exist, and a stub
  module is not allowed. They arrive with the first parallel job (S2's
  scanning). `CancelRequested`, `PhaseSucceeded` and `Heartbeat` exist.
- **`../std-lib/UBECore.UBE` has no `Source` line.**
  `../lang-doc/project-files.md` requires one, so it becomes a valid project
  with the library's first module (`WholeArithmetic`, `OperatorRules` or
  `SoftFloat`, all S2). No reader of `.UBE` files exists yet, so nothing
  fails today.
- **`HostLimits` holds the design's values** (256 blocks, 512 expression
  levels). The measurement of the seed's stack use per nesting level
  (Target-Design section 12) needs the walks of S2.
- **The IDE save (RB5).** One save from the IDE on the owner's machine (with
  vbAdvance) dropped `VersionCompanyName=""`. Whether a clean VB6 keeps it is
  checked in S1a. Keystroke automation is not allowed on the host.
- **The `UBEnnnn` codes of Target-Design 6.20** do not cover the command
  line yet.
- **A valid build is refused for now.** `CompilerCommand.Run` checks the
  command line and finds the root, the project and LLVM, then refuses every
  valid build with "the compiler's passes are not built yet" and exit code 2.
  That refusal is the one place where the first pass plugs in, and the step
  that adds the first pass removes it. The gates that expect it change in the
  same step: `command-line`, `chain` and `internal-errors` (`$notBuilt` and the
  "passes are not built yet" patterns).
- **Nothing written since the review has been compiled.** After the gate runs
  above, an independent review (2026-12-06) led to changes in the host modules,
  `CompilerCommand.bas` and the gates. Among them:
  - a command-line number followed by a character from U+8000 no longer causes
    an internal error;
  - the chain deletes old generation files before each step;
  - tools inherit only their own handles;
  - `HostFiles.SameFile`;
  - the log is written after an internal error;
  - the out-of-stack test fault;
  - the dismisser acts only on the VB6 the gate started.

  VB6 has not built these yet. The first run on the VM shows whether they
  compile.

## Next: the pending re-run

The owner, 2026-12-06: "Wait for the VB6 machine." A Windows 11 Pro 64-bit
virtual machine with VB6 is being installed. Next:

1. When the VirtualBox machine with a clean Windows and VB6 SP6 is ready (S1a;
   snapshot first, restore after), run all six gates there through
   `compiler\tests\run-gates.ps1`, including `seed-builds -IdeLoad` and the
   IDE-save check of S1a. On the host instead only if the owner allows it.
2. Record the commands and results here, replacing the table above.
3. When they pass, move the evidence to `../bootstrap/README.md` and the gate
   folders' `README.md`, mark the bootstrap part of S2 done in `Roadmap.md`,
   and leave this file to the next task of S2: the library's first modules
   and the front end.
