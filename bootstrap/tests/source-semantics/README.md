# Source semantics gate

This gate tests the semantic check of the VB6 bootstrap
(`bootstrap/src/SourceSemantics.bas`). The contract it tests is
[`../../SEMANTICS.md`](../../SEMANTICS.md).

## Running it

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/source-semantics/check.ps1
```

Without arguments the script builds the bootstrap with VB6. `-BootstrapExe`
selects an existing build instead. Each child process runs hidden with a time
limit. The generated test projects, the build log and the output of every
process stay in the temporary folder `ube source semantics <guid>`, whose path
the script prints.

## What it checks

The gate checks name resolution, types, constants, calls and the branches
inside one procedure. It does not test lowering, the running of generated
programs or run-time error behaviour.

- `--analyze` must print the exact `PROJECT` and `MODULE` lines in order and
  then `ANALYZE OK`.
- `--dump-bound` must also print the `ENTRY`, `SYMBOL` and `BOUND` records. The
  gate checks the entry symbol, the scope of each declaration, signatures, the
  targets of qualified calls, constant values, direct `ByRef` arguments against
  converted temporaries in parentheses, `ByVal` conversions and the trusted
  `Err` roles. Two runs must print the same output.
- `../failure-flow/SourceOracle.bas` and the checked-in project
  `bootstrap/examples/multi-module/Demo.UBE` must pass the check. Their
  procedures are not run.

Accepted cases: a local name hiding an outer one, default and written passing
modes, conversion between `Boolean` and `Long` on assignment, exact decimal
intermediate values and the limits of the signed types, initial values,
constants that use earlier constants, visibility, module and package
qualification, user declarations named `Err` and `Raise`, labels and both
forms of `Main` in an executable.

Rejected cases: each must report the expected diagnostic code and source
position. They cover duplicates, names that are undeclared, ambiguous or not
accessible, wrong arguments, a direct `ByRef` argument that is not writable or
has the wrong type, expressions and results in the wrong place, constant
errors, overflow, unknown labels, wrong `Main` signatures and wrong use of
`Err`. Forms the bootstrap does not support must give `E_UNSUPPORTED`. A
failed run must print no `SYMBOL` or `BOUND` records and no `ANALYZE OK`.

The gate also reaches the limits on expression depth and on the number of
symbols, and it runs one valid project after all the failures. It does not
test recovery after several errors in one run, as an editor would need.

## Recorded result

On 2026-11-10 the semantic gate passed all 76 cases with VB6 6.00.9782. The
same executable passed 37 parser cases and 54 loading cases.

The run is recorded in [`bootstrap/RECORDS.md`](../../RECORDS.md), entry 5
"Semantic checker". The evidence of its 76 cases is
`ube source semantics f1a0f639-e030-437e-aea5-3967096a7494`. No later run is
recorded here.
