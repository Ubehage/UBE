# Gate: declarations (VB6 build)

Target-Design 6.6 and 9.3. P5, Collect, finds the names declared twice in one scope where
VB6 does and in VB6's words, for every case of the recorded probe
[`../../vb6-measurements/probes/declarations`](../../vb6-measurements/probes/declarations),
except where `ube-differences.txt` beside the probe states UBE's answer and the reason. It
also compares names with letters outside ASCII as VB6 does in code page 1252.

Run: `powershell -File compiler\tests\declarations\check.ps1` on the VB6 machine (it builds
the seed with VB6). The probe itself is recorded with
`powershell -File compiler\vb6-measurements\probes\declarations\record.ps1`, also on the VB6
machine; it writes `vb6-build.txt`.

## What VB6 does (probe declarations, 101 cases, recorded 2026-12-07)

- **Module level**: a name may be declared once among the procedures (`Sub`, `Function`,
  `Property`, `Declare`), the enum members, and the variables and constants. A second one
  is "Ambiguous name detected: <name>", with the name as written there. VB6 takes them in
  a fixed order and reports the one that comes later in that order: first the procedures,
  then the enum members, then the variables and constants. A `Dim A` before a `Sub A` is
  therefore reported at the `Dim`. `Property Get`, `Let` and `Set` of one name stand
  together, each once. Two enums may have a member of the same name; one enum may not have
  it twice. The names of `Type` and `Enum` blocks clash only with each other, never with a
  variable, procedure or member. The members of one `Type` clash with each other. A
  member twice in one `Type` or one `Enum` is reported at the **first** of the two, with
  the name as the second spells it (`xy` then `XY`: "Ambiguous name detected: XY" at the
  `xy` line; the cases `*-twice-later` show it is the first of the two, not the block's
  first member). A module's own name clashes with nothing.
- **Procedure level**: a parameter, local or constant declared twice is "Duplicate
  declaration in current scope", at the second, wherever the two stand in the procedure (in
  two branches of an `If`, in a loop and after it). The name of a `Function` or a
  `Property Get` counts as declared in it; the name of a `Sub` or a `Property Let` does
  not. The parameters of a `Declare` are not checked. Labels and line numbers clash only
  with each other. A local may have the name of anything at module level.
- **Names outside ASCII** (Target-Design section 12, code page 1252): VB6 takes the upper
  and lower case of each letter from U+00C0 to U+00FE (but U+00D7 and U+00F7), and Š, Œ, Ž,
  Ÿ with š, œ, ž, ÿ, as one name. ß and SS, e and é, µ and M, ª and A are different names.

## Decisions where VB6 cannot be measured (2026-12-07)

- Inside a `Native Type` the members follow the rule of a module: procedures, `Operator`
  and `Convert` first, then fields and named literals. An `Operator` and a `Convert` hold
  their own name in their body, as a `Function` does, since their result is assigned to
  it (Target-Design 3.2).
- Events clash only with events, and their parameters are not checked, like a `Declare`'s.
  VB6 allows events only in class modules, which the probe does not build; this is open
  for a probe with a class module.
- Letters of code pages other than 1252 are compared as written until they are measured.

## Verification

**P5**, on the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6), 2026-12-08:
the working tree on `7b9692c` written to a tree object through a temporary index, `git
archive` of it unpacked on the clean snapshot, then `powershell -File
compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates-p5c` (every gate, because
`gate-support.ps1` changed): all thirteen PASS, exit 0. This gate **101 of 101 cases** (2
of 2 checks); pass-dumps 10 of 10 (the case **symbols**); diagnostics 48 of 48 (`UBE2002`,
`UBE2003`); internal-errors 90 of 90 (the phase `collect`); command-line 94 of 94
(`/dump:symbols`); chain 58 of 58; constant-folding 17 of 17; project-lists-agree 58 of
58; scanner-and-if 2 of 2; seed-builds 137 of 137; whole-agrees 36 of 36; operator-rules
128 of 128; soft-float 42 of 42.

The probe was recorded on the same machine with `record.ps1` (101 cases). Found by the
gate on its first run and fixed: a member twice in one `Type` or `Enum` is reported at the
first of the two (the two cases `*-twice-later` were added to tell this from "the block's
first member"). Found while recording: `gate-support.ps1` read VB6's log as UTF-8, which
lost a name outside ASCII in a message; it now reads the system's ANSI code page, which is
what VB6 writes.

**The seed on its own source** (`UBE-Bootstrap.exe compiler\Compiler.UBE`, 25 files and
the library's 2, no diagnostics, stopping at the passes not built yet): 293 to 298 ms for
P0-P5 after a first run of 558 ms. The seed of `7b9692c` on the same files, built and run
in the same session (P0-P4): 258 to 259 ms. P5 costs about 36 ms. A first version cost
about 65 ms: it went over each name twice, once to fold its case and once to hash it; one
walk now does both. `/dump:symbols` of the compiler gives 3,287 lines, of the library
1,182, both without a diagnostic.
