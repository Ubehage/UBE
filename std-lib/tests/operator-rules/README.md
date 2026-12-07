# Gate: operator rules (VB6 build)

Target-Design 6.9. The one rule table, `std-lib\src\portable\OperatorRules.bas`,
must give VB6's answers as measured in `compiler\vb6-measurements\`
(`EXPRESSIONS.md`, `NUMBERS.md`, and the probes under `probes\`), with the
differences `lang-doc\language-spec.md` states (3.10, 3.11).

- VB6 builds `OperatorRulesTest.vbp` (`OperatorRules.bas`, the VB6 host's
  `Whole.bas` and the test module `OperatorRulesTest.bas`) into a temporary
  folder.
- The program writes the whole table in a stable text form:
  - `operators.txt`: 122,688 rows, one per operator, pair of kinds, pair of
    operand forms (all nine pairs of typed, constant and held in a `Variant`)
    and compare mode (`Binary`, `Text`), with every field of the answer;
  - `conversions.txt`: 324 rows, one per pair of kinds;
  - `edges.txt`: the kind a result takes for the values of the edge cases.
- The gate compares them with VB6 and with the expected rows written here.

What is checked (128 checks):

- the tables have every row, once;
- **against VB6 itself**: every line of the record of the probe
  `compiler\vb6-measurements\probes\operators\kinds` that names an operator
  and two kinds (12,597 lines: typed, in `Variant`s and mixed) agrees with the
  table's row for the same operator, kinds and forms: the probe's result kind
  is the table's result kind, the probe's error the table's certain error. An
  object whose default member is a `Long` is compared as that `Long`; reading
  `Nothing` or an object without a default member may give 13, 91 or 438;
  `NullLogical` may give `Null`; `^` may give error 5, which depends on the
  values. Only the result kind and the certain error are compared: the
  method, the N3 rule chosen and the divisor-of-0 errors are backed by cited
  expected rows, not by this comparison. A negative control changes one
  probe result and must be caught. The record was made as native code and
  as P-code (`vb6-native.txt`, `vb6-pcode.txt`), which agree on every line;
  the gate reads the native one;
- against the expected rows in `expected-operators.txt`,
  `expected-conversions.txt` and `expected-edges.txt`: every expected line is
  readable, names only known kinds and matches a row; every operator row has
  an expected result kind, method and allowed, every conversion row an
  expected allowed, method and error list; every field of every row equals
  its expected value (one check per operator, one for the conversions);
- 86 edge cases: the kinds of E9's large-value cases, `Hex` showing the kind,
  N6's large written numbers, E11, the overflows measured in "Operators on
  every kind", and spec 3.10 and 3.11;
- three negative controls on the expected rows: a wrong result kind for the
  minus sign before a `Byte` is caught in its 6 rows and nowhere else; a
  wrong error list for `Double` to `Single` is caught; rows left without an
  expected result kind are reported.

**What is evidence.** The gate proves that the table agrees with the written
expectations and with the probe record. Only the comparison with the probe
record, and expected lines that cite a measurement, are evidence of what VB6
does. A line citing `language-spec.md` is a deliberate difference. A line
marked "design" or "unmeasured" is this module's choice where VB6 shows
nothing, and the gate only holds it in place.

Run: `powershell -File std-lib\tests\operator-rules\check.ps1`

## The interface

The full interface is in Target-Design 6.9: `OperatorRule(Operation,
LeftKind, LeftForm, RightKind, RightForm, Mode) As OperatorAnswer`,
`ConversionRule(FromKind, TargetKind) As ConversionAnswer` and
`NarrowestKind(Value As Whole, Kind)`.

## What the table follows

- **Measured** (`NUMBERS.md` E9, N2, N3, N6, "Operators on every kind", "A
  Boolean beside text", "Conversions not measured before", "Build refusals";
  `EXPRESSIONS.md` E7, E8, E10, E11, E12): every result kind and error of
  `+ - * / \ Mod ^ & = < Like And Or Xor Eqv Imp Not` and the minus sign on
  `Boolean`, `Byte`, `Integer`, `Long`, `Single`, `Double`, `Currency`,
  `Decimal`, `Date`, text, `Empty`, `Null`, `Nothing`, objects and `Error`
  values; `Is`; which of an `Error` value, `Null` and an object decides; the
  conversions' ranges and errors.
- **language-spec 3.10 and 3.11**: whole-number arithmetic in 64 bits; a
  whole result beyond 64 bits with an operand in a `Variant` is a `Double`
  (also for `\` and `Mod`, also when an operand had a fraction: the rule
  behind 3.11, the owner, 2026-12-06); between typed values and constants a
  whole intermediate beyond 64 bits goes on exactly in 128 bits and only the
  final value must fit where it is stored (`OverflowExact128`; 3.11
  "Intermediate results between typed values", the owner, 2026-12-06); a
  value with a fraction is rounded into 128 bits for `\`, `Mod` and the
  logical operators, and beyond 128 bits `\` and `Mod` work on the
  floating-point value (`FloatWhenBeyond128`) while the logical operators
  fail. By 3.11 "The same rule for every kind" a result too large for its
  kind takes the larger kind in every form: `Single`, `Date` and `Decimal`
  become a `Double` (`OverflowToDouble`), `Currency` a `Decimal` and then a
  `Double` (`OverflowToDecimal`); only a `Double` result keeps error 6. VB6
  gives error 6 in most of these (measured), and refuses a `Single` constant
  such as `3E+38! / 0.1!`, which 3.10 makes a `Double`. A `Boolean` beside text in N3 rules 1 and 2 has
  its own methods, because VB6 uses the regional words there (measured).
- **Design, not measurable in VB6**: `LongLong` and `LongPtr` (VB6 has
  neither; `LongPtr` acts as `LongLong`, as in 64-bit VBA); the kind both
  operands of a comparison are converted to; the methods; `Option Compare
  Text` for `Like`; the kind of `x \ Empty`, which always fails.

## Verification

2026-12-06, on the VB6 machine `UBE Build W11` (HEAD `45ec88f` with the new
and changed files copied over it), from the copy's root:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File std-lib\tests\operator-rules\check.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\run-gates.ps1 -Output C:\Users\Ubehage\gates5
powershell -NoProfile -ExecutionPolicy Bypass -File compiler\tests\seed-builds\check.ps1 -IdeLoad
```

Last run, after spec 3.11 "The same rule for every kind" (and before it the end of the 64-bit limit on rounded
values (with `powershell -NoProfile -ExecutionPolicy Bypass -File
compiler\vb6-measurements\probes\run-probes.ps1 -Record` first: native code
and P-code, 0 lines differ; native executables 2,215,936 and 49,152 bytes, P-code 1,048,576 and 28,672): this gate 128 of 128 checks passed (the
program runs in about 11 s, the gate in 32 s). `run-gates.ps1`: exit code 0,
all seven gates passed (`chain` 58 of 58, `command-line` 93 of 93,
`internal-errors` 40 of 40, `project-lists-agree` 10 of 10, `seed-builds` 62
of 62 with VB6 `/make` 805 ms, 90,112 bytes and 198 unique public names,
`whole-agrees` 22 of 22, `operator-rules` 128 of 128); `seed-builds
-IdeLoad` 64 of 64. No VB6 was
left running; the machine was shut down from inside and restored to
"Prepared for builds". Nothing compiles programs yet, so there is no
self-build time to compare. The probe records were made in the same session
(`compiler\vb6-measurements\NUMBERS.md`, "Operators on every kind"). The
first version of the module, written from VB6's documentation where nothing
was measured, was wrong in these cases, all found by the probes and fixed:
`Currency + Double` and `Currency + Single` (`Currency`, not `Double`),
`Currency / x` (`Double`, not `Currency`), `Empty And Byte` (`Integer`), a
divisor of 0 with a `Variant` dividend (error 6), a `Decimal` divided by 0
(error 11), a `Date` that overflows in a `Variant` (`Double`), `Null` beside
an object in arithmetic (`Null`), `Boolean` beside text, typed `Boolean \
String`, `V(Null) Like` a typed `Boolean`, `Set o = 5` (refused with Type
mismatch, not 424), `CBool("1e400")` (error 6) and a `Decimal` outside the
range of a `Date` (error 13). An earlier review also found `\` beyond 64
bits in a `Variant` given as error 6 against spec 3.11.

**2026-12-07, a measured rule added.** The constant folder's gate
(`compiler\tests\constant-folding`), which checks the values of every typed
and Variant line of the probe, found that VB6 compares a `Boolean` beside a
`Byte` as a `Byte` (`True` is 255, so `True > 7` is True). The table had
compared whole numbers in 64 bits, where `True` is -1; `CompareKind` now
answers `Byte` for that pair, and `expected-operators.txt` cites the probe.
This gate 128 of 128 on the VB6 machine in the same run (record:
`compiler\tests\constant-folding\README.md`).

`OperatorRules` is listed in `bootstrap\UBE-Bootstrap.vbp`, so VB6 compiles
and checks it when it builds the seed; nothing in the seed calls it yet, and
the seed kept its size (90,112 bytes) when the module was added, so its code
is most likely not in the executable (not checked). This gate's own program
runs the code.
