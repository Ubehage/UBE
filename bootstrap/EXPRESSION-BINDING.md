# Expression and constant binding

This document describes `compiler/src/ExpressionBinder.bas`, the module of the
UBE-written compiler that resolves the names used in expressions, gives every
expression a type and works out constants. It runs after declaration binding
([DECLARATION-BINDING.md](DECLARATION-BINDING.md)). The document is kept in
`bootstrap/` because the seed builds and tests the module in the gate
`tests/expression-binding/`.

The language rules are in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md). This document
gives the interface and the meaning of the recorded facts. The binder gives no
intrinsic roles, computes no storage sizes and produces no code; see
[SEMANTIC-STORAGE.md](SEMANTIC-STORAGE.md) for roles and sizes.

## Interface

```vb
ExpressionBinder.TryBindExpressions(ByRef Bytes() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, _
    ByRef Nodes() As SourceParser.SyntaxNode, _
    ByRef Modules() As ProjectSyntax.ParsedModule, _
    ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, _
    ByVal IsExecutable As Boolean, ByRef Bindings() As BoundExpression, _
    ByRef BindingCount As Long, ByRef TextArena() As Byte, _
    ByRef TextUsed As Long, _
    ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
```

- The input arrays and the package name are those of
  [DECLARATION-BINDING.md](DECLARATION-BINDING.md). The caller owns them; they
  are not changed.
- The binder runs declaration binding itself and uses its name index. It does
  not accept symbols from the caller, so a caller cannot hand it false ones.
  The symbol numbers are the same as those of a declaration-binding call on
  the same input.
- Work data belongs to one call. The binder keeps no global state.
- Inputs and outputs must be different variables.

Result:

- **Success.** `Bindings` holds one fact for each syntax node, stored at index
  node number minus 1. `BindingCount` is the node count. `TextArena` holds the
  bytes of constant texts and `TextUsed` their length. The two arrays are
  published together: the private results are moved into the outputs with the
  `Array.Move` primitive, which allocates nothing, and no call that can fail is
  made between the two moves. A successful call does not change `Err`.
- **Failure.** The function returns `False`. `BindingCount` and `TextUsed` are
  0 and both old arrays are unchanged. A caller that wants to keep using the
  old result must save the old counts itself.

## `BoundExpression`

| Field | Type | Meaning |
|---|---|---|
| `SymbolIndex` | `Long` | the declaration the node refers to; 0 for none |
| `ScopeSymbol` | `Long` | the declaration the node is written inside |
| `TypeCode`, `TypeSymbol`, `ArrayRank` | `Long` | the type of the value |
| `ConvertedType`, `ConvertedTypeSymbol` | `Long` | the type the value is converted to by the place it is used in |
| `ReferenceAssignment` | `Boolean` | |
| `ArgumentMode` | `Long` | see below |
| `Writable` | `Boolean` | the node names storage that can be written |
| `ConstantKnown` | `Boolean` | the value is known when the program is built |
| `ConstantValue` | `LongLong` | that value |
| `AccessKind` | `Long` | see below |
| `TrustedRole` | `Long` | see below |
| `HasBounds`, `LowerBound`, `UpperBound` | `Boolean`, `LongLong`, `LongLong` | known array bounds |
| `ConstantTextStart`, `ConstantTextLength` | `Long` | the place of a constant text in `TextArena` |
| `IsIDEContextConstant` | `Boolean` | |
| `IsCurrentInstance` | `Boolean` | |
| `InstanceReceiver` | `Long` | |

The fields without a description were added for classes and for the IDE
context; they are described in the source file and in `../compiler/`.

| `ArgumentMode` | Meaning |
|---:|---|
| 0 | not an argument |
| 1 | passed by value |
| 2 | `ByRef`: the procedure works on the caller's storage |
| 3 | `ByRef` with a converted temporary; what the procedure writes goes to the temporary |
| 4 | argument of a library procedure (`Declare`) |

| `AccessKind` | Meaning |
|---:|---|
| 0 | ordinary access |
| 1 | a field of a record |
| 2 | an indexed element |
| 3 | the package name used as a qualifier |
| 4 | a variable that is a member of a class instance |
| 5 | the standard library's package name used as a qualifier |

| `TrustedRole` | Meaning |
|---:|---|
| 0 | ordinary source |
| 1 | the `Err` receiver supplied by the compiler |
| 2 | `Err.Raise` |
| 3 | `Err.Clear` |
| 4 | `Err.Number` |

A node with a trusted role has no `SymbolIndex`. A trusted role gives no
authority to an `Intrinsic` declaration written in source.

## Names

- A name is looked up in the order below. The first step that finds the name
  decides. A name is "in call position" when it is the first child of a call
  node or of a thread-start node.

  1. `Me` is the current instance. Outside a procedure of a class it is an
     error.
  2. `IS_IN_IDE` is the IDE-context name. It is a `Boolean` constant. When it
     is written before a member and is also the package name, it is the
     package qualifier (`AccessKind` 3).
  3. A name in call position of a statement that stands for a library call
     (the call node has a `Modifier`) is the library procedure of that
     statement. No other step is tried for it.
  4. Inside a Sub or Function: the locals and parameters. Then, when the name
     is not in call position, the Function's own result. This step is skipped
     in the default value of a parameter.
  5. The members of the current module. For the target of an assignment, a
     property that has no `Property Get` is found by its `Property Let` or
     `Property Set`.
  6. The `Public` and `Friend` members of the standard modules of the same
     lookup domain. When two modules have such a member, the name is
     ambiguous: code 4, reason 10.
  7. The module names.
  8. The package name used as a qualifier (`AccessKind` 3).
  9. The standard library's package name used as a qualifier (`AccessKind`
     5). This step is skipped in lookup domain 1.
  10. In lookup domain 0 only: the `Public` members of the standard library's
      modules, and then the standard library's module names. Two modules with
      such a member give code 4, reason 10.
  11. `Err`, the compiler's support receiver (`TrustedRole` 1).

  A user declaration named `Err` is found before step 11, so it hides the
  support receiver. A name that no step finds is not declared.
- When the chosen declaration is of the wrong kind or does not fit, the check
  fails. No second lookup is made.
- Each module has a lookup domain set by the loader. Project source and the
  compiler's private support source cannot resolve each other's ordinary
  names.
- Field and array references keep the declared type and the rank. No record
  layout is computed here.
- `GoTo` and `On Error GoTo` must name a label of the same procedure.

## Types, calls and conversions

The binder checks operators, calls, the conversions on assignment, on a result
and on a `ByVal` argument, that conditions can be `Boolean`, and that a type
character agrees with the declaration it is written on.

- A variable of exactly the declared type that is passed to a `ByRef`
  parameter passes its own storage (mode 2).
- When the `ByRef` parameter is not an `Object`, a record or an array, these
  arguments are passed as a converted copy (mode 3). The node keeps its source
  type and the conversion to the parameter type:
  - an argument written in its own extra pair of parentheses;
  - an argument that is not a variable: a number, a text, a constant or the
    result of an expression;
  - a `Boolean`, number or `String` variable, written by its name alone, that
    goes to a `ByRef Variant`. After the call the variable is given what that
    `Variant` then holds;
  - the value assigned to a property.
- A variable that can be written and has another type than the `ByRef`
  parameter is refused, except in the cases above.
- In a statement that stands for a library call, a place that wants a variable
  refuses a value that is not a variable.
- A `ByRef` parameter of type `Object` takes a variable of exactly its type
  (mode 2). It takes an argument in parentheses, or the value assigned to a
  property, as a copy (mode 3). Any other argument is refused.
- `../lang-doc/language-spec.md`, section 6, has the language rule.
- A Function that returns a record or an array is rejected as unsupported, and
  so are a record or array temporary for a `ByRef` parameter and an array as a
  field of a `Type`.
- Two records of the same `Type` may be compared with `=` and `<>` when all
  their fields are scalars or records that can be compared. This is a type
  check; it also passes for a `Type` that refers to itself.
- `String` has its own type code and is never treated as a number type.

## Constants

- `ConstantValue` of an expression is its value before the conversion around
  it. The fact of a declaration or an assignment holds the converted value
  that is stored.
- A minus sign directly before a number is part of the number, so the lowest
  64-bit value can be written. The node of the digits alone is not marked as
  a positive constant.
- A variable with an initial value is never a constant when it is read later.
- A constant text is stored in `TextArena` as exact UTF-8 bytes; its
  `ConstantValue` is 0. The case of the quoted text is kept and `""` becomes
  one quote. `&` and comparisons of constant texts are worked out. Conversion
  between text, numbers and `Boolean` uses the same UBE procedures as the
  running program.
- A `Const` may use constants declared before it. A `Const` that depends on a
  `Const` of another module is rejected as unsupported; the order of modules
  is not used as a rule. An ordinary expression may read an accessible
  constant of any module, also a later one.
- A constant helper reports an invalid value, an unsupported form or an
  overflow as a status. Source that is merely wrong never raises a run-time
  error in the compiler.

How number literals get their kind and how constant arithmetic widens is
defined in `../lang-doc/language-spec.md`, sections 3.10 and 3.11.

## Array bounds

- A declaration node and its shape node keep the declared fixed bounds.
- A node that refers to an array has `HasBounds` only while the bounds are
  known to hold. A statement that can change the shape of an array (an
  assignment to a whole array, an array with an initial value, `ReDim`,
  `Erase`) or any `Intrinsic` declaration in the project removes the known
  bounds from every reference in the project.
- Declared bounds are still checked. The check for an index at run time is
  never removed because of these facts.

## Diagnostics and limits

Diagnostics use `DeclarationBinder.BindingDiagnostic` and its codes. This
module adds the codes 10 (arguments), 11 (constants) and 12 (labels). The
position is the byte and UTF-16 position inside the module's own file; node
and token numbers count through the whole project.

| Limit | Value |
|---|---:|
| Depth of expression checking | 64 |
| Steps spent searching for names | 4,000,000 |

The depth of expression checking is counted apart from the parser's nesting
depth.

## Gates

The gate folder is `tests/expression-binding/`. What it checks, how to run it
and the recorded results are in
[`tests/expression-binding/README.md`](tests/expression-binding/README.md).
