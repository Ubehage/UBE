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
                  [/root <folder>] [/llvm <folder>] [/timings] [/dump:tokens|syntax|bound|lowered]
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
`project-lists-agree`. Run them with `compiler\tests\run-gates.ps1`.
