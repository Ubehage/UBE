# Gate: project lists agree

Target-Design 5.10 and 9.3. `bootstrap\UBE-Bootstrap.vbp` and
`compiler\Compiler.UBE` must list the same shared compiler source files in
the same order. Files are compared by their resolved full paths.

These are left out of the comparison:

- the VB6 host (`bootstrap\host\`), which only the `.vbp` lists;
- the UBE host (`compiler\host\`), which only `Compiler.UBE` lists;
- the library's files, which the `.vbp` lists and `Compiler.UBE` gets with
  the standard library;
- the `.vbp`'s IDE-only keys.

It also checks that neither project file lists the other host, and that
`std-lib\UBECore.UBE` is a `Library` project named `UBECore`. That file is
what the root search looks for (5.9).

It does not start VB6.

Run: `powershell -File compiler\tests\project-lists-agree\check.ps1`
