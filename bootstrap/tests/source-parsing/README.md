# Source parsing gate

This gate tests the lexer and the parser of the VB6 bootstrap
(`bootstrap/src/SourceLexer.bas` and `bootstrap/src/SourceParser.bas`). It
checks the shape of the syntax tree only. It does not test name binding, type
checking, the running of programs or native compilation.

## Running it

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/source-parsing/check.ps1
```

Without arguments the script builds the bootstrap with VB6. `-BootstrapExe`
selects an existing build instead. Each child process runs hidden with a
30-second time limit. The test projects, the build log and the output of every
process stay in the temporary folder `ube source parsing <guid>`, whose path
the script prints.

## The two commands

- `--parse` must print the project line and the module lines in order, then
  `PARSE OK`.
- `--dump-ast` also prints one `NODE` record for each syntax node. The fields
  are separated by `|`, in this order: node number, kind, text, module index,
  line, column, first child, next sibling, parent, type, modifiers, offset and
  length. Offsets and lengths count UTF-16 units. In a field, `\\` stands for
  a backslash, `\p` for `|`, `\r` and `\n` for the two line-end characters.

## What it checks

Tree shape:

- `+` groups from the left; `+`, comparisons and `And` have the right
  precedence.
- Call arguments and parameter modes are kept in order.
- The `Then` and `Else` branches belong to the right `If`.
- The span of a literal cuts exactly its text out of the source.
- Every node is reached from the root exactly once.
- Two runs print the same output.
- Bracketed names with `|`, backslashes and doubled `]` are written and read
  back correctly.
- `CallNew` used as an expression and as a statement gives two different
  node kinds; qualified targets and empty parentheses are accepted.
- `While ... Wend` is kept as a loop with its condition before its body.

Accepted input: several modules, typed scalar declarations, `Boolean`
literals, Functions and Subs, calls, `If` on one line and as a block, labels
and `GoTo`, `Exit`, the three accepted `On Error` forms, calls and member
access on `Err`, line continuation, bracketed reserved names, numeric labels,
`Rem` comments, keywords used as member names, `ElseIf`, an `Else` that
belongs to the nearest `If`, all six comparisons, signed hexadecimal and octal
literals with the `Long` suffix, and `Option Explicit On`.

`../failure-flow/SourceOracle.bas` is loaded unchanged. Every procedure named
in `../failure-flow/source-oracles.json` must be in the tree, and the tree must
hold 11 functions. None of them is run. The checked-in project
`bootstrap/examples/multi-module/Demo.UBE` must keep the module order
`Program`, `Arithmetic` and the member-and-call tree of `Arithmetic.Answer()`.

Rejected input: cut-off tokens and invalid characters, wrong syntax, missing
spaces after keywords, reserved words used as declaration names,
`Option Explicit Off`, unsupported constructs (among them `As String`, `Asm`
and wrong `CallNew` forms), `Exit Loop` outside a loop, and an error in the
second module. Each must end with exit code 1, the expected diagnostic code and position, and
no `PARSE OK`. A failed `--dump-ast` must print no `NODE` record. The first
error ends the run; the gate does not test recovery after several errors. A
valid project run afterwards must pass.

`Exit Loop` is part of UBE (`lang-doc/language-spec.md` section 3.12). The
bootstrap accepted it inside a loop until 2026-12-01, when it was removed from
the compiler and the bootstrap. It is to be put back. Today the bootstrap
parser accepts only `Exit Do`, `Exit For` and the exit of the procedure, so it
rejects `Exit Loop` everywhere.

Limits:

| Case | Expected |
|---|---|
| 60 nested pairs of parentheses | accepted |
| 70 nested pairs of parentheses | `E_LIMIT` |
| one module with too many tokens | `E_LIMIT` |
| a string token of 4,097 characters | `E_LIMIT` |
| about 500,000 tokens in ten modules | accepted |
| an eleventh module of the same size | `E_LIMIT` (the project limit is 524,288 tokens) |
| 90,013 nodes in three modules | accepted |
| exactly 131,072 nodes, counting the project root | accepted |
| 131,073 nodes | accepted |
| 180,025 nodes in six modules | accepted |

The node storage of the whole project grows as needed. The limits for one
module stay: 65,536 nodes, 65,536 tokens and a nesting depth of 64.

## Recorded result

The gate passed 46 cases on 2026-11-27 with:

`rtk proxy powershell -NoProfile -File bootstrap/tests/source-parsing/check.ps1 -BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube source parsing 4c2a480f-c671-40b6-9e29-fe22c134c4f7/build/UBE-Bootstrap.exe"`

The seed SHA256 is `05913A847293A4E46045FD7547367B5A5BBEA969EA4E44CE9F7073B4650FC696`.
Evidence: `%TEMP%\ube source parsing f368869e-58e9-48a2-b45d-66b14ab8ab84`.
