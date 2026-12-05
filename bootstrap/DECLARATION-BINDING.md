# Declaration binding

This document describes two modules of the UBE-written compiler:
`compiler/src/ProjectSyntax.bas`, which collects the parsed modules of a
project, and `compiler/src/DeclarationBinder.bas`, which gives every
declaration a number and resolves declared types and procedure signatures. The
document is kept in `bootstrap/` because the seed builds and tests these
modules in the gate `tests/declaration-binding/`.

Declaration binding does not check expressions. A project whose procedure
bodies hold errors can still pass it. Expressions and constants are checked by
the next step, [EXPRESSION-BINDING.md](EXPRESSION-BINDING.md); intrinsic roles
and storage sizes by [SEMANTIC-STORAGE.md](SEMANTIC-STORAGE.md). The language
rules are in [`../lang-doc/language-spec.md`](../lang-doc/language-spec.md).

## What the binder does

- It collects modules, module-level declarations, procedures, parameters,
  Function results, locals, Types, fields and labels.
- It rejects duplicate names without regard to letter case. Each kind of name
  is checked in its own region (see the table below), not in one table for the
  whole project.
- It resolves each written type to a scalar type code or to the number of a
  declared type. Visibility and ambiguity are checked before anything is
  published.
- It keeps the order, the array rank and the passing mode of parameters.
- In an executable project it selects `Main` (`language-spec.md`, section 3.9).
  In a library no procedure becomes the entry because of its name.
- A `Type` that refers to itself or to another `Type` that refers back is
  resolved as a link between declarations. The binder does not give such a
  type a layout.

## Ownership

- The caller owns the source bytes, tokens, syntax nodes and module records.
  All modules of a project are stored one after another in the same arrays,
  and each module record says which part is its own. Neither module keeps
  global state about a current project, module or symbol table.
- Appending a module may reserve more storage. When it fails, the modules
  appended before are unchanged and the counts are not raised.
- The binder builds its result privately and publishes the symbol array only
  when the whole project passed. On failure `SymbolCount` and `EntrySymbol`
  are 0 and the old symbol array is not changed. Inputs and outputs must be
  different variables.

## `ProjectSyntax`

```vb
ProjectSyntax.TryAppendModule(ByRef Source() As Byte, ByRef Bytes() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, _
    ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ParsedModule, _
    ByRef Counts As ProjectCounts, ByRef Diagnostic As ProjectDiagnostic) As Boolean
```

It scans and parses one module and adds it to the project.
`TryAppendModuleInDomain` and `TryAppendModuleWithContext` do the same and
also take a `ByVal LookupDomain As Long`; the second also takes a
`ByVal IsInIDE As Boolean`. `IsValidProject` checks the arrays and counts of a
project.

| Record | Fields (all `Long` unless noted) |
|---|---|
| `ProjectCounts` | `ModuleCount`, `ByteCount`, `TokenCount`, `NodeCount` |
| `ParsedModule` | `IsInIDE` (`Boolean`), `LookupDomain`, `ByteBase`, `ByteCount`, `TokenBase`, `TokenCount`, `NodeBase`, `NodeCount`, `RootNode`, `NameToken` |
| `ProjectDiagnostic` | `Stage`, `Code`, `Reason`, `ModuleIndex`, `ByteOffset`, `Utf16Offset`, `Line`, `Column` |

Node numbers are one-based and count through the whole project. Token indexes
are zero-based. `ByteStart` of a node is counted from the start of the project
byte array. UTF-16 offsets, lines and columns stay as they are in the module's
own file. A user of the nodes finds a byte offset inside the module by
subtracting the module's `ByteBase`.

The lookup domain is set by the compiler's loader, never by source text.
Project source and the compiler's private support source cannot see each
other's ordinary names.

## `DeclarationBinder`

```vb
DeclarationBinder.TryBindDeclarations(ByRef Bytes() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, _
    ByRef Nodes() As SourceParser.SyntaxNode, _
    ByRef Modules() As ProjectSyntax.ParsedModule, _
    ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, _
    ByVal IsExecutable As Boolean, ByRef Symbols() As BoundSymbol, _
    ByRef SymbolCount As Long, ByRef EntrySymbol As Long, _
    ByRef Diagnostic As BindingDiagnostic) As Boolean
```

`PackageName` is a separate byte array with an ASCII name of 1 to 128
characters. A symbol has a one-based number and is stored at index number
minus 1; 0 means "no symbol". A successful call does not clear `Err`.

`BoundSymbol` fields, all `Long`: `ModuleIndex`, `ScopeSymbol`,
`DeclarationNode`, `NameToken`, `Kind`, `Region`, `Visibility`, `TypeCode`,
`TypeSymbol`, `ArrayRank`, `PassingMode`, `FirstParameter`, `NextParameter`,
`ParameterCount`, `FirstField`, `NextField` and `LookupDomain`.

- `Kind` is the node kind of the declaration
  ([MODULE-PARSING.md](MODULE-PARSING.md)). The made-up symbol for the result
  of a Function has kind 30.
- `TypeCode` of a scalar type is its `SyntaxTokens` keyword code. A declared
  type has `TypeSymbol` instead.
- `Visibility` is the keyword code of `Public`, `Private` or `Friend`, and 0
  for a local.

| Region | Code | Holds |
|---|---:|---|
| Module | 1 | module names |
| Value | 2 | variables, constants, procedures, types, parameters, fields |
| Label | 3 | labels of one procedure |
| Result | 4 | the result of a Function |
| Held value | 5 | hidden variables that are never looked up by name, such as the value of a `Select Case` or the object of a `With` |
| Property Let | 6 | `Property Let` procedures |
| Property Set | 7 | `Property Set` procedures |

The symbol records are working data of the compiler. They are not a file
format and not a binary interface.

## Diagnostics

`BindingDiagnostic` fields, all `Long`: `Code`, `Reason`, `ModuleIndex`,
`Node`, `TokenIndex`, `ByteOffset`, `Utf16Offset`, `Line` and `Column`. `Node`
and `TokenIndex` count through the whole project; `ByteOffset` is counted
inside the module. The other compiler modules that report a
`BindingDiagnostic` use the same codes.

| Code | Meaning |
|---:|---|
| 0 | success |
| 1 | a name is declared twice or is reserved |
| 2 | a name is unknown or not accessible |
| 3 | a declaration is used in an invalid way (type errors) |
| 4 | a name is ambiguous |
| 5 | the program entry is missing, repeated or has the wrong signature |
| 6 | a limit was exceeded |
| 7 | storage could not be allocated, or a run-time error |
| 8 | unsupported |
| 9 | the input facts are inconsistent |
| 10 | wrong arguments (reported by expression binding) |
| 11 | invalid constant (reported by expression binding) |
| 12 | unknown label (reported by expression binding) |
| 104 | the request was cancelled |

The reasons for each code are listed in the source files.

## Limits

There is no fixed limit on modules, source size, tokens, nodes or symbols.
The arrays grow with checked `Long` counts, and a failed allocation is
reported with code 7 while the project appended so far stays intact. The
search for names is limited to 4,000,000 steps (code 6). The limits of the
scanner and parser on token length, name length and nesting depth still
apply.

The gates accept, as examples and not as limits, 129 modules, about 1.2 MiB of
source, 16,400 variables and a project of 45,000 statements. The commands and
results for those are in
[Single/Double support](../compiler/FLOATING-POINT.md).

## Gates

The gate folder is `tests/declaration-binding/`. What its scripts check, how
to run them and the recorded results are in
[`tests/declaration-binding/README.md`](tests/declaration-binding/README.md).
