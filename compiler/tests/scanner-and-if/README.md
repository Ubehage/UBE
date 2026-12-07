# Gate: scanner and #If (VB6 build)

Target-Design 9.3 and 6.3. P2, `#If` and `#Const` (`compiler\src\Directives.bas`), gives
VB6's answer, compared case by case with VB6's own record.

Run: `powershell -File compiler\tests\scanner-and-if\check.ps1` on the VB6 machine (it
builds the seed with VB6).

## What is checked

Every case of the probe `compiler\vb6-measurements\probes\directives` (113 small programs,
`cases.txt`; findings in `compiler\vb6-measurements\CONTROL-AND-SOURCE.md`, "Conditional
compilation"): the seed reads the same module, with the probe's CondComp as the project's
`ConditionalConstants`, and its answer must equal VB6's recorded answer, or UBE's answer
in the probe's `ube-differences.txt`, where each line names the section that makes the
difference. The answer is the first diagnostic (code text and VB6's line number) or what
the program's live lines set. So the gate covers: the value of an undefined name, the
names VB6 supplies, project constants, `#Const` (order, in left-out parts, duplicates,
text), every operator in a condition, E8 and E12 in `#If`, the forms of the directives,
`#` lines that are no directives, and VB6's messages.

The other rows of 9.3's "scanner and #If" are checked elsewhere or later: the scanner's
rules (E8, S2-S7, S11, the new forms) by `pass-dumps`; "the same answer in `#If` and
`Const`" when P6 works out `Const` (gate "constants").

## Decisions for P2 where the design is silent (2026-12-07)

- P2 runs in each file's scan job, right after the scanner: a `#` line's tokens are read
  by the ordinary expression parser (a `ParseState` of the file's tokens) and worked out
  by the constant folder; the file's token list is then rewritten, one `Directive` token
  per directive line and one `InactiveText` token per left-out run of lines, and the
  scanner's faults inside left-out runs are dropped. Scanning a left-out part first costs
  little, and keeps `Asm` blocks and every lexical rule exactly the scanner's. A file
  without a line starting with `#` is not touched.
- A value held as in a `Variant` is a flag on the constant value (`InVariant`); the folder
  gives such an operand `FormInVariant` and its result the flag too. This is how one
  folder gives VB6's answers for both forms in one line (`UNDEF = "0"` and `"5" = 5`).
- An undefined name is the `Integer` 0 (measured; Target-Design 6.3 corrected, it said
  `Empty`). Supplied names, as `Integer`s: `Win16` 0, `Win32` 1 (VB6's values), `Win64`
  1, `TargetX64` 1, `TargetArm64` 0 (Target-Design 4.1, the 64-bit x64 target; VB6 has no
  `Win64`); `IS_IN_IDE` `False`.
- The project key `ConditionalConstants` takes VB6's CondComp form and range
  (`lang-doc/project-files.md`).
- Faults where VB6 reports something else: a block left open is reported at its `#If`
  (as P4 does for blocks), not at the end of the file; a `#` line that is no directive in
  a live part is a syntax error at its own line (P4), and an `#End If` it leaves alone is
  reported too, where VB6 reports only that.
- New codes: `UBE1301`-`UBE1304` (VB6's words), `UBE2001` "Duplicate definition",
  `UBE4001` not built yet, `UBE4002` "Constant expression required", and `UBE4000` plus
  VB6's error number for a value that fails (`UBE4006` Overflow, `UBE4011`, `UBE4013`,
  `UBE4093`, `UBE4094`, `UBE4425`).
- Not built yet, reported as such: a call or member in `#Const` or `#If` (VB6 works out
  `Len`), text compared under `Option Compare Text`.

## Verification

On the VB6 machine `UBE Build W11`, 2026-12-07: the probe recorded with
`powershell -File compiler\vb6-measurements\probes\directives\record.ps1` (113 cases, the
same record on two runs), then the working tree on `e4cc404` written to a tree object
through a temporary index, `git archive` of it unpacked on the clean snapshot, and
`powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\out-gall2`: all
twelve gates PASS, exit 0. This gate **2 of 2**: all 113 cases agree, 91 with VB6's answer
and 22 with a stated difference. The first runs found a fault of `Directives` (a local
variable named `KeywordEnd` hid the keyword, so `#End If` was never read) and of this
script (VB6's line numbers are two, not one, below the file's; a quoting slip in writing
`ConditionalConstants`). The others: chain 58 of 58, command-line 93 of 93,
constant-folding 17 of 17, diagnostics 47 of 47 (the codes of P2 and
`ConditionalConstants`), internal-errors 80 of 80, pass-dumps 9 of 9 (the case
`directives`), project-lists-agree 50 of 50, seed-builds 125 of 125, whole-agrees 36 of
36, operator-rules 128 of 128, soft-float 42 of 42.

The seed reads its own shared source (21 files and the library's 2) with zero
diagnostics: 249 to 250 ms for P0-P4 in three runs (237 to 261 ms for 20 files before
P2).
