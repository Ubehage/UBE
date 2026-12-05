# Enum

`Enum` works as in Visual Basic 6 (`lang-doc/language-spec.md`, section 2) in a
standard module. Added to the compiler on 2026-12-01. The seed does not have
it, so the compiler's own source must not use it.

## What is accepted

```vb
Public Enum Colour
    Red                 ' 0
    Green               ' 1
    Blue = 10
    Cyan                ' 11
    Twice = Blue * 2
End Enum

Dim Chosen As Colour
Chosen = Cyan
If Chosen = Colour.Cyan Then ...
```

- `Enum`, `Public Enum` and `Private Enum` at the top of a standard module. An
  `Enum` without a word before it is `Public`.
- A member with a value: a constant expression, which may use earlier members
  and earlier constants of the module. A member without one.
- A member by its bare name, as `Colour.Cyan`, as `Module.Cyan` and as
  `Module.Colour.Cyan`, from its own module and, when the `Enum` is `Public`,
  from any other.
- The `Enum` as a declared type: of a variable, an array, a parameter, a
  function result, a member of a `Type` and a field of a class, also written
  `Module.Colour`.

## Behaviour, checked against VB6

Observed in VB6 itself (probe programs built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| A member without a value | 0 for the first, otherwise the member before it plus 1 |
| The member after 2147483647 | -2147483648, without an error |
| The type of a member | `Long`, whatever the value is written as |
| A value with a fraction | Rounded to the nearest whole number, a half to the even one (`2.5` is 2, `3.5` is 4) |
| A value written as text (`"5"`) | Converted (5) |
| A value outside `Long` | Refused |
| A value that uses a later member or a later constant | Refused |
| A variable declared as an `Enum` | A `Long`; it holds any `Long`, not only the members |
| A local name equal to a member's | Hides the member; `Colour.Red` still reaches it |
| A member and a constant of the module with the same name | Refused |
| An `Enum` without members, a member with `As`, two members on one line | Refused |
| A constant declared `As` an `Enum` | Refused |
| The `Enum`'s name used as a value, an assignment to a member | Refused |
| `Enum` inside a procedure, `Friend Enum` | Refused |

## Not yet accepted

- An `Enum` in a class module: reported as 8/3/42, as a constant in a class
  module is. VB6 accepts both.
- Two `Enum`s of one module with a member of the same name: reported as a
  duplicate name (0/1/1). VB6 accepts the declarations and then requires
  `Colour.Red` or `Paint.Red` at each use. The members are constants of the
  module (see below), which cannot hold the same name twice.
- A constant in one module whose value uses a member from another module:
  refused as any constant from another module is (an older limit of constants).

## How it is built

- `SourceParser.ParseEnum` makes an `EnumNode` for the `Enum`, and for each
  member a `ConstantNode` of the module, placed after it. The member's `Value`
  is the number of nodes back to its `EnumNode`. Because a member is an
  ordinary constant of the module, bare names, `Module.Member`, visibility and
  use from other modules needed nothing new.
- `DeclarationBinder`: the `Enum` is a symbol of the module, as a `Type` is. A
  member is a `Long`. A declared type that names an `Enum` is a `Long`.
- `ExpressionBinder.FollowEnumMember` gives a member without a value its
  value from the member before it. `ResolveMemberValue` reads `Colour.Member`
  as the module's constant `Member`, after `IsEnumMember` has checked that it
  belongs to `Colour`.
- Nothing after the binder knows about `Enum`: a member is a constant and a
  value of the type is a `Long`.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| An `Enum` without members | 8/2/48 |
| No `End Enum` | 8/2/47 |
| Anything after a member's name or value on its line | 8/2/3 |
| `Friend Enum` | 8/2/1 |
| `Enum` inside a procedure | 8/3/4 |
| `Enum` in a class module | 8/3/42 |
| A constant declared `As` an `Enum` | 0/3/5 |
| A value outside `Long` | 0/11/10 |
| A value that uses a later member or constant | 0/11/22 |
| A member's name declared twice in the module | 0/1/1 |
| The `Enum`'s name used as a value | 0/3/18 |
| An assignment to a member | 0/3/21 |
| `Colour.Name` where `Name` is not a member of `Colour` | 0/2/11 |
| A `Private Enum` or its member named from another module | 0/2/10, as a type 0/2/1 |
| `New` of an `Enum` | 0/3/20 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/enum/check.ps1 -CompilerExe <UBE.exe>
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
| `compiler/tests/enum/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 96 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 122 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
