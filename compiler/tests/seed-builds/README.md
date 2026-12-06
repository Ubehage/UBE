# Gate: seed builds

Target-Design 9.3, 5.2, 5.10. VB6 builds `bootstrap\UBE-Bootstrap.vbp` with
`VB6.EXE /make` into `bootstrap\bin\` (the project's `Path32`).

It checks:

- the project file has the keys of 5.2 and 5.10 (`Path32="bin"`,
  `[VBCompiler] LinkSwitches=/SUBSYSTEM:CONSOLE /LARGEADDRESSAWARE`, native
  code, fast code, every advanced optimisation off) and CRLF line ends;
- every listed module exists relative to the project file, is ASCII with CRLF
  line ends and starts with the `VB_Name` the project gives it;
- `/make` succeeds and leaves the project file unchanged;
- the seed is a 32-bit x86 console program (PE subsystem 3) and
  large-address-aware.

It reports the build time, the seed's size and the count of unique public
names. VB6 refuses a project with about 32,000 of them; it then exits with
code 1 and an empty log (RB9), and the gate says so.

`-IdeLoad` adds a check that the VB6 IDE opens the project without a message
box. It is meant for a virtual machine with a clean VB6, and the default run
leaves it out. It opens a copy of the project in a temporary folder, never the
repository's own file. It refuses to start while any `VB6.EXE` runs, never
types into a window, and ends the VB6 it started on every path.

The gate deletes `bootstrap\bin\UBE-Bootstrap.exe` before the build, so that its checks
see the new one. If the build fails, the seed that was there is gone; build it again
from the IDE or with `/make`.

Every VB6 the gate starts is ended on every path. The gate refuses to start VB6 while
another VB6 has the same project open, found by its command line or by a window titled
with the project's name.

Run: `powershell -File compiler\tests\seed-builds\check.ps1 [-IdeLoad]`
