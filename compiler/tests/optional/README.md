# Optional parameters

`Optional` parameters work as in Visual Basic 6 (`lang-doc/UBE-language.md`,
section 2) for every parameter type except `Variant`. Added to the compiler on
2026-12-01. The seed does not have them, so the compiler's own source must not
use them.

`ParamArray` is not accepted yet; see "Not yet accepted".

## What is accepted

```vb
Private Function Sum(ByVal A As Long, Optional ByVal B As Long = 10, _
                     Optional C As Long = 2 + 3, Optional D As Long) As Long
    Sum = A + B + C + D
End Function

Total = Sum(1)              ' 16
Total = Sum(1, 2)           ' 8
Total = Sum(1, , Other)     ' B left out in the middle
Show 1, , Other             ' the same in a call statement
```

- `Optional` on a parameter of a `Sub` or `Function`, in a standard module and
  in a class, `ByVal` or `ByRef`, written `Optional ByVal X` or
  `ByVal Optional X`.
- The types `Boolean`, `Byte`, `Integer`, `Long`, `LongLong`, `Single`,
  `Double`, `String`, an `Enum`, `Object` and a class, also written with a
  type character (`Optional Name$`).
- A default value: a constant expression, which may use earlier constants and
  `Enum` members of the module. `Nothing` for an object.
- An argument left out at the end of a call, or between two commas.

## Behaviour, checked against VB6

Observed in VB6 itself (probe programs built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| An argument left out, with a default | The parameter has the default |
| An argument left out, without a default | Zero, an empty `String`, `Nothing` |
| A `ByRef` argument that is given | The procedure writes to the caller's variable |
| A `ByRef` argument left out | The procedure has a value of its own, new at each call; what it writes is gone when it returns |
| A default of another type (`Optional C As Long = 2.5`, `Optional D As String = 5`) | Converted as a constant is (2, `"5"`) |
| A default that does not fit or cannot be converted (`As Integer = 70000`, `As Long = "abc"`) | Refused |
| A default that is a variable, a parameter or a later constant | Refused |
| A name in a default that is also a local name of the procedure | The module's constant, not the local |
| A required parameter after an `Optional` one | Refused |
| A default on a parameter that is not `Optional` | Refused |
| An `Optional` array, an `Optional` value of a `Type` | Refused |
| A required argument left out, too many arguments | Refused |
| A comma with nothing after it at the end of the arguments | Refused |

## Not yet accepted

- `Optional` on a `Variant` parameter (0/8/90). VB6 gives a `Variant` that was
  left out a "missing" value that `IsMissing` tests; `Variant` does not have
  that value yet. It belongs to the roadmap item "VB6 values".
- `ParamArray` (8/3/50). It needs an array of `Variant` built at the call; same
  roadmap item.
- A default that calls a library function on constants, as in
  `Optional N As Long = Len("abc")`, which VB6 accepts (0/11/27).
- A default that uses a constant of another module (0/8/12): an older limit of
  constant expressions.
- `Optional O As Collection = 5`: VB6 accepts a number as the default of an
  object parameter. Refused here (0/3/22).
- `CallNew` on a procedure that has an `Optional` parameter (0/8/91), and an
  `Optional ByRef` parameter handed on to a thread (0/8/92). Neither is VB6.

Found while testing, not part of `Optional`: a literal or an expression passed
to a `ByRef` parameter is refused unless it is written in parentheses
(0/10/12). VB6 accepts it. Recorded in `compiler/Roadmap.md`; accepted since
2026-12-04 (`../untyped-declarations/README.md`).

## How it is built

The procedure that declares a default stores it. A caller never needs to know
the default, only whether it gave the argument.

- `SourceParser.ParseParameters` marks the parameter (`OptionalParameter`).
  `CompleteOptional` then adds, for a `ByRef` one, a hidden local variable of
  the same type (`OmittedStorage`), and for one with a default a hidden `ByVal`
  `Boolean` parameter directly after it (`GivenFlag`) and the statement
  `If Not given Then parameter = default` at the start of the body. A call
  argument left out between commas is an `OmittedNode`.
- `DeclarationBinder` gives the hidden parameter and variable no name of their
  own (`HeldValueRegion`); the hidden parameter is a `Boolean`.
- `ExpressionBinder.CallPlace` and `NextCallPlace` walk the parameters and the
  written arguments of a call together; the binder, the escape analysis and
  the emitter all use them. `BindArguments` requires every left-out argument
  to belong to an `Optional` parameter. `BindDefaultValue` binds the default
  as a constant of the module.
- `NativeExpressions` passes a left-out `ByVal` argument as zero, a left-out
  `ByRef` argument as no address, and the hidden parameter as True or False.
- `NativeFrames.EmitOmittedReferences` makes an `Optional ByRef` parameter
  that received no address refer to its hidden local variable.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A required parameter after an `Optional` one | 8/2/49 |
| A default on a parameter that is not `Optional` | 8/2/1 |
| `ParamArray` | 8/3/50 |
| A comma with nothing after it at the end of the arguments | 8/2/11 |
| A default that is a parameter or local of the procedure | 0/2/10 |
| A default that is a variable | 0/11/21 |
| A default that is a later constant | 0/11/22 |
| A default that cannot be converted or does not fit | 0/11/10 |
| A default that calls a function | 0/11/27 |
| A default that uses a constant of another module | 0/8/12 |
| `Nothing` as the default of a parameter that is not an object | 0/3/22 |
| An `Optional` array or value of a `Type` | 0/3/25 |
| An `Optional` `Variant` | 0/8/90 |
| A required argument left out, too many arguments | 0/10/11 |
| `CallNew` on a procedure with an `Optional` parameter | 0/8/91 |
| An `Optional ByRef` parameter handed to a thread | 0/8/92 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/optional/check.ps1 -CompilerExe <UBE.exe>
```

It builds three programs of two modules and a class, unoptimized and
optimized, and requires each to return 42 (each returns the number of its
first failing check otherwise), and checks that twenty-one programs stop the
build with the expected reason and location and write no output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/optional/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 96 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 123 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

After that run the gate's check of the reported reason was made exact (the
whole `operation/code/reason` text, as the other gates do) and the gate was run
again on the same compiler: passed, 96 assertions. No compiler source changed
in between.
