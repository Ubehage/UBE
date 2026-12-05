# Conditional expressions: the evaluator gate

`expression-check.ps1` tests `ConditionalExpressions.TryEvaluate` alone. This
is the procedure that works out the value of the expression after `#If` and
`#ElseIf`, and of a `#Const`.

## Run

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/conditional-compilation/expression-check.ps1 -CompilerExe <UBE.exe>
```

`-Clang` gives the path of `clang.exe` (default
`C:\Program Files\LLVM\bin\clang.exe`).

The script copies the current evaluator, the scanner, the constant operations
and the library modules they need into a new temporary folder. It builds a
test program from them and runs it at O0 and O2 (without and with
optimization). At each level a second run has one expected value changed and
must fail at its first assertion. The build logs, exit results, source copies
and the list of cases (`cases.txt`) stay in the evidence folder that the
script prints.

## What it checks

The expected value of each case was written by hand, apart from the evaluator.
The cases cover:

- the order in which operators are applied;
- the full truth tables of `Xor`, `Eqv` and `Imp` on `Boolean` values;
- the type of a whole-number result, including numbers written as `&H…`;
- floating-point values;
- joining and comparing strings;
- the caller's symbols, with `IS_IN_IDE` given as false, then true, then false;
- an operand that is skipped: its value is not worked out, but its names and
  types are still checked;
- arithmetic errors, which must be reported and not crash;
- wrong syntax, and brackets nested too deep.

A refused expression must report the expected category, reason and position
in the source. Every case runs twice: with `Err` clear, and with error 42
already in `Err`. A failed evaluation must leave the caller's result and text
storage unchanged. More probes check wrong bounds given to the procedure,
evaluation after a refusal, and the check of the destination of a text
conversion.

## How `TryEvaluate` is called

- The caller gives the range of expression tokens as zero-based bounds, where
  the end bound is one past the last token.
- It also gives the original source bytes, the symbol names (decoded, with
  ASCII letters folded to one case) and the typed symbol values.
- A `String` symbol refers to the text storage that the caller supplies.
- The evaluator works in private storage. It publishes the result and the
  storage only on success.
- The caller supplies `IS_IN_IDE`. The evaluator looks at no global value and
  no environment variable.

## What it does not check

- Which lines a directive selects, how the compiler request passes symbols
  on, and how the IDE starts a program. Those are the subject of the other
  scripts in this folder (`selection-check.ps1`, `scanner-check.ps1`,
  `project-check.ps1`) and of [`../ide-context`](../ide-context/README.md).
- `Option Compare Text`. Strings are compared byte by byte.

## Record

The gate passed all four runs on 2026-11-27 using
`%TEMP%/ube compiler rebuild 68e264aa-a894-4b53-83cc-6ebf408cd931/generation-2/UBE.exe`.
The source snapshots and the output are in
`%TEMP%/ube conditional expressions 3467539e-a25e-4b59-a5c7-5ade465aacce`.

That run had 56 expression cases. Cases were added later, with the changes to
number kinds and arithmetic; each run prints the present count. This file
records no run of the later cases.
