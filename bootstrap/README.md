# The UBE bootstrap

UBE's compiler is written in UBE, and its source is also valid VB6. This
folder lets VB6 build that source the first time, on a machine that has no
UBE compiler yet. Nothing here is a second compiler: it is a VB6 project file
and the small *host* modules that give the compiler's shared source its
files, processes, console and 64-bit numbers under VB6. The design is
`project-docs/Target-Design.md`, sections 5.1 to 5.11.

## What you need

- VB6 with Service Pack 6.
- LLVM 23 for Windows x64, by default in `C:\Program Files\LLVM`.
- Nothing else: no script, no Windows SDK, no C runtime.

## The steps

1. Clone the repository.
2. Open `bootstrap\UBE-Bootstrap.vbp` in VB6.
3. Choose **File > Make UBE-Bootstrap.exe...** and pick the folder
   `bootstrap\bin\` of the clone. (The dialog suggests the folder VB6 used
   last. From a command prompt, `VB6.EXE /make bootstrap\UBE-Bootstrap.vbp`
   writes to `bootstrap\bin\` by itself.) Do not save the project when VB6
   asks.
4. Run `bootstrap\bin\UBE-Bootstrap.exe`, by double-click or from a command
   prompt with no arguments.

The program built in step 3 is the *seed*. Step 4 opens a console and builds
the compiler three times: the seed builds generation 1, generation 1 builds
generation 2, generation 2 builds generation 3. Generations 2 and 3 must be
identical, byte for byte; then generation 2 is copied to
`bootstrap\bin\UBE.exe`, the compiler to use. Everything the run does is in
`bootstrap\bin\bootstrap.log`. On a failure the seed says what failed, where
the log is and what to do, and ends with a non-zero exit code;
`bootstrap\bin\UBE.exe` is then not written.

If the seed is saved elsewhere, put it in `bootstrap\bin\` of the clone or
run it with `/root <clone folder>`. `/llvm <folder>` names LLVM's `bin`
folder when it is not found by itself.

**State.** The compiler's passes are not built yet. Today the seed checks
its command line, finds the UBE root and LLVM, and then reports that the
passes are not built; the chain stops at step 1 with that message.

## Using the seed as the compiler

Given arguments, the seed is the compiler itself, with the command line of
`UBE.exe` (Target-Design 5.11):

```text
UBE-Bootstrap.exe <project.UBE> [/out <file>] [/opt:0|/opt:2|/opt:s] [/jobs <n>]
                  [/root <folder>] [/llvm <folder>] [/timings] [/dump:tokens|syntax|symbols|bound|lowered]
                  [/nocache] [/timelimit <s>] [/maxerrors <n>]
```

Exit codes: 0 built; 1 the program has errors; 2 the build could not run; 3
internal compiler error.

## What is here

| File | What it holds |
|---|---|
| `UBE-Bootstrap.vbp` | the VB6 project: the host below and the compiler's shared source from `compiler\src\` |
| `host\HostEntry.bas` | `Sub Main`: reads the command line, runs the chain or the compiler, turns any VB6 error into "internal compiler error" with exit code 3 |
| `host\HostConsole.bas` | standard output and error |
| `host\HostFiles.bas` | reading, writing, replacing and deleting files; folders; full paths |
| `host\HostProcess.bas` | running tools and generations with a time limit |
| `host\HostText.bas` | code pages, UTF-8, regional settings |
| `host\HostWork.bas` | phases and work items, on one thread |
| `host\Whole.bas` | exact 64-bit whole numbers on VB6's `Decimal` |
| `host\HostLimits.bas` | how deep the compiler's recursive walks may go in the seed |
| `host\HostClock.bas` | milliseconds |
| `host\BootstrapChain.bas` | the three generations, the checks and the log |
| `bin\` | where the seed, the generations and the log go |

The tests of the bootstrap are gates under `compiler\tests\`: `seed-builds`,
`whole-agrees`, `internal-errors`, `command-line`, `chain` and
`project-lists-agree`. The library's gate `std-lib\tests\operator-rules`
tests `OperatorRules`, which the `.vbp` lists, so VB6 compiles and checks it
with the seed. Run them with `compiler\tests\run-gates.ps1`.

## Verification

On 2026-12-06 the bootstrap was verified on a clean machine: the VirtualBox
virtual machine `UBE Build W11`, with Windows 11 Pro 24H2 64-bit, VB6 SP6
(6.00.9782) without add-ins, and LLVM 23.1.3. The repository at commit
`179644f` was used, with the three fixes below. In the machine, from the
copy's root:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\run-gates.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\seed-builds\check.ps1 -IdeLoad
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\<gate>\check.ps1
```

`run-gates.ps1` passed all six gates in 63 s (exit code 0). Run one by one:

| Gate | Checks passed | What it checks |
|---|---|---|
| `seed-builds` | 59 of 59; 61 of 61 with `-IdeLoad` | the project keys of Target-Design 5.2 and 5.10; that every module listed exists and is ASCII with CRLF; VB6 `/make` builds `bin\UBE-Bootstrap.exe` (about 0.7 s, 90,112 bytes, 82 unique public names), an x86 console program (subsystem 3) that is large-address-aware, so a clean VB6 honours `[VBCompiler]`; the project file is unchanged after the build; with `-IdeLoad`, the VB6 IDE opens a copy of the project with no message box |
| `project-lists-agree` | 10 of 10 | the `.vbp` and `compiler\Compiler.UBE` list the same shared files in the same order; `std-lib\UBECore.UBE` is a `Library` named `UBECore` |
| `whole-agrees` | 22 of 22 | 25,219 cases: every operation of `Whole.bas` against PowerShell's exact `[bigint]` and `[long]`, including every overflow returning `False` with the result unchanged |
| `internal-errors` | 40 of 40 | `/testfault` in every phase: exit code 3, the message, nothing written; a real error 7 reported as out of memory; a real stack overflow reported as out of stack (error 28: the VB6-built seed catches it); faults during the chain write the log and name it; the seed built without the test option refuses `/testfault` |
| `command-line` | 93 of 93 | every option of 5.11, valid and invalid; numbers followed by characters from U+4E00, U+8000, U+802F and U+FFFD give exit code 2, not an internal error; project-file problems; `/out` naming the running compiler, also in other letter case and through a hard link; the root search; LLVM missing, through `PATH`, under the root; fake `clang.exe` programs of versions 22 and 23, a vendor's line, no version, one that fails, one that hangs, and one whose child hangs (both stopped after 15 s) |
| `chain` | 58 of 58 | `Compiler.UBE` missing; step 1 failing, with the child's output; stale generation files removed before a step, and a held one stopping the chain before it starts; the log; no `UBE.exe` written and an earlier one kept; root not found, with the hint; `/root` twice; `/llvm` without LLVM |

The first runs in the machine found three faults, which were fixed before the
runs above:

- **VB6 refused a parameter named `Attribute`**, a VB6 keyword, in
  `HostProcess`'s declaration of `UpdateProcThreadAttribute` ("Expected:
  identifier"). It is now `AttributeKind`.
- **VB6 turned a call in tail position into a loop.** `RecurseWithoutEnd`
  overflowed its counter with error 6 instead of running out of stack. The
  depth is now stored after the call returns.
- **The IDE in the machine shows a box at every start**: "Data View",
  "Automation error / Application-defined or object-defined error". The owner,
  2026-12-06: "It does not affect VB6." The message-box dismisser now closes
  that exact box, and the IDE check ignores it.

Not checked yet: whether saving the project from the IDE on a clean VB6
keeps `VersionCompanyName=""` (Target-Design 5.2; it is part of S1a).
