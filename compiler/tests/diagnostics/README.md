# Gate: diagnostics (VB6 build)

Target-Design 6.20 and 9.3. The seed must report every fault as
`path(line,column): error UBEnnnn: text`, with the right code at the right line and
column, and end with exit code 1; it never crashes, hangs or reports an internal error on
a bad input. The gate compares codes and positions, never the wording.

Run: `powershell -File compiler\tests\diagnostics\check.ps1` on the VB6 machine (it
builds the seed with VB6).

## What is checked

It starts with P0, loading the project (6.2). Each later pass adds its codes here.

- **One project file per code** `UBE1001`-`UBE1016`: the header line missing, wrong or
  after comments; a line that is not `Key = "value"` (no `=`, no closing quote, text
  after the value, no quotes); a key given twice; a name that starts with a digit, holds
  a space or has 129 characters; a wrong `Kind`, `Optimization`, `DebugInformation` and
  `Startup`; a `Library` with `Startup` before and after `Kind`; `Reference` and
  `Resource`; an unknown key; `Name`, `Source` and an `Exe`'s `Startup` missing; a control
  character, a CR without LF, bytes that are not UTF-8; a source path with `*` or a colon
  inside; a form and a text file; one file listed under three spellings; a missing source
  file; a `Library` built without `/dump`; a library project that is not a `Library`, and
  a library that lists a missing file (shown in `std-lib\UBECore.UBE`, the file as
  `std-lib\` and the path written). Several faults in one file come in order of position;
  `/maxerrors 1` shows one and counts the rest. A `CodePage` that is no code page
  (`UBE1005`).
- **P3, the scanner** (`UBE1101`-`UBE1104`), in one source file run with `/dump:tokens`
  (the build stops after the scanner): an invalid character, a string the line ends
  inside, a name of 256 characters (S6), a comment after a line continuation (S3); and a
  name of 255 characters, which is accepted.
- **P4, the parser** (`UBE1201`-`UBE1208`), in one source file: `Next` without `For`, a
  block `If` without `End If` (reported at the `If`, closed at `End Sub`), text after a
  statement, a statement outside a procedure, `Type` inside one, `For` without `To`, an
  expression missing, a line that starts with an operator; each at its line and column,
  and nothing more. And 300 nested brackets: "Nesting too deep for the bootstrap
  compiler" at the 257th, never a crash.
- **Valid projects** load and scan with no diagnostic and stop with exit code 2 at "the
  compiler's passes are not built yet after scanning", naming the count of source files
  read from the project and from the library: the fake root's `Hello.UBE`; a project with
  a byte-order mark, LF lines, keys and words in any case, paths outside its folder, with
  `/`, an absolute path and a file that is also the library's (one module). Since P7 the
  refusal reads "â€¦ not built yet after binding". The compiler's own
  `compiler\Compiler.UBE` is checked with `/dump:symbols` (through P6, exit code 0, no
  diagnostic): binding it needs the UBE host (`../../Progress.md`, work item 5). A `Library` with `/dump:tokens` and the
  library's own `UBECore.UBE` with `/dump:tokens` end with exit code 0 and dump each of
  their own files.
- **Never a crash**: 150 project files cut short, with random bytes changed, or with a
  piece repeated (seed 20261207) each end with diagnostics (exit 1) or a load (exit 2).

## Decisions for P0 where the design is silent (2026-12-07)

- Project-file faults are diagnostics `UBE1001`-`UBE1016` in the text range of 6.20,
  numbered after the earlier loader's codes where they exist
  (`lang-doc/project-files.md`, "What is refused"); they end the build with exit code 1.
  A project file that cannot be read at all ends it with exit code 2.
- An absolute `Source` path is accepted, as in a VB6 project.
- A file listed by the project and by the library is one module (5.10); listed twice by
  one project file it is `UBE1013`. Files are compared by full path, without regard to
  ASCII case.
- A `Library` project is accepted with a `/dump` option (work item 4 checks
  `UBECore.UBE` with the front end), otherwise refused with `UBE1016`.
- A library file is shown as `std-lib\` and its path as written in `UBECore.UBE`.
- Diagnostics go to the error stream, sorted by file (project files, then modules in
  build order) and by position, at most `/maxerrors` errors and then a count of the rest.

## Verification

Latest, with P2 (2026-12-07, the run recorded in
[`../scanner-and-if/README.md`](../scanner-and-if/README.md)): **47 of 47 checks
passed**. New: one source with each fault of `#If` and `#Const` at its position
(`UBE1301`-`UBE1304`, `UBE2001`, `UBE4001`, `UBE4002` and values failing with errors 6,
11, 13, 93, 94 and 425, as `UBE4006` and so on), and a `ConditionalConstants` value beyond
-32768 to 32767 (`UBE1005`).

Before, with P1 and P3 (2026-12-07, the run recorded in
[`../pass-dumps/README.md`](../pass-dumps/README.md)): **42 of 42 checks passed**, the
new ones being the `CodePage` value, the four scanner codes and the 255-character name.

P0 alone: on the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6), 2026-12-07: the
working tree on `921ecf0` written to a tree object through a temporary index, `git
archive` of it unpacked on the clean snapshot, then
`powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates2` (every
gate, because `compiler\tests\support\gate-support.ps1` changed): all nine PASS, exit 0,
463 s. This gate: **39 of 39 checks passed** in 18 s (28 code cases, 4 library and
`/maxerrors` checks, 6 valid projects including the compiler's own `Compiler.UBE` with 7
project and 2 library files, and 150 cut and corrupted project files). The other gates,
changed for P0 (their fake root now holds real sources; `internal-errors` covers the new
phase `load`): chain 58 of 58, command-line 93 of 93, internal-errors 50 of 50,
project-lists-agree 22 of 22, seed-builds 83 of 83; unchanged and passing: whole-agrees
22 of 22, operator-rules 128 of 128, soft-float 42 of 42.

Found by this gate before the run above (the gate's own faults, fixed): a check helper
returned its run together with its output lines, and an empty list of diagnostics came
back as nothing under PowerShell's strict mode.
