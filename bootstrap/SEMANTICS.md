# Semantic checking in the bootstrap

This document describes `bootstrap/src/SourceSemantics.bas`, the part of the
VB6 bootstrap that resolves names and checks types. Its entry point is
`BindProject`. The list of source forms the bootstrap accepts is in
[`../lang-doc/bootstrap-profile.md`](../lang-doc/bootstrap-profile.md). The
language itself is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md).

The UBE-written compiler has its own modules for the same work. They are
described in [DECLARATION-BINDING.md](DECLARATION-BINDING.md),
[EXPRESSION-BINDING.md](EXPRESSION-BINDING.md) and
[SEMANTIC-STORAGE.md](SEMANTIC-STORAGE.md). The record formats in this document
belong to the bootstrap only.

## Input, output and ownership

`BindProject` reads the parsed project (the syntax tree of all modules, in
manifest order) and fills a `BoundProject` that the caller owns:

- **Symbols.** One record for each declaration. A symbol has a one-based number.
- **Bindings.** One record for each syntax node. A binding holds the number of
  the declaration the node refers to and the type of its value. Later steps use
  these numbers and never look a name up again.

Syntax nodes and their source positions stay available. When the check fails,
the output is cleared: no symbols, no bindings, no entry. A failed check never
leaves a partial result. [LOWERING.md](LOWERING.md) describes how native code
is produced from the bindings.

## Name lookup

A plain name is looked up in this order. The first place that has the name
decides.

1. The parameters and local declarations of the procedure.
2. The result of the Function, only when the name is the target of an
   assignment.
3. The declarations of the current module.
4. The `Public` and `Friend` declarations of all modules. Two matches give
   `E_AMBIGUOUS`.
5. The module names.
6. The project name.
7. The `Err` support receiver (see below).

Other rules:

- When the chosen declaration is of the wrong kind or has the wrong signature,
  the check fails. It does not look further.
- `Module.Name` and `Project.Module.Name` select real declarations. A `Private`
  member of another module gives `E_NAME`. A failed member selection is never
  retried in another place.
- `A.B.C` where `A` is both the project name and a module name gives
  `E_UNSUPPORTED`. Two-part `Module.Name` still works in that project.
- Labels are kept apart from other names, one set for each procedure. `GoTo`
  and `On Error GoTo` must name a label of the same procedure, otherwise
  `E_LABEL`. Jumping into an `If` branch is not rejected.
- Duplicates are checked without regard to letter case, separately for module
  names, for the declarations of one module, for the declarations of one
  procedure, for the fields of one `Type` and for the labels of one procedure.
  A duplicate gives `E_DUPLICATE`.

## Program entry

The rule for `Main` is in `../lang-doc/language-spec.md`, section 3.9. In an
executable project the bootstrap requires exactly one module-level `Main` with
no parameters, a `Sub` or a `Function` returning `Long`; anything else gives
`E_ENTRY`. A library project has no entry: a procedure named `Main` in it is an
ordinary procedure.

## `Err` support declarations

The bootstrap adds these declarations itself. They are marked as trusted and
each has a role name.

| Name | Accepted form | Role |
|---|---|---|
| `Err` | the receiver | `error.object` |
| `Err.Raise` | Sub with one `ByVal Number As Long` | `error.raise` |
| `Err.Clear` | Sub without arguments | `error.clear` |
| `Err.Number` | `Long` value, read only | `error.number` |

- A declaration written in the source never gets one of these roles, whatever
  its name, module name or signature.
- A local, a module member, a package member or a module named `Err` in the
  source is found before the support receiver. When such a user declaration is
  chosen and has no member of the given name, the check fails; it does not fall
  back to the support declaration. A `Raise` procedure in a user module is an
  ordinary call.
- Other members of `Err`, more arguments to `Raise` and writing to `Number` are
  not accepted.
- `Err.Raise` with a constant number is accepted in any procedure. It is not
  reported as an error at build time.

The semantic check only records the roles. What the generated code does for
each role is in [LOWERING.md](LOWERING.md). The `Error.Set` intrinsic role only
records an error number; it is not `Raise`.

## Scalar types, conversions and calls

Variables, parameters, fields and results may be `Boolean`, `Byte`, `Integer`,
`Long` or `LongLong`, or a `Type` declared in the project. `String`, `Object`,
`Variant`, `Date`, `Single`, `Double`, `Currency`, `Decimal`, `Any`, `IntPtr`
and `UIntPtr` give `E_UNSUPPORTED`.

Every declaration needs `As`. A type character (`%`, `&`, `^`, `!`, `#`, `@`,
`$`) after a declared name or after a name in an expression is rejected.

Conversions on assignment, on a `ByVal` argument and on a result:

- `False` is 0 and `True` is -1. A number becomes `False` when it is 0 and
  `True` otherwise.
- A value converted to `Byte` must be 0 to 255, so `True` cannot be converted
  to `Byte`. `Integer`, `Long` and `LongLong` check their 16-, 32- and 64-bit
  ranges.

Arguments:

| Argument | Treatment |
|---|---|
| to a `ByVal` parameter | converted value |
| to a `ByRef` parameter, written plainly | must be writable storage of exactly the declared type; the procedure works on the caller's storage |
| to a `ByRef` parameter, written in its own extra pair of parentheses | a converted temporary; what the procedure writes is discarded |

The parentheses of the argument list itself do not ask for a temporary.

Operators:

- `+`, `-`, `*`, `\`, `Mod`, unary `+` and `-`, `Not`, the six comparisons,
  `And` and `Or`.
- A `Byte` operand of arithmetic or of a unary sign is widened to `Integer`.
  A binary operation on whole numbers works in the widest type of its two
  operands: `Integer`, `Long` or `LongLong`.
- `And` and `Or` on whole numbers work on the bits in that common type. `Not`
  on a whole number inverts its bits; on a `Boolean` it gives the other value.
- An operator with one `Boolean` operand and one whole-number operand gives
  `E_UNSUPPORTED`. Assignment between the two is still converted as above.
- Two `Boolean` operands accept only `And`, `Or`, `=` and `<>`. A unary sign on
  a `Boolean` gives `E_UNSUPPORTED`.

Number literals:

- Only decimal whole numbers are accepted. `&H` and `&O` literals are scanned
  but give `E_UNSUPPORTED` here. The value is never taken from a VB6
  conversion.
- The suffix `%` makes the literal an `Integer`, `&` a `Long` and `&&` a
  `LongLong`.
- A literal without a suffix takes the type of the place its value goes to, or
  `Long` when there is none. When the value does not fit, the next wider type
  is taken, up to `LongLong`.
- The type of the destination is passed down through parentheses, `+`, `-`,
  `*`, `\`, `Mod`, unary signs, `Not`, `And` and `Or`. It is not passed into
  the operands of a comparison.
- `2147483648 + -1` can be stored in a `Long`. `2147483647 + 1` overflows when
  the addition is done as `Long`. With a `LongLong` destination both literals
  are `LongLong`.
- A minus sign directly before a literal is part of the literal, so
  -9223372036854775808 can be written.

Constant values are worked out exactly, with VB6 `Decimal` values and never
with floating point. Every operation and the final conversion are checked. An
overflow, a division by zero or a value outside the range gives `E_CONSTANT`
at the position of the expression.

## Constants

- The value of a `Const` may use only constants declared earlier in the same
  module or procedure. It may not read a variable, call a procedure or depend
  on itself.
- A `Const` that uses a constant of another module gives `E_UNSUPPORTED`. The
  order of the modules in the manifest is not used as a rule.
- An ordinary expression may read any accessible constant, also one from a
  module later in the manifest.
- Arithmetic on literals in an initializer or an assignment is worked out and
  checked in the same way. Expressions that depend on run-time values keep
  their types and conversions for lowering.

## Records and arrays

[AGGREGATES.md](AGGREGATES.md) describes `Type` records and one-dimensional
arrays. [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md) describes dynamic arrays,
resizing and array copies. For them the bindings keep the type identity, field
offsets, element sizes and rank.

- A symbol keeps the fixed bounds of its declaration. A binding has bounds only
  while they are known to hold.
- The project flag `ArrayBoundsMayChange` is set by a valid intrinsic
  declaration with role `Array.TryResize`, `Array.TryCopy` or `Array.Move`, by
  an array declared with an initial value and by an assignment to a whole
  array. When it is set, no array binding has bounds.
- A `ByRef` array parameter has the unknown bounds of the caller's array.
- A constant index outside known bounds is rejected with `E_CONSTANT`.
- Two records of the same `Type` may be compared with `=` and `<>`. Records
  and arrays may be copied; the arrays may have different or unknown bounds.

## Intrinsic declarations

An `Intrinsic` procedure is declared without a body and bound to an operation
the bootstrap supplies (`../lang-doc/language-spec.md`, section 3.3). The parser
keeps a flag on the declaration and a `primitive` child node with the name the
attribute is written for and the role text.

The check requires all of these, otherwise the build fails:

- exactly one `UBE_Primitive` attribute, written for the declaration itself;
- no statements in the body;
- a role the bootstrap knows (letter case does not matter), otherwise
  `E_UNSUPPORTED`;
- a Function with exactly the result type and parameters of that role;
- in an executable project, a name other than `Main`.

A procedure that is not `Intrinsic` must not have the attribute. Only after
these checks is the role stored in the `BindingId` field of the symbol. A
procedure gets no role from its name, also when it is named like a library
procedure.

Roles the bootstrap knows:

| Group | Roles |
|---|---|
| Arrays and memory | `Array.Length`, `Array.TryResize`, `Array.TryCopy`, `Array.Move`, `Memory.CopyBytes` |
| Files | `File.TryOpen`, `File.TryCreateNew`, `File.TryRead`, `File.TryWrite`, `File.TryClose`, `File.TryFlush`, `File.TryFinalPath`, `File.TryOpenDirectory`, `File.TryIdentity`, `File.TryLength`, `File.TryExchangeNumber`, `File.TryExchangeNumberState`, `File.TryMove`, `File.TryOpenForWriting`, `File.TryDelete`, `File.TryReplace` |
| Directories and paths | `Directory.TryCreate`, `Directory.TryRemove`, `Path.TryFullPath`, `Path.TryCompareOrdinal`, `Path.TryKind` |
| Leases | `Lease.TryAcquire`, `Lease.TryClose` |
| Processes | `Process.TryStart`, `Process.TryWait`, `Process.TryTerminate`, `Process.TryClose` |
| System | `System.TryReadCommandLine`, `System.TryWriteStandard`, `System.TryExecutablePath`, `System.TryMonotonicMilliseconds`, `System.TryLocaleSign` |
| Threads | `Thread.CurrentId`, `Thread.Wait`, `Thread.RequestStop`, `Thread.IsAlive`, `Thread.StopRequested`, `Thread.Yield` |
| Errors | `Error.Set` |

Signatures the check requires for the array roles:

| Role | Result | Parameters |
|---|---|---|
| `Array.Length` | `Long` | one `ByRef` array |
| `Memory.CopyBytes` | `Boolean` | `ByRef Byte()`, `ByVal Long`, `ByRef Byte()`, `ByVal Long`, `ByVal Long` |
| `Array.TryResize` | `Boolean` | a `ByRef` array, a `ByVal Long` count, a `ByVal Boolean` preserve flag |
| `Array.TryCopy`, `Array.Move` | `Boolean` | two `ByRef` arrays with the same element type; for records, the same `Type` |

An array parameter of an intrinsic must be one-dimensional and written without
bounds. `Thread.CurrentId` returns `LongLong`; the other thread roles return
`Boolean`. All other roles return `Boolean`. Their parameter lists are in
`HostPrimitiveSignature` in the source. See also
[COUNTED-BUFFERS.md](COUNTED-BUFFERS.md) and
[DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md).

## Limits

| Limit | Value | Diagnostic |
|---|---:|---|
| Symbols in one project | 16,384 | `E_LIMIT` |
| Depth of expression checking | 128 | `E_LIMIT` |
| Steps spent searching the symbol table | 4,000,000 | `E_LIMIT` |
| Elements of a fixed array | 1,048,576 | `E_LIMIT` |
| Cells in one record | 128 | `E_LIMIT` |
| Depth of records inside records | 64 | `E_LIMIT` |

The depth of expression checking is counted apart from the nesting depth of
the parser. A long chain such as `a + b + c + ...` makes a deep tree without
any parentheses. The limit on search steps guards against a symbol table with
many names in one slot. The symbol and depth limits are tested by the gate;
the limit on search steps is not tested at its exact value.

## Inspection output

`--analyze` prints the project and module summary and then `ANALYZE OK`, only
when the whole project passed. `--dump-bound` also prints:

- `ENTRY`: the number of the entry symbol, or 0 for a library;
- one `SYMBOL` record for each declaration, with 24 fields;
- one `BOUND` record for each syntax node, with 16 fields.

The first 14 `SYMBOL` fields and the first 8 `BOUND` fields describe scalar
facts. The fields after them describe records and arrays; their order is in
[AGGREGATES.md](AGGREGATES.md). The records are for the tests of the bootstrap.
They are not a file format for libraries and not a binary interface.

What the constant fields hold:

- The constant of an expression is its value before the conversion around it.
- The constant of a declaration or an assignment is the converted value that
  is stored.
- Each argument records the type of its parameter and one of the modes
  `value`, `alias` or `temp`.
- For a literal with a minus sign directly before it, the constant is on the
  node of the minus sign. The node of the digits has no constant, because the
  digits alone may not fit the chosen type.
- A variable with an initial value is never a constant when it is read later.

## Verification

The gate is `tests/source-semantics/check.ps1`. What it checks, how to run it
and the recorded result are in
[`tests/source-semantics/README.md`](tests/source-semantics/README.md).
