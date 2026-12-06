# Gate: command line (VB6 build)

Target-Design 5.11 and 5.9. This gate also covers the "root and LLVM" rows
of 9.3, except the lazily bound second DLL, which needs code generation.

Given arguments, the seed is the compiler with `UBE.exe`'s command line. The
gate builds the seed into a temporary folder that is laid out like a clone,
and runs it with:

- every option of 5.11 given validly, alone and all at once;
- invalid options and values: unknown options, wrong levels and dumps,
  numbers 0, negative, too large and not whole, missing values, an option
  given twice;
- project problems: no project, two projects, an empty argument, a file that
  is not `.UBE`, a missing file, a path with non-ASCII letters;
- `/out` naming the running compiler (as written, in other letter case, and
  through a hard link, caught by file identity) or a folder;
- a never-crash regression: `/jobs`, `/timelimit` and `/maxerrors` followed by a
  character from U+8000 up (VB6's `AscW` gives a negative `Integer`, and
  arithmetic on it in 16 bits once raised error 6, so the seed ended with
  "internal compiler error", exit code 3); it must be exit code 2;
- the UBE root found from the compiler's folder and from the current folder;
  given with `/root`; `/root` naming a missing folder or a folder that is not
  a root; and not found, when the compiler is copied where no root is above
  it (the message must name the folders tried);
- LLVM:
  - `/llvm` naming an empty folder, a folder with `clang.exe` only, or a
    missing folder;
  - nothing found by the search, with the environment emptied (the message
    must name the folders tried);
  - found through `PATH`;
  - `llvm\bin` under the root coming first in the search;
  - `/dump` needing no LLVM.
- fake `clang.exe` programs that:
  - report major version 22 (refused, naming both versions);
  - report 23 (accepted);
  - write a vendor's version line;
  - report no version;
  - fail;
  - hang (stopped after 15 seconds, with no process left running);
  - start another process and hang (both must be ended, by the job object).

The version check runs `clang.exe --version` and reads its output, so the
fakes are small .NET console programs compiled by PowerShell's `Add-Type`. A
`.cmd` file would not be run.

The compiler's passes are not built yet. So a valid command ends with exit
code 2 and "the compiler's passes are not built yet", and an invalid one with
exit code 2 and its own message. Every run must end by itself, without a
message box.

Run: `powershell -File compiler\tests\command-line\check.ps1`
