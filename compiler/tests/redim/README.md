# ReDim and Erase

`ReDim` and `Erase` work as statements, as in Visual Basic 6
(`lang-doc/language-spec.md`, section 2), for arrays of one dimension. Added to
the compiler on 2026-12-01. The seed does not have them, so the compiler's own
source must not use them.

## What is accepted

```vb
Dim Values() As Long
ReDim Values(9)                  ' 0 To 9, every element zero
ReDim Values(1 To Count)         ' bounds are computed when the statement runs
ReDim Preserve Values(1 To Count + 10)
ReDim Values(5) As Long, Names(1 To 3)
Erase Values, Names
```

- `ReDim` of an array declared without a size (`Dim A() As T`): a local
  variable, a variable of the module or of another module (`Other.Items`),
  and an array parameter.
- `Preserve`, which keeps the elements that are in both the old and the new
  array.
- A type after `As`, which must be the type of the elements.
- `Erase` of any array, also one declared with a size.
- Several arrays in one statement, separated by commas.
- Elements of every type an array can have: numbers, `Boolean`, `String`,
  objects and values of a `Type`.

## Behaviour, checked against VB6

Observed in VB6 itself (probe programs built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| `ReDim A(3)` | Elements 0 To 3 |
| `ReDim` without `Preserve` | Every element is new: zero, an empty `String`, `Nothing` |
| `ReDim Preserve` to more elements | The old elements keep their values, the new ones are new |
| `ReDim Preserve` to fewer elements | The elements that still fit keep their values |
| `ReDim Preserve` of an array without elements | The array gets its size |
| `ReDim Preserve` with another lower bound | Error 9; the array is as it was |
| Fewer than one element (`ReDim A(-1)`, `ReDim A(5 To 3)`, `ReDim A(2 To 1)`) | Error 9 |
| The array after a `ReDim` without `Preserve` that was refused with an error | Without elements |
| The array after a `ReDim Preserve` that was refused with an error | As it was |
| More elements than there is storage for | Error 7 |
| A bound that is not a whole number (`ReDim A(2.5)`, `ReDim A(3.5)`) | Rounded as a `Long` is: 0 To 2, 0 To 4 |
| A bound that reads the array itself (`ReDim A(A(0))`) | The bound is read before the array changes |
| Several arrays in one statement | Left to right, each with its lower bound before its upper |
| `Erase` of an array declared without a size | Without elements; reading one is error 9 |
| `Erase` of an array declared with a size | The same size, every element new |
| An array resized or erased in a procedure it was passed to | The caller's array changes |
| `ReDim` of an array declared with a size | Refused ("Array already dimensioned") |
| A type after `As` that is not the type of the elements | Refused |
| `ReDim` or `Erase` of something that is not an array | Refused |
| `ReDim A()`, `ReDim A`, `Erase A(1)`, `Erase` alone | Refused |
| `ReDim Preserve` of a name that is not declared | Refused |

`Preserve` is an ordinary name everywhere else: `ReDim Preserve(3)` resizes an
array called `Preserve`.

## Where the compiler differs from VB6

- `ReDim` of a name that is not declared (`ReDim Fresh(1 To 3) As Long`): VB6
  declares a local array there, also under `Option Explicit`. Not accepted
  yet (0/2/10). Without `As` VB6 makes it an array of `Variant`.
- An array declared with a size that is passed to a procedure: VB6 refuses a
  `ReDim` of it there with error 10 while the program runs, and `Erase` keeps
  its size. Here the procedure cannot tell, so `ReDim` resizes it and `Erase`
  leaves it without elements.
- `ReDim A(-2147483648 To 2147483647)`: VB6 raises no error for these 2^32
  elements. Here it is error 7.
- More than one dimension (8/3/14) and an array as a member of a class or of a
  `Type` (0/8/11) are not accepted yet. These are older limits of arrays, not
  of these two statements.

Found while testing, not part of these statements: `On Error Resume Next` and
`On Error GoTo 0` do not clear `Err` as they do in VB6, so `Err.Number` can
still hold the number of an earlier error. Recorded in `compiler/Roadmap.md`.

## How it is built

- `SourceParser.ParseArrayStatement` makes one `ResizeNode` or `EraseNode` for
  each array named. A `ResizeNode` has the name and an `ArrayShapeNode` with
  the bounds as children, `KeepsElements` as its value when `Preserve` was
  written, and the type after `As` as its type.
- `ExpressionBinder.BindArrayStatement` requires a writable array, for `ReDim`
  one declared without a size and the same element type, and binds each bound
  as a `Long`. Any `ReDim` or `Erase` in the project means that the bounds of
  an array are not known when the program is compiled
  (`ExpressionBinder.ShapeEffects`).
- `NativeControl.TryEmitResize` evaluates the bounds, releases the old elements
  when `Preserve` was not written, raises error 9 for fewer than one element
  or a moved lower bound and error 7 for more elements than a `Long` can
  count, and then calls the runtime's `ube.array.tryresize`, which the
  compiler's own array growth already uses. That operation sizes an array from
  zero, so the lower bound is set afterwards, under the array's lock
  (template `RebaseArray`); an array that keeps its elements is moved to zero
  first.
- `NativeControl.TryEmitErase` runs the declaration of an array declared with
  a size again, and calls `ube.array.clear` for any other.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `ReDim` of an array declared with a size | 0/3/27 |
| A type after `As` that is not the type of the elements | 0/3/28 |
| A type after `As` that does not exist | 0/2/1 |
| `ReDim` or `Erase` of something that is not an array | 0/3/26 |
| `ReDim A()`, `ReDim A` | 8/2/1 |
| `Erase A(1)` | 8/2/3 |
| `Erase` alone | 8/2/2 |
| `ReDim` of a name that is not declared | 0/2/10 |
| `ReDim` with two dimensions | 8/3/14 |
| An array as a member of a class | 0/8/11 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/redim/check.ps1 -CompilerExe <UBE.exe>
```

It builds three programs of two modules and a class, unoptimized and
optimized, and requires each to return 42 (each returns the number of its
first failing check otherwise), and checks that fourteen programs stop the
build with the expected reason and location and write no output file. The
programs do not use `LBound` and `UBound`, which were added later
([../array-bounds/README.md](../array-bounds/README.md)). They find the bounds
of an array by reading it: an index outside the array is error 9.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/redim/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 68 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 124 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
