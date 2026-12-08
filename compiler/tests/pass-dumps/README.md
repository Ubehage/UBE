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

`/dump:syntax` (P4, 6.4), the case **syntax**, three files: expressions (`2 ^ -1 ^ 2`, E7;
`1 = 1 = 1`, E12; `a + Not b = c And d`), calls with and without brackets
(`Foo (1), 2`), named, left-out and `ByVal` arguments, `Debug.Print a; b,`; a one-line
`If` with `Else` and a block `If` with `ElseIf` and `Else`; `Select Case` with a value, a
range and `Is >`; `For` loops closed by one `Next j, i`; `Do While`; `With` and `.p = !q`;
a line number and `GoTo`; a class file's head; `Attribute`, `Option Explicit`, `Type`
(a member named `If`, bounds, `String * 5`), `Enum`, `Declare` with `Alias`, `ByVal` and
an `Optional` default, `Event`, `DefInt`, `Implements`, `Dim WithEvents` with bounds,
`Public Const`; `On Error GoTo 0`, `On Error Resume Next`, `Resume Next`, `Open` with
every clause, `Print #` with `Tab` and `Spc`, `Get` with a left-out record, `Line Input`,
`Close`, `Name`, `ReDim Preserve` of a member of an index, `Erase`, `RaiseEvent`, `LSet`.
The expected tree was checked line by line before it was written here.

`/dump:syntax`, the case **additions** (4c, the UBE additions of the grammar): an `Asm`
block and a program's own `Asm x`; `SyncLock` as a block and a lone `SyncLock` (a call);
`CallNew` as a statement and as a value; `Exit Loop`; a `Public Asm Function` with an
`Attribute` line before its assembly; an `Intrinsic Function`; a `Public Native Type`
with `Option Bits 16`, `Option Element`, a private field, a function, `Operator +`,
`Operator &=`, `Convert` with `Exit Convert`, `Operator` with `Exit Operator`, and a
`Literal` block; `Dim l As List Of Long`. Checked line by line before it was written here.

Decisions for 4c where the design is silent (2026-12-07):

- An `Asm` procedure's body is its `Attribute` lines, then one `AsmText` token: the
  scanner, on `Asm Sub` or `Asm Function`, takes every line after the `Attribute` lines
  up to the `End Sub` or `End Function` line as assembly. An `Intrinsic` procedure's body
  is `Attribute` lines only; any other line is `UBE1209`.
- `SyncLock` is a block only when an `End SyncLock` line follows before the procedure
  ends; otherwise it is a call of a program's own `SyncLock` (6.3). `CallNew` followed by a
  word is one `CallNew` node, statement or value, which the binder decides on (6.3);
  followed by anything else it is a name.
- `As … Of` gives every `AsType` node a third child (the element type or `none`), so the
  case **syntax** gained one `none` line per `AsType` (nine), and nothing else.
- A `Native Type` holds options, fields (`Variables` nodes of one variable), procedures,
  `Operator` (its symbol a node of its own, `&=` and `+=` two tokens with no space),
  `Convert` (a `Procedure` of the kind `Convert`), `Literal` blocks and `Attribute` lines.

`/dump:tokens`, the case **directives** (P2, 6.3): `#Const`, `#If`, `#Else` and `#End If`
lines as one `Directive` token each, the left-out line as one `InactiveText` token, and
the open string inside it not reported (exit code 0). Verified with P2 on 2026-12-07,
**9 of 9** (record: [`../scanner-and-if/README.md`](../scanner-and-if/README.md)).

`/dump:symbols`, the case **symbols** (P5, 6.6): a module named by `Attribute VB_Name`
and a class named by its file; variables (`WithEvents` too), a constant, a `Type` with its
members, an `Enum` with its members, a `Declare` and an `Event` with their parameters; a
`Function`'s parameters, locals and labels wherever they stand (`Static` inside an `If`, a
`Const` in an `Else`, a label in a `Do` in a `For`, a line number); `Property Get` and
`Let` of one name; a `Native Type` with a field, a function with a local, an `Operator`, a
`Convert` and a named literal. Each position was counted by hand before it was written
here. Verified with P5 on 2026-12-08 (record:
[`../declarations/README.md`](../declarations/README.md)).

`/dump:bound`, the case **bound** (P7, 6.11): each procedure's tree under it, every name
pointing to its symbol (a field, a constant, an enum member, a label), each implicit
conversion a `Convert` node with its method, each operator with its rule (`Wide64`: worked
out in 64 bits), a negated constant folded, a left-out `Optional` argument as `Missing`,
a `ParamArray`'s arguments converted to `Variant`, the object of a `With` under each of its
members, `Select Case` tests converted to the tested type, and `Len` (a VB6 library name
the library does not have yet) as `NotBuilt`. Each line was checked by hand against
Target-Design 6.11 before it was written here. Verified with P7a on 2026-12-08 (record:
[`../binding/README.md`](../binding/README.md)).

## Decisions for P5 where the design is silent (2026-12-08)

- The file-local name table of 6.5 is made in P5, its first reader: every word token gets
  the number of its name. A line number used as a label, and a module's `VB_Name`, are
  added to it as names.
- A symbol is the record of 6.6 plus the token that names it, for messages and dumps. A
  module is named by its `Attribute VB_Name` line, or else by its file's name.
- The new dump `/dump:symbols` (5.11) shows P5's symbols, each under its owner; P6 will
  add the types to it.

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

## Decisions for P4 where the design is silent (2026-12-07)

- P4 follows `lang-doc/grammar/language.ebnf`. It landed in two steps: the language of VB6
  (4a and 4b of `compiler/Progress.md`) first, because the gates already load the library
  and the compiler's own source; the UBE additions (4c) next.
- The tree is 6.4's: nodes of 20 bytes, children in one `Long` array, made bottom-up; an
  absent optional child is `NoNode` (-1). What each kind's children and flags are is
  written at the kind in `SyntaxTree.bas`. Operators are `OperatorRules.OperatorId`
  values, the one rule table (a unary plus is `OperatorAdd`).
- Expressions by precedence climbing. A `(` after a space at the head of a call statement
  starts its arguments (`Foo (1), 2`); otherwise `a(1)` is one `Index` node. Before
  `ReDim`'s bounds an index stays in the target only when a member follows it.
- A statement that is a word with a statement form only in VB6's forms (`Error`, `Name`,
  `Line Input`, `Width #`, `Print #`, `Write #`, `Input #`) is otherwise an assignment or
  a call, since VB6 lets programs use those words as names (S4). After a method named
  `Print` comes a Print list.
- Faults: only the first of a logical line is reported; a block left open is closed where
  its procedure ends and reported at its opening line; a closing line that belongs to no
  open block is reported and passed over; a line that closes a block is never "end of
  statement expected" (that consumed `End Sub` before, found by this gate). Codes
  `UBE1201`-`UBE1208` in VB6's words. A token the scanner found invalid is not reported
  again.
- Recursion is limited by `HostLimits.MaxNesting`: two expression levels per bracket, one
  block level per block statement; past the limit, "Nesting too deep for the bootstrap
  compiler" for the rest of the line. The dump walks the tree with a stack of its own.
- A build stops after the last dump it asks for, as the usage text says: `/dump:tokens`
  alone does not parse (found by this gate: token cases are not modules).
- New keywords: `Begin`, `Version`, `Class` (the class head), `Local` (`On Local Error`),
  `Of`, `Align` (4c). `&` followed by octal digits is an octal number, as the grammar says.

## Verification

**P4's UBE additions (4c)**, on the VB6 machine `UBE Build W11`, 2026-12-07: the working
tree on `86b1a34` through a temporary index and `git archive`, unpacked on the clean
snapshot, then `powershell -File compiler\tests\run-gates.ps1 -Output
C:\Users\Ubehage\gates5`: all ten PASS, exit 0, 461 s. This gate **8 of 8**; diagnostics
45 of 45 (`UBE1209`); the others as for 4a and 4b below.

**P4 (4a and 4b)**, on the VB6 machine `UBE Build W11`, 2026-12-07: the working tree on
`05faae7` written to a tree object through a temporary index, `git archive` of it
unpacked on the clean snapshot, then `powershell -File compiler\tests\run-gates.ps1
-Output C:\Users\Ubehage\gates4`: all ten PASS, exit 0, 461 s. This gate **7 of 7**;
diagnostics 44 of 44 (the parser's codes and the nesting limit); chain 58 of 58,
command-line 93 of 93 (`/dump:syntax` alone ends with exit code 0), internal-errors 80 of
80 (the phase `parse` added), project-lists-agree 42 of 42, seed-builds 113 of 113,
whole-agrees 22 of 22, operator-rules 128 of 128, soft-float 42 of 42.

The seed parses its own shared source (`compiler\Compiler.UBE`, 17 files, and the
library's 2) with zero diagnostics and stops at the passes not built yet: 195 to 198 ms
for P0-P4 after a first run of 699 ms (`UBE-Bootstrap.exe compiler\Compiler.UBE`, three
runs). Found on the way and fixed: a `ReDim` of a member of an index
(`ReDim Runs(0).Arguments(0 To 0)`, the compiler's own source), the `End Sub` cascade and
the dump stop above, a duplicate of `OperatorRules`' operator names, and the keyword `Of`
clashing with a function's name.

**P1 and P3**, on the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6), 2026-12-07: the
working tree on `85163a0` written to a tree object through a temporary index, `git
archive` of it unpacked on the clean snapshot, then
`powershell -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates3` (every
gate, because `gate-support.ps1` and the VB6 host changed): all ten PASS, exit 0, 449 s.
This gate: **6 of 6 checks passed**, on the first run. The others: chain 58 of 58,
command-line 93 of 93 (`/dump:tokens` alone now ends with exit code 0), diagnostics 42 of
42, internal-errors 70 of 70 (the phases `decode` and `scan` added), project-lists-agree
30 of 30, seed-builds 95 of 95, whole-agrees 22 of 22, operator-rules 128 of 128,
soft-float 42 of 42.
