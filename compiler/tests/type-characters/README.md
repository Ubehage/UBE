# Type-declaration characters and constants without a type

This gate checks that UBE reads these declarations as Visual Basic 6 does
(`lang-doc/language-spec.md`, section 6, "Declarations").

## Type-declaration characters

A character written directly after a name gives its type:

| Character | Type |
|---|---|
| `%` | `Integer` |
| `&` | `Long` |
| `!` | `Single` |
| `#` | `Double` |
| `$` | `String` |

- It may be written where a name is declared: variables (`Dim s$`, `Dim a%(3)`),
  constants (`Const Small% = 3`), parameters (`ByVal n&`) and functions
  (`Function Sum&(...)`).
- It may be written where a name is used, whether the name was declared with a
  character or with `As`: `s$ = "abc"`, `Sum&(a, 3)`, `p.Label$`.
- A character that disagrees with the declared type is an error, as in VB6
  ("Type-declaration character does not match declared data type").
- A character together with an `As` clause is an error, as in VB6.
- The character must touch the name. `a & b` and `a &b` join text; `a& b` and
  `a&b` are read as `a&` followed by `b`, as in VB6.
- `!` directly followed by another name (`a!b`) is not read as a type character.

Because the check is the same for every name, a function may be called with or
without its character (`Left` and `Left$`), which is what section 3.8 of
`lang-doc/language-spec.md` asks for.

## Constants without a type

`Const MAX = 40` takes the type of its value, as in VB6. The value may use
earlier constants (`Const Twice = MAX * 2`).

## Not done here

- `@` (`Currency`) is rejected as not supported; `Currency` belongs to the
  roadmap item "VB6 values".
- A variable, parameter or function without a type (`Dim x`) is a `Variant`.
  That is described in
  [../untyped-declarations/README.md](../untyped-declarations/README.md).
- The kind of a number written without a character, and so the type of
  `Const MAX = 40`, is described in
  [../number-kinds/README.md](../number-kinds/README.md).
- Type characters on the members of a `Type` declaration are not read.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| Character disagrees with the declared type | 0/3/24 |
| Character and `As` together | 8/2/44 |
| `@` | 8/3/45 |
| Value of an untyped constant is not text, a number or a Boolean | 0/11/30 |
| Value of an untyped constant is not a constant (`Const Bad = Nothing`) | 0/11/27 |

The gate checks the first three rows and the last one. It does not check
0/11/30.

## Test

```powershell
powershell -NoProfile -File compiler/tests/type-characters/check.ps1 -CompilerExe <UBE.exe>
```

`-Clang <clang.exe>` names another Clang than
`C:\Program Files\LLVM\bin\clang.exe`.

It builds and runs five programs that use the forms above and requires each to
return 42, and checks that six wrong programs stop the build with a located
message and write no output file.

## Code

- `SourceParser`: `TypeCharacterAt`, `ReadTypeCharacter`, `ReadDeclaredType`
  and `ReadNameTypeCharacter`. A declaration keeps the character as its type
  token; a name in an expression keeps it in the node's `Modifier`.
- `SyntaxTokens.TypeCharacterType` and `SyntaxTokens.DeclaredTypeCode`.
- `ExpressionBinder.TypeCharacterAgrees`, called from `ResolveReference`,
  checks a character on a used name.
- `ExpressionBinder.EvaluateConstant` gives an untyped constant its type,
  `ExpressionBinder.BindConstantUse` gives that type to a name that refers to
  the constant, and `ExpressionBinder.ApplyValueTypes` carries it to
  the stages that bind declarations separately (`NativeLowering`,
  `AggregateLayout`).
- `TypeCharacterAgrees` and `BindConstantUse` are separate procedures on
  purpose: with their code inline, `BindExpression` grew past the frame size
  that needs a stack probe, and unoptimized builds failed to link
  (`undefined symbol: __chkstk`).

The scanner and the seed are unchanged: the scanner already produced these
characters as separate symbols, and the compiler's own source does not use
them.

## Record

Checked on 2026-11-30 with a seed built from VB6 and the compiler built from
it:

- `bootstrap/tools/build-from-vb6.ps1 -Destination <new folder> -Verify`
  passed, including the comparison of the rebuilt compilers.
- `compiler/tests/type-characters/check.ps1` passed with 38 assertions.
- `bootstrap/tests/self-hosting/check.ps1` passed with 1012 assertions.
- `bootstrap/tools/run-gates.ps1` over every gate: 118 passed, 3 failed. The
  three are the gates `../../Roadmap.md` names as failing from unfinished
  earlier work (`compiler/tests/debug-capability/check.ps1`,
  `bootstrap/tests/concurrent-compilation/check.ps1`,
  `runtime/tests/managed-text/support-install-check.ps1`).

`runtime/tests/floating-point/frontend/check.ps1` expected `Value& = 1` on a
`Long` to be rejected. That use is valid in VB6, so the case was removed there
and is covered here.

When this record was made the gate had a seventh wrong program, `Dim x`
without a type. It was removed from the gate when a declaration without a type
became a `Variant`, so the gate makes fewer than 38 assertions today. No later
run is recorded in this file.
