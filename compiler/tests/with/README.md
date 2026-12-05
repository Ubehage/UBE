# With

`With` works as in Visual Basic 6 (`lang-doc/language-spec.md`, section 2) for an
object of a known class. Added to the compiler on 2026-12-01. The seed does not
have it, so the compiler's own source must not use it.

## What is accepted

```vb
With Customer
    .Name = "Ada"
    .Add 3
    Total = .Count + Twice(.Count)
    With .Address          ' the dot belongs to the With around it
        .City = "Oslo"
    End With
End With
```

- The object may be any expression whose type is a class: a variable, an array
  element, a member, a function result, `New`.
- A name that begins with a dot is a member of that object. It may be read,
  assigned, called as a statement or a function, passed as an argument (also
  `ByRef`), and continued with further members.
- A `With` may be empty, may be nested, and may hold declarations, labels,
  loops, `Select Case`, `Exit` and `GoTo`.
- `With` works inside a class next to the class's own members.

Inside a `With`, a dot with a space before it starts a new member of the `With`
object: in `Take .Value, .Count` both arguments are members of it. Outside a
`With` nothing changes.

## Behaviour, checked against VB6

These were observed in VB6 itself (a probe program built with `VB6.EXE /make`
on 2026-12-01) and the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| How often is the object evaluated? | Once, at `With` |
| The variable is pointed at another object inside the block | `.Member` still means the first object |
| When is the object let go? | At `End With` |
| The block is left by `GoTo` or `Exit` | The object is let go when the procedure ends |
| The object cannot be evaluated, under `On Error Resume Next` | The block still runs; each `.Member` fails with error 91 |
| The object is `Nothing` | Each `.Member` fails with error 91 |

"Let go at `End With`" is how the compiler builds it (see below) but is not
checked by the test: the compiler has no `Class_Terminate` yet, which is what
would make the moment visible.

VB6 on a `Type` value, observed with the same probe: `With` works on the
variable or array element itself, chosen when `With` runs, so `.Field = 1`
changes it. On a function result it works on one copy.

## Not yet accepted

- An object that is a `Type` value: reported as 0/8/88. It needs the block to
  work on the variable itself, and the hidden variable described below would
  hold a copy.
- An object declared `As Object` or a `Variant`: reported as 0/8/88. Members of
  these are found while the program runs (late binding), a later roadmap item.
- `With` on one line after `If … Then`: refused as every block statement is.

## How it is built

The parser turns `With` into statements the compiler already had, the technique
of `Select Case` (`../select-case/README.md`):

1. A hidden local variable of the object's class, in the symbol region
   `DeclarationBinder.HeldValueRegion`, so that it can never be found by name
   or clash with another.
2. `Set` of the object to that variable. The object is evaluated here and
   nowhere else.
3. The statements of the block, placed in the surrounding body. Jumps into and
   out of the block therefore need nothing special.
4. `Set` of `Nothing` to the variable at `End With`.

While the block is parsed, a name that begins with a dot becomes a member of
the hidden variable (`SourceParser.ParseName`, `ParserState.WithHolder`).
`ExpressionBinder.BindHeldValue` gives the variable its class when the first
assignment is bound.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| The object is a `Type` value, an `Object` or a `Variant` | 0/8/88 |
| The object is a number, text, a `Boolean` or an array | 0/3/89 |
| A name that begins with a dot outside a `With`, `End With` without `With`, a missing `End With`, `With` without an object | a located syntax error |
| A member the class does not have | a located error, as for any member |

## Test

```powershell
powershell -NoProfile -File compiler/tests/with/check.ps1 -CompilerExe <UBE.exe>
```

It builds seven programs unoptimized and optimized and requires each to return
42 (each returns the number of its first failing check otherwise), and checks
that thirteen programs stop the build with a located message and write no
output file.

## Record

Verified on 2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/with/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 71 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 121 passed, 26 skipped, 3 failed |

The run over every gate used this test with six accepted programs (67
assertions). The seventh, which calls the class method that uses `With`, was
added afterwards and the test was run again on the same compiler (71
assertions); no compiler source changed in between.

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
