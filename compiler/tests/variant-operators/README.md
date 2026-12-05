# Operators on a Variant

Every operator of the language works on a `Variant`, as in Visual Basic 6
(`lang-doc/language-spec.md`, section 2).

## What is accepted

```vb
Dim Total As Variant, Shown As Variant
Total = 5
Total = Total + 1            ' 6, a Long
Total = Total / 4            ' 1.5, a Double
Shown = "abc"
Shown = Shown & Total        ' "abc1,5" where the decimal sign is a comma
If Total > 1 And Shown <> "" Then Total = -Total
Do While Total < 8
    Total = Total + 1
Loop
```

- `+`, `-`, `*`, `/`, `\`, `Mod`, `^`, `&`, the six comparisons, `And`, `Or`,
  `Xor`, `Eqv`, `Imp`, and the minus sign, the plus sign and `Not` before a
  value.
- A `Variant` on both sides, or on one side with a value of a declared type
  on the other.
- The result is a `Variant`. It can be used wherever a value stands: given
  to a variable of a declared type, as a condition, as a bound of `For`, in
  `Select Case`, as an argument.

## Behaviour, checked against VB6

`Operators.bas` applies every operator to every pair of fourteen values
held in a `Variant` (nothing, `True`, a `Byte`, two `Integer`s, a `Long`, a
`Single`, a `Double`, three texts, two zeros and Null) and writes the kind
and the value of each result, or the number of the error: 3766 answers.
The same file was built by VB6 on 2026-12-04 (`vb6-probe.ps1`; the answers
are in `vb6-results.txt`), and the gate requires the compiler's program to
write the same answers, but for the one difference below. VB6 gave the same
answers as native code and as p-code. `Empty` and `Null` as values are in
[../variant-values/README.md](../variant-values/README.md).

| Question | VB6 and UBE |
|---|---|
| `+`, `-`, `*` | The kind of the wider value. A `Single` beside a `Long` works as a `Double`. A text is read as a `Double`; error 13 when it is not a number. |
| A `Long` result that does not fit a `Long` | A `Double`, not error 6. |
| `+` on two texts, or a text and a `Variant` that holds nothing | The texts joined. |
| `/` | A `Double`; a `Single` when one side is a `Single` and the other is no wider than an `Integer`. |
| `/` by zero | Error 6, not 11. |
| `\`, `Mod` | Both values are made whole numbers first (0.25 is 0). By zero: error 11. |
| `^` | A `Double`. |
| `&` | A text; a `Variant` that holds nothing is the empty text. |
| A comparison | A `Boolean`, never an error. Two texts are compared as texts. A number is below every text: the text is not read as a number. A `Variant` that holds nothing is 0 beside a number and the empty text beside a text. |
| A `Boolean` compared with a `Byte` | `True` is 255 there. |
| `And`, `Or`, `Xor`, `Eqv`, `Imp` | Two `Boolean`s give a `Boolean`, two `Byte`s a `Byte`, two narrow kinds an `Integer`, everything else a `Long`; a value with a fraction and a text are made a `Long` first. |
| `Not` | Keeps a `Boolean`, a `Byte`, an `Integer` and a `Long`; an `Integer` for a `Variant` that holds nothing; a `Long` for a value with a fraction and a text. |
| The minus sign | Keeps a `Single` and a `Double`; a text is read as a `Double`. |
| The plus sign | Leaves the value as it is. |
| Null beside `+`, `-`, `*`, `/`, `\`, `Mod`, `^`, a comparison, `Xor`, `Eqv`, and after the minus sign or `Not` | Null, also when dividing by zero. A text that is not a number beside it is still error 13, except with `+`. |
| `&` with Null | Null is the empty text; two Nulls give Null. |
| `And` with Null | A zero on the other side gives that zero; everything else Null. |
| `Or` with Null | A value that is not zero on the other side gives that value; a zero gives Null. |
| `Imp` with Null | `A Imp Null` is `Not A` unless that is zero; `Null Imp B` is `B` unless that is zero; otherwise Null. |

## Different from VB6

- `+`, `-`, `*`, `\`, `Mod` and the minus sign work as a `Long` where VB6
  works as a `Byte` or an `Integer` (section 3.11 of
  `lang-doc/language-spec.md`). VB6 gives an `Integer` for `5 + 1` in a
  `Variant` and a `Long` only when the result does not fit; here the result
  is a `Long` at once. The value is the same. The gate changes those kinds
  in VB6's answers before it compares.
- A `LongLong` in a `Variant`, which VB6 does not have: the result of
  arithmetic, of `\`, `Mod`, `Not` and of `And` to `Imp` with a `LongLong`
  is a `LongLong`, and a result that does not fit is error 6. A `LongLong`
  beside a `Single` works as a `Double`.

## Left open

- An object in a `Variant` is error 13: VB6 would read its default
  property. A value of a `Type` in a `Variant` is error 13 too.
- An operator on a `Variant` and an object variable is refused (0/8/86), on
  a `Variant` and an array too (0/8/13), and `Is` between two `Variant`s
  (0/3/17).
- `Currency`, `Date` and `Decimal` are not kinds a `Variant` holds yet.
- Each operator on a `Variant` is a call of the library. The compiler does
  not use what it knows about the other side (`V + 1`).

## How it is built

- `ExpressionBinder.BindVariantOperator` binds an operator with a `Variant`
  on one side: both sides are handed over as a `Variant`, the node keeps
  the `Function` of the library that is called, and its type is `Variant`.
  A program built with a library without that `Function` is refused
  (0/8/95).
- `NativeExpressions.EmitVariantOperator` works out the values in source
  order and calls the `Function` with the number of the operator
  (`ExpressionBinder.VariantOperatorCode`).
- The work is done by ordinary UBE code in the UBECore module
  `VariantOperators` (`std-lib/src/portable/VariantOperators.bas`):
  `Binary` and `Unary`. It reads the kind of each value with
  `VariantPrimitives.GetTag` and uses the operators of the declared types.
  It is built by the seed too, so it stays within what the seed accepts.

## Test

```powershell
powershell -NoProfile -File compiler/tests/variant-operators/check.ps1 -CompilerExe <UBE.exe>
```

It builds `Operators.bas`, unoptimized and optimized, and compares its 3766
answers with VB6's; builds a second program that checks a `Variant` beside
values of declared types in ordinary statements and a `LongLong` in a
`Variant`; and requires four programs to be refused, each with the place of
the message. `-Show <number>` prints that many of the answers that differ.
`-Clang <path>` names another `clang.exe` than
`C:\Program Files\LLVM\bin\clang.exe`.

`vb6-probe.ps1` writes `vb6-results.txt` again. It is needed only when
`Operators.bas` changes, and needs Visual Basic 6 (`../../../VB6.md`).

## Record

Part of the roadmap item "VB6 values". 2026-12-04, Visual Basic 6.00.9782
and Clang 23.1.3. The rows are of the table before Null was added to it
(3250 answers); the record with Null in it is in
[../variant-values/README.md](../variant-values/README.md).

| Command | Result |
|---|---|
| `compiler/tests/variant-operators/vb6-probe.ps1` | VB6 built `Operators.bas` and wrote 3250 rows. |
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | Passed: the two self-builds differ only in the time stamp of the file. |
| `compiler/tests/variant-operators/check.ps1 -CompilerExe <UBE.exe>` | Passed, 6526 assertions. |
| `compiler/tests/emission-cancellation/check.ps1` and the four checks of `compiler/tests/scanner-cancellation` | Passed: no procedure is over the frame limit. |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | 140 passed, 27 skipped, 3 failed. The three are the failures known before this change: `bootstrap/tests/concurrent-compilation`, `compiler/tests/debug-capability` and `runtime/tests/managed-text/support-install-check.ps1`. |
