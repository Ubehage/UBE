# Gate: pass dumps (VB6 build)

Target-Design 9.3. The seed's `/dump:*` output of small sources must equal the expected
text exactly. Each pass that gets a dump adds its cases here.

Run: `powershell -File compiler\tests\pass-dumps\check.ps1` on the VB6 machine (it builds
the seed with VB6).

## What is checked

`/dump:tokens` (P1 and P3, 6.3), one case per folder, each a project with its files:

- **basic**: a module's head, a procedure, `(a)Mod(2)` without spaces (E8).
- **comments**: a comment ending in ` _` that takes in the next line (S2), a line
  continuation, `Rem` at the start of a line, after `Then` and after a colon.
- **literals**: `a$`, `&HFF&`, `1D5` (S11), `2.5e-1!`, `.5#`, `7&&`, a name with a letter
  outside ASCII and a suffix (S7); `Put #1, , #1/1/2000#` (a `#` token, then a date);
  `r!Name` and `[Error]`; `x:=1` and `<>`; a string with doubled quotes.
- **asm**: an `Asm` block whose lines become one `AsmText` token, and a program's own
  `Asm` statement without `End Asm` (6.3).
- **encodings**: a UTF-8 file with a mark; a file whose bytes are not UTF-8, read in the
  system's code page; LF line ends.
- **declared**: a file read in the code page the project declares (`CodePage = "1253"`).

## Decisions for P1 and P3 where the design is silent (2026-12-07)

- P1 and P3 landed together, because `/dump:tokens` shows both and P1 alone has nothing a
  gate could see. P2 (`#If`, `#Const`) comes after P4's expression parser and the
  constant folder (6.10), which it uses (6.3); until then every line is live and a `#`
  line is scanned into ordinary tokens.
- The project key `CodePage` names the code page of the files a project lists
  (`lang-doc/project-files.md`). UTF-8 is decoded in shared source, the same on every
  system (the owner, 2026-12-07: Windows parts must be language-wide or built with OS
  independence in mind); other code pages go through `HostText.DecodeBytes`, and
  `HostText.CodePageAvailable` checks the key. A file's bytes are dropped once it is text.
- A name character outside ASCII is any character from U+00C0 but U+00D7 and U+00F7, and
  U+00AA, U+00B5, U+00BA (S7; VB6 was measured only with code page 1252).
- The file-local name table of 6.2 comes with its first reader (P5), so that P3 keeps
  nothing nobody reads.
- A word's `Flags` hold its keyword number plus its type suffix times 1024 (and 16384 for
  a `[name]`); a number's hold its base, whether it has a point or exponent, a `D`
  exponent, and its suffix. The keywords and their numbers are in `Keywords.bas`.
- `/dump:tokens` shows the project's own files (all, when the project is the library);
  each token as `line:column kind text`, operators as `Symbol`, with CR, LF, tab and `\`
  escaped. A build that asks only for the tokens ends with exit code 0 (1 with
  diagnostics); a later dump still ends with exit code 2.
- New diagnostics `UBE1101`-`UBE1104`: an invalid character, a string the line ends
  inside, a name of 256 characters or more ("Identifier too long", VB6's words), anything
  but spaces after a line continuation (S3).

## Verification

On the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6), 2026-12-07: the
working tree on `85163a0` written to a tree object through a temporary index, `git
archive` of it unpacked on the clean snapshot, then
`powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates3` (every
gate, because `gate-support.ps1` and the VB6 host changed): all ten PASS, exit 0, 449 s.
This gate: **6 of 6 checks passed**, on the first run. The others: chain 58 of 58,
command-line 93 of 93 (`/dump:tokens` alone now ends with exit code 0), diagnostics 42 of
42, internal-errors 70 of 70 (the phases `decode` and `scan` added), project-lists-agree
30 of 30, seed-builds 95 of 95, whole-agrees 22 of 22, operator-rules 128 of 128,
soft-float 42 of 42.
