# Source scanning gates

These gates test the scanner of the UBE-written compiler
(`compiler/src/SourceScanner.bas`) and the UTF-8 helper `Utf8.bas`, built by
the seed. Two smaller scripts test the VB6 bootstrap itself. The interface,
the diagnostic numbers and the limits are in
[`../../SOURCE-SCANNING.md`](../../SOURCE-SCANNING.md).

## Running them

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1 -BootstrapExe <executable>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/utf8-check.ps1 -BootstrapExe <executable>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/allocation-check.ps1 -BootstrapExe <executable>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/syntax-check.ps1 -BootstrapExe <executable>
```

`<executable>` is a seed built by VB6. `check.ps1` and `allocation-check.ps1`
build one themselves when `-BootstrapExe` is left out. `suffix-host-check.ps1`
takes no seed; it builds its own VB6 test program.

| Script | Tests | Evidence folder under `%TEMP%` |
|---|---|---|
| `check.ps1` | the scanner on real files, and `ControlFlowProbe.bas` | `ube source scanning <guid>` |
| `utf8-check.ps1` | `Utf8.TrySequenceWidth` | `ube utf8 widths <guid>` |
| `allocation-check.ps1` | failed allocations inside the scanner | `ube scanner allocation <guid>` |
| `syntax-check.ps1` | the bootstrap's parser and semantic check on the forms the scanner source needs | `ube scanning syntax <guid>` |
| `suffix-host-check.ps1` | token boundaries of the VB6 lexer | `ube seed suffix lexical <guid>` |

## `check.ps1`

The gate compiles the real `compiler/src/SourceScanner.bas` and `Utf8.bas`,
reads real files through `FileBytes`, and compares all seven fields of every
token with token lists written by hand. The expected positions are worked out
from those lists, not by a second scanner. The checked-in file
`bootstrap/examples/multi-module/src/Arithmetic.bas` must be equal to its
hand-written copy before it is scanned. The O0 and O2 programs are built from
the same emitted LLVM text. As a control, one input file is changed from the
word `x` to the symbol `+`; the unchanged expectation must then fail.

Accepted input covers file headers, number forms and suffixes, longest-match
symbols, doubled quotes and brackets, a BOM, Unicode text in strings and
comments, CRLF and LF line ends, line continuations, `Rem` in its valid places
and keywords used as member names. It includes a quoted token of 4,096 bytes,
a comment of one MiB, a name of 128 characters and a source of 65,537 tokens.

Rejected input must give the exact first diagnostic: invalid encodings (also
inside a comment), control characters, cut-off quoted tokens and numbers, a
continuation with no following line, `Asm`, a date literal, names outside
ASCII, tokens and names over their length limits, and the number suffixes
`F`, `R` and `D`.

`ControlFlowProbe.bas` is UBE code that uses every accepted `Do` form, nested
`Exit Do`, subtraction, `Or`, `Not`, and `If` and `Do` conditions that succeed
and that fail. With its normal input it returns 0 at O0 and O2. With the
changed input it returns exactly 23. The rule for a failed condition is in
`../../../lang-doc/language-spec.md`, section 3.4.

## `utf8-check.ps1`

It checks characters at the edges of each encoding length, malformed and
cut-off forms, value ranges, the two widths, that `Err` is left unchanged, and
a control with changed input.

## `allocation-check.ps1`

It makes each of four allocation steps fail in turn. After each failure the
caller's earlier tokens must be unchanged, `Count` must be 0, and a new scan
must succeed. It also checks arrays whose lower bound is not 0, call-depth
failures and that all allocations are released.

## `syntax-check.ps1`

It runs `--dump-bound` of the seed on small modules. It checks folded
constants (`Not`, `And`, `Or`, subtraction, the `&&` suffix), the five `Do`
forms with `Exit Do`, conditions that can fail at run time, and rejections
with their diagnostic code: a loop with two conditions, `Exit Do` outside a
loop, missing `Loop`, `Not` after `+` without parentheses, overflow, mixed
`Boolean` and number operands, `Resume`, the old `^` literal suffix,
declarations without a type, and type characters on declarations and
references.

## `suffix-host-check.ps1`

It builds a small VB6 program from the bootstrap's own lexer source and
checks that `^` is an operator, that the longest number suffix is taken and
that string contents are unchanged. No run of it is recorded here.

## Recorded results

- `check.ps1`: the gate passed 90 groups, including 65,537 tokens, the classic
  number suffixes and the rejection of `F`, `R` and `D`. No evidence folder is
  recorded for this run. An earlier run of 86 groups used the VB6-built
  executable in `ube project loading 4512f340-a4e4-4aaf-98c4-de2e5192b324/build`;
  evidence: `ube source scanning 43e03795-4ad7-4c6f-8fa3-d7090b5fdf3b`.
- `allocation-check.ps1`: passed 42 checks; evidence
  `ube scanner allocation 0c47b7d3-e816-4da9-b988-cd4b42f49150`.
- `utf8-check.ps1`: ran 37 cases at both optimization levels plus its
  negative control.
- `syntax-check.ps1`: passed 13 groups. The script has 33 cases today; no
  newer run is recorded here.
