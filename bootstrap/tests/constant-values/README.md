# constant-values gate: exact typed constants

Run from the repository root with an already built bootstrap:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/constant-values/check.ps1 -BootstrapExe <UBE-Bootstrap.exe>
```

The gate compiles `compiler/src/ConstantValues.bas` and the lexical modules it
needs. It calls the compiled procedures with values supplied at run time and
with kept source tokens.

## The constant API

The API uses the type and operator codes of `SyntaxTokens` and exact
`LongLong` values.

- `TryLiteral`, `TryUnary`, `TryBinary` and `TryConvert` store their outputs
  only when they return `True`.
- Reason 1 means an unsupported spelling, domain or operator. Reason 2 means
  out of range or overflow. Reason 3 means an invalid scalar representation or
  an invalid input span or type. Reason 4 means division by zero.
- An ordinary rejection leaves `Err` unchanged. An unexpected failure in a
  helper is passed on to the calling semantic pass.
- The minus sign of a literal is supplied separately. So the smallest signed
  value, written with its minus sign, needs no positive value that would not
  fit.

## What the gate checks

The test vectors are written separately from the code under test. The script
today holds 172 vectors, and it prints that count in its `PASS` lines. The
count recorded in this file before was 97; that was the script at an earlier
time. The vectors check:

- decimal signed minimum and maximum values;
- widening by context and the suffixes `%`, `&` and `&&`, which decide the
  type. A `^` given as a literal is refused with reason 1;
- the accepted spellings `&H` (hexadecimal), `&O` (octal), `1.5`, `1E2` and
  `1!`, and the refused spellings `&O8` and `1E99999` (reason 1);
- overflow in the typed operation before any conversion to the destination;
- division by zero (reason 4);
- unary signs and `Not`, `And` and `Or`, comparisons;
- conversions between `Boolean`, `Byte`, `Integer`, `Long`, `LongLong`,
  `Single` and `Double`.

Each vector checks that the call succeeded, the `Boolean` result, the exact
value, type and reason, and that `Err` 77, set beforehand, is unchanged.

- A rejected input must leave both the output value and the output type
  unchanged.
- A malformed token span or kind is rejected without changing `Err`.
- Source arrays must be zero-based. A positive or negative lower bound that is
  not zero gives a controlled failure with `Err` 9, leaves the outputs
  unchanged and never reads another byte as the start of the token.

Controls:

- The successful set returns zero at O0 and O2.
- A volatile input changes the first literal from `0` to `1`. Both builds must
  then return exactly 1. This shows that the comparisons with the expected
  values detect a mismatch at run time.
- Child processes have deadlines. Native images must have the Windows x64 PE
  machine value.

Only the `main` of the test driver is marked `optnone`, and the test wrappers
are marked `noinline`. Without this the comparisons of all vectors would make an
optimized stack frame so large that it needs the C runtime stack probe, which
is not linked. The compiler procedures under test are unchanged and are
optimized at the selected level. Separate O0 and O2 assembly checks compile
the unchanged IR of those procedures alone and require that it contains no
`__chkstk` dependency.

No run of this gate is recorded in this file.
