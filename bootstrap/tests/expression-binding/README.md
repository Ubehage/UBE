# Expression binding gates

These gates test `ExpressionBinder` of the UBE-written compiler, built by the
seed. The interface and the meaning of the recorded facts are in
[`../../EXPRESSION-BINDING.md`](../../EXPRESSION-BINDING.md).

The folder holds one script today, `allocation-check.ps1`. The main gate
`check.ps1` and its probe `ExpressionProbe.bas` were removed from the
repository after the runs recorded below.

## `allocation-check.ps1`

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/expression-binding/allocation-check.ps1 -BootstrapExe <executable>
```

`<executable>` is a seed built by VB6; the script builds one itself when it is
left out. `-Analysis Escape` runs the same checks on `NativeEscapes` with the
probe in `../native-escapes/`; the default is `-Analysis Expression`. The
evidence folder is `ube expression allocation <guid>` (or
`ube escape allocation <guid>`) under `%TEMP%`.

The script binds a test project of 303 symbols and counts the allocations.
Then it makes each allocation fail in turn and tries again. The recorded run
counted 15 allocations.

- After each failure the older output must be unchanged.
- Temporary storage must be released, and after the final disposal no
  allocation may be left.
- Chosen native call depths from 0 to 256 must either succeed or fail in a
  controlled way.

## The removed main gate

`check.ps1` was run with:

`rtk proxy powershell -NoProfile -File bootstrap/tests/expression-binding/check.ps1 -BootstrapExe <executable>`

The seed built the real expression binder, the constant helpers, the
declaration binder, the scanner and parser and UBECore. The test projects were
then read from files when the test program ran, so no facts produced by the
seed were used as the expected result.

It checked:

- the chosen declaration of each name, scopes, scalar and declared types,
  rank, writable storage, field and index access, the three argument modes,
  the conversions around a value, the trusted `Err` roles and label targets;
- decimal constants at the limits of 64 bits, overflow in the width of the
  operation, the effect of the destination type, bit operations, constants
  that use earlier constants, and values converted to `Boolean` and `Byte`;
- that a `Const` depending on a `Const` of another module is rejected, while
  an ordinary read of a constant of a later module passes;
- constant texts: exact values, `&`, comparisons, conversions, errors for
  invalid text and out-of-range values;
- project source and support source in separate lookup domains;
- a Function's own result as a writable argument, and a recursive call found
  as a call;
- `CallNew`: the node keeps the called procedure, its value is a `LongLong`
  whatever the Function returns, and its arguments use the ordinary modes;
- which values may leave a thread start: aliases through several calls and
  through recursion, globals, temporaries in parentheses, record fields, the
  storage of fixed arrays and records passed `ByVal`. Running threads is
  tested by `runtime/tests/callnew/check.ps1`;
- comparison of records of a `Type` that refers to itself, as a `Boolean`
  expression;
- that a rejected project publishes a count of 0 and keeps the older output;
- damaged input arrays, the depth limit, separate projects, real compiler and
  library bodies, and a successful run after failures.

The O0 and O2 programs were built from the same emitted library. As a control,
one argument in parentheses in a file on disk was changed; the unchanged type
assertion had to fail. The production modules compiled alone had to be free of
the stack-page helper of the test driver. The test driver had 180 seconds to
compile and each run 60 seconds.

## Recorded results

- `check.ps1` (removed since): the managed-text binding update passed **84 cases and 33,511 assertions at O0/O2**,
  both production stack checks and the changed-expression control. Evidence:
  `ube expression binding 59a2733c-ded1-4317-823b-3dec8e732849`.
- `allocation-check.ps1`: the two-output publication companion passed all 15 measured allocation failures
  and nine depth settings at both levels (48 checks), preserving prior fact and
  text arrays, recovering and disposing every owner:
  `ube expression allocation f5891242-b8b5-40c2-ae85-f7f8c2982f9d`.

Both used the seed from `ube native intrinsics bafe0549-2503-4339-8ff6-a8aa704cd21d/build`.
