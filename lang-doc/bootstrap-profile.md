# The language subset the bootstrap accepts

The bootstrap is the VB6 program in [`../bootstrap/`](../bootstrap/README.md).
Its only job is to compile the UBE-written compiler in `../compiler/` for the
first time. It accepts only a small part of the language: the part that the
compiler's own source, and the library modules that source uses, are written
in.

This document lists that part and what the bootstrap rejects. It describes
the source in `bootstrap/src/`. It does not define the language and gives no
exceptions to it: the language is defined by
[`language-spec.md`](language-spec.md). The few places where the bootstrap
behaves differently from that definition are listed under
[Differences from the language definition](#differences-from-the-language-definition).

A form that the bootstrap does not accept is rejected with a diagnostic that
names the file, the line and the column. It is never compiled as a statement
that does nothing. The bootstrap stops at the first error. A failed build
leaves an earlier output file as it was.

The most common diagnostic codes for source text are:

| Code | Meaning |
|---|---|
| `E_LEXICAL` | A character or token is malformed. |
| `E_PARSE` | The syntax is wrong. |
| `E_UNSUPPORTED` | The form is recognised but is outside this subset. |
| `E_LIMIT` | A size limit of the bootstrap is reached. |

## Project and source files

- The input is a `.UBE` project file that lists `.bas` modules in order. The
  accepted project kinds are `Exe` and `Library`. The accepted keys are
  `Name`, `Kind`, `Startup`, `Source`, `Optimization` and `DebugInformation`.
  The keys `Resource`, `Reference`, `LibraryReference` and `StartupForm` are
  rejected with `E_UNSUPPORTED`. Details are in
  [`../bootstrap/README.md`](../bootstrap/README.md).
- Only standard modules (`.bas`) are accepted. Class modules and forms are
  not.
- Every module starts with `Attribute VB_Name = "Name"`, as VB6 writes it. The
  name must be the name the project loader found. A file without this line is
  rejected.
- Files are UTF-8. Outside comments and string literals only ASCII characters
  are accepted.
- A line ends with CR LF or with LF. A CR without LF is rejected.
- An `Exe` project has `Startup = "Main"` and exactly one `Main` in a module:
  `Sub Main()` or `Function Main() As Long`, without parameters. A `Library`
  project has no `Startup`, and a procedure named `Main` in it is an ordinary
  procedure.

## Words, names and numbers

- Comments start with `'`, or with `Rem` at the start of a statement.
- A line is continued with a space and `_` at its end. Statements on one line
  are separated with `:`.
- A name is made of ASCII letters, digits and `_`, starts with a letter or
  `_`, and has at most 128 characters. A name in brackets (`[name]`) holds 1
  to 128 printable ASCII characters. Other characters in a name are rejected.
- The words of the language, including those of forms the bootstrap does not
  accept (for example `String`, `Select`, `Empty`), cannot be used as names
  without brackets. A member name after a dot may be such a word.
- A number is a whole decimal number. It may end in `%` (`Integer`), `&`
  (`Long`) or `&&` (`LongLong`).
- `&H` and `&O` numbers are read by the scanner and the parser, but the
  semantic check rejects them.
- A number with a decimal point or an exponent, or one that ends in `!`, `#`
  or `@`, is rejected.
- A string literal is accepted only in an `Attribute` line.
- The character `#` is rejected. So there are no `#If` directives and no date
  literals.
- `Asm` at the start of a statement is rejected.

## Declarations

- `Option Explicit` or `Option Explicit On` may be written once, before the
  other declarations of a module. `Option Explicit Off` is rejected. No other
  `Option` statement is accepted.
- Every variable, constant, parameter, field and `Function` needs `As` and a
  type. A type character after a name (`Count&`) is not accepted.
- The types are `Boolean`, `Byte`, `Integer`, `Long`, `LongLong` and the name
  of a `Type`. The name of a `Type` may be qualified with dots. `String`,
  `Single`, `Double`, `Currency`, `Decimal`, `Date`, `Object`, `Variant`,
  `Any`, `IntPtr` and `UIntPtr` are rejected.
- In a module: variables (`Dim`, `Public`, `Private`, `Friend`, `Global`),
  `Const`, `Type … End Type`, `Sub` and `Function`. `Const`, `Type`, `Sub`
  and `Function` may have `Public`, `Private` or `Friend` before them. `Dim`
  cannot have one. `Global` is for a module variable only.
- In a procedure: `Dim` and `Const`. One statement may declare several names,
  each with its own `As`. Another statement may follow on the same line after
  `:`.
- A variable declaration cannot have a value.
- A `Const` needs a type and a value. Its type is one of the five scalar
  types. Its value may use numbers and constants declared earlier in the same
  procedure or module. A `Const` whose value uses a constant of another module
  is rejected. A statement may read a constant of another module.
- `Static` is not accepted.

### Records (`Type`)

- A `Type` has fields only, at least one. A field is a scalar type or another
  `Type`.
- Rejected: an array as a field, a value for a field, a `Type` that contains
  itself, and `Type Name As …` (a chosen representation).
- A whole record can be assigned, and compared with `=` and `<>` to a record
  of the same `Type`.

Details are in [`../bootstrap/AGGREGATES.md`](../bootstrap/AGGREGATES.md).

### Arrays

- An array has one dimension. More dimensions are rejected.
- `Name(upper)` and `Name(lower To upper)` declare a fixed array. The bounds
  must be constants. A lower bound that is left out is 0.
- `Name()` declares an array without a size. It starts empty. It gets its
  size from a library procedure bound to `array.tryresize`, or from the
  assignment of a whole array.
- The elements are scalars or records.
- A whole array can be assigned to an array with the same element type.
  Whole arrays cannot be compared.
- An array cannot be a `Const`.
- `ReDim` and `Erase` are not accepted.

Details are in [`../bootstrap/AGGREGATES.md`](../bootstrap/AGGREGATES.md) and
[`../bootstrap/DYNAMIC-STORAGE.md`](../bootstrap/DYNAMIC-STORAGE.md).

### Procedures

- `Sub` and `Function` in a module.
- A parameter is `ByVal` or `ByRef`; without either word it is `ByRef`. An
  array parameter is written `Name() As Type`, without bounds. A record or
  an array may be passed `ByVal`; the procedure then works on a copy.
- A `Function` returns a scalar. A record or an array as a result is rejected.
- A direct `ByRef` argument must be writable storage of exactly the declared
  type. An argument in its own parentheses is passed as a converted temporary
  copy; what the procedure writes to it is lost.
- Rejected: `Optional`, `ParamArray`, `Property`, `Declare`, `Enum`, `Event`
  and `Implements`.
- Procedures named `Module_Initialize` or `Module_Terminate` are rejected.

### `Intrinsic` procedures

An `Intrinsic Sub` or `Intrinsic Function` has no body. The line after its
header is `Attribute Name.UBE_Primitive = "role"`, where `Name` is the name of
the procedure. There must be exactly one such line, and the declaration must
have the exact signature of the role. A procedure does not get a role from
its name.

The roles the bootstrap knows:

| Group | Roles |
|---|---|
| Arrays and memory | `array.length`, `array.tryresize`, `array.trycopy`, `array.move`, `memory.copybytes` |
| Files | `file.tryopen`, `file.tryopenforwriting`, `file.trycreatenew`, `file.tryread`, `file.trywrite`, `file.tryflush`, `file.tryclose`, `file.trylength`, `file.tryidentity`, `file.tryfinalpath`, `file.tryopendirectory`, `file.trymove`, `file.trydelete`, `file.tryreplace`, `file.tryexchangenumber`, `file.tryexchangenumberstate` |
| Leases | `lease.tryacquire`, `lease.tryclose` |
| Paths and directories | `path.tryfullpath`, `path.trycompareordinal`, `path.trykind`, `directory.trycreate`, `directory.tryremove` |
| Processes | `process.trystart`, `process.trywait`, `process.tryterminate`, `process.tryclose` |
| System | `system.tryreadcommandline`, `system.trywritestandard`, `system.tryexecutablepath`, `system.trymonotonicmilliseconds`, `system.trylocalesign` |
| Threads | `thread.currentid`, `thread.wait`, `thread.requeststop`, `thread.isalive`, `thread.stoprequested`, `thread.yield` |
| Errors | `error.set` |

Any other role is rejected with `E_UNSUPPORTED`. The signatures are in
[`../bootstrap/SEMANTICS.md`](../bootstrap/SEMANTICS.md),
[`../bootstrap/COUNTED-BUFFERS.md`](../bootstrap/COUNTED-BUFFERS.md),
[`../bootstrap/DYNAMIC-STORAGE.md`](../bootstrap/DYNAMIC-STORAGE.md) and
[`../bootstrap/FILE-IO.md`](../bootstrap/FILE-IO.md).

## Expressions

An expression is made of whole numbers, `True`, `False`, names (also qualified
with a module name), calls with parentheses, array elements, fields,
parentheses, `CallNew` and the operators below. Each part is evaluated once,
from left to right.

The operators, from the one that binds least to the one that binds most:

| Operators | Notes |
|---|---|
| `Or` | Both sides are always evaluated. |
| `And` | Both sides are always evaluated. |
| `Not` | |
| `=`, `<>`, `<`, `>`, `<=`, `>=` | Two comparisons cannot be chained without parentheses. |
| `+`, `-` | |
| `Mod` | |
| `\` | |
| `*` | |
| `+` and `-` before a value | |

- `And` and `Or` on two `Boolean`s are logical. On two whole numbers they work
  on the bits. A `Boolean` with a whole number is rejected.
- `Not` of a `Boolean` gives the other `Boolean`. `Not` of a whole number
  turns its bits.
- Two `Boolean`s can be compared with `=` and `<>` only. `+` and `-` before a
  `Boolean` are rejected.
- `Not` written directly after a comparison or an arithmetic operator needs
  parentheses: `A = (Not B)`.
- `Mod`, `And` and `Or` need white space before and after them. `Not` needs
  white space after it only, so `(Not B)` is accepted.
- A name with three parts whose first part is both the name of the project
  and the name of a module is rejected with `E_UNSUPPORTED`.
- Rejected: `/`, `^`, `&`, `Xor`, `Eqv`, `Imp`, `Is`, `Like`, `TypeOf`, `New`,
  `Nothing`, `AddressOf`, named arguments (`name := value`) and text values.

## Statements

Accepted:

- Assignment, with or without `Let`, to a variable, an array element, a field
  or the name of the `Function` being run.
- A call: `Name arguments`, `Name(arguments)` in an expression, or
  `Call Name(arguments)`. Arguments are given by position.
- `If … Then … ElseIf … Else … End If`, and `If … Then … Else …` on one line.
  `ElseIf` needs the block form. A loop cannot start inside a one-line `If`.
- `Do … Loop`, with `While` or `Until` after `Do` or after `Loop`, or without
  a condition. A condition in both places is rejected.
- `While … Wend`.
- `For counter = start To end [Step step] … Next [counter]`. One `Next` may
  close several loops (`Next j, i`). The counter is a whole-number variable or
  field that can be written. An array element as the counter is rejected. An
  inner `For` cannot use the counter of a `For` around it. A counter named
  after `Next` must be the counter of that `For`.
- `Exit Do`, `Exit For`, `Exit Sub` and `Exit Function`. `Exit Do` and
  `Exit For` leave the nearest loop of that kind. `Exit Sub` and
  `Exit Function` must match the procedure they are in. `While … Wend` has
  no exit statement of its own.
- `Exit Loop` (section 3.12 of [`language-spec.md`](language-spec.md)) is not
  accepted by the bootstrap today. The parser rejects it with `E_PARSE`
  ("Exit must match the containing procedure"), inside a loop and outside
  one. The compiler's own source therefore does not use it.
- A label (`Name:`, or a line number at the start of a line) and `GoTo`. A
  label belongs to its procedure.
- `On Error GoTo label`, `On Error Resume Next` and `On Error GoTo 0`.
- `Err.Raise number` with one `Long` argument, reading `Err.Number`, and
  `Err.Clear`. These are bound to declarations that the bootstrap supplies. A
  module named `Err` in the project is used in their place, and then has only
  its own members. `Err.Raise` written directly in the `Main` of an `Exe`
  project is rejected.
- `CallNew Target(arguments)`, as a statement or as a value. It starts `Target`
  on a new thread. `Target` is the name of a `Sub` or `Function`. Arguments
  need parentheses; without arguments the parentheses may be left out. As a
  value it gives the `LongLong` number of the thread. Storage handed to the
  thread `ByRef`, and the copies made for `ByVal` records and arrays and for
  arguments in parentheses, stay valid until the thread has been cleaned up.

Rejected: `For Each` (the parser reads it; the semantic check rejects it),
`Select Case`, `With`, `GoSub`, `Return`, `On … GoTo`, `On … GoSub`, `Resume`,
`Set`, `SyncLock`, `Stop`, the file statements (`Open`, `Close`, `Print #`,
`Input #`, `Line Input #`, `Write #`, `Get`, `Put`, `Seek` and the others),
other members of `Err`, and every other statement not listed above.

What the compiled program does when a statement, a condition or a loop header
fails is described in [`../bootstrap/LOWERING.md`](../bootstrap/LOWERING.md).
For the forms accepted here it follows section 3.4 of
[`language-spec.md`](language-spec.md), with one exception: an `On Error`
statement does not clear `Err` (see the table below).

## Differences from the language definition

The bootstrap gives a number and a result another kind than sections 3.10 and
3.11 of [`language-spec.md`](language-spec.md) do. The compiler's own source is
written so that it means the same under both rules.

| Subject | The bootstrap |
|---|---|
| A whole number without a type character | Takes the kind of the place it is going to when that is a whole-number kind, otherwise `Long`. When it does not fit, it takes the next wider kind: `Byte`, `Integer`, `Long`, `LongLong`. |
| `+`, `-`, `*`, `\`, `Mod`, `And`, `Or` on two whole numbers | Work in the wider kind of the two values: `Integer`, `Long` or `LongLong`. Two `Byte`s are worked on as `Integer`s, and two `Integer`s as `Integer`s. |
| `+`, `-` and `Not` before a `Byte` | Give an `Integer`. |
| A result of constants that does not fit its kind | Is rejected when the program is built. It is not given a wider kind. |
| A `Boolean` given to a `Byte` | The range 0 to 255 is checked, so `True` (-1) does not fit: error 6 when the statement runs, or a rejection when the program is built if the value is a constant. VB6 gives 255. |
| Declarations | Need `As`; type characters on names are not accepted (see section 6 of `language-spec.md`). |
| An `On Error` statement | Sets the handler only. It does not clear `Err` (section 3.4 says it does). |
| Whole records | Can be compared with `=` and `<>` when both have the same `Type`. Section 6 says that comparing whole `Type` values is not part of UBE. |
| A record or an array passed `ByVal` | Is accepted and passed as a copy. The argument must have exactly the `Type`, element type and rank of the parameter. VB6 does not accept these `ByVal`. |
| `Exit Loop` | Rejected (section 3.12 defines it). |

Other conversions: `False` becomes 0 and `True` becomes -1; zero becomes
`False` and any other number `True`. A value given to a narrower whole-number
kind is checked against the range of that kind. A constant division by zero is
rejected when the program is built. Details are in
[`../bootstrap/SEMANTICS.md`](../bootstrap/SEMANTICS.md).

The emitter also has a rejection for a possible initialisation cycle between
modules. It cannot occur now, because a variable declaration has no value.

## Limits

The bootstrap has fixed limits on the size of its input and of the program it
builds. They are limits of this tool, not of the language. They are listed in
[`../bootstrap/README.md`](../bootstrap/README.md) (files, tokens, syntax
nodes, nesting), [`../bootstrap/SEMANTICS.md`](../bootstrap/SEMANTICS.md)
(symbols, expression depth), [`../bootstrap/AGGREGATES.md`](../bootstrap/AGGREGATES.md)
(records and arrays) and [`../bootstrap/LOWERING.md`](../bootstrap/LOWERING.md)
(procedure frames, parameters, call depth).

## Tests

These gates under `../bootstrap/tests/` run the bootstrap on source text. Each
`README.md` there gives the command and the recorded results; older results
are in [`../bootstrap/RECORDS.md`](../bootstrap/RECORDS.md).

| Gate | Checks |
|---|---|
| `project-loading` | Project files, module headers, paths, UTF-8, rejected keys. |
| `source-parsing` | Syntax trees, source positions, rejected and malformed syntax, parser limits. |
| `source-semantics` | Names, visibility, signatures, `ByRef` rules, labels, constants, `Main`. |
| `native-compilation` | Compiled programs: error flow, calls between modules, checked failures. |
| `integer-types` | `Byte`, `Integer` and `LongLong` storage and conversions. |
| `integer-operations` | `*`, `\` and `Mod`, overflow and division by zero. |
| `dynamic-storage` | Arrays without a size, resizing and whole-array assignment. |
| `file-io` | The file roles. |
| `source-scanning` | Loops, `Or`, `Not`, subtraction, failed conditions; the compiler's scanner as a test program. |

## The UBE-written compiler

The UBE-written compiler accepts much more than the bootstrap. What it
accepts is recorded with each feature, not here:

| Subject | Record |
|---|---|
| The VB6 statements, in one table | [`../compiler/VB6-STATEMENTS.md`](../compiler/VB6-STATEMENTS.md) |
| Kinds of numbers and of results | [`number-kinds`](../compiler/tests/number-kinds/README.md) |
| Text read as a number | [`text-number`](../compiler/tests/text-number/README.md) |
| A number written as text | [`number-text`](../compiler/tests/number-text/README.md) |
| Conversion functions | [`conversion-functions`](../compiler/tests/conversion-functions/README.md) |
| `Single` and `Double`; storage limits of the compiler | [`../compiler/FLOATING-POINT.md`](../compiler/FLOATING-POINT.md) |
| `String` | [`../std-lib/TEXT.md`](../std-lib/TEXT.md), [`managed-text` tests](../runtime/tests/managed-text/README.md) |
| `Variant` | [`variant-values`](../compiler/tests/variant-values/README.md), [`variant-operators`](../compiler/tests/variant-operators/README.md), [`untyped-declarations`](../compiler/tests/untyped-declarations/README.md) |
| Type characters, `Const` without a type | [`type-characters`](../compiler/tests/type-characters/README.md) |
| Loops, `For Each`, `SyncLock` | [`../compiler/LOOP-CONTROL.md`](../compiler/LOOP-CONTROL.md) |
| Classes and objects | [`../compiler/CLASS-MEMBERS.md`](../compiler/CLASS-MEMBERS.md) |
| `CallNew` and threads | [`../compiler/CONCURRENCY.md`](../compiler/CONCURRENCY.md) |
| `#If`, `#Const` and `IS_IN_IDE` | [`../compiler/IDE-CONTEXT.md`](../compiler/IDE-CONTEXT.md), [`conditional-compilation` tests](../compiler/tests/conditional-compilation/expression-README.md) |
| `Select Case` | [`select-case`](../compiler/tests/select-case/README.md) |
| `With` | [`with`](../compiler/tests/with/README.md) |
| `Enum` | [`enum`](../compiler/tests/enum/README.md) |
| `Optional`, `IsMissing` | [`optional`](../compiler/tests/optional/README.md) |
| `ReDim`, `Erase` | [`redim`](../compiler/tests/redim/README.md) |
| `Property` | [`property`](../compiler/tests/property/README.md) |
| `Declare` | [`declare`](../compiler/tests/declare/README.md) |
| `GoSub`, `Return` | [`gosub`](../compiler/tests/gosub/README.md) |
| `On … GoTo`, `On … GoSub` | [`on-goto`](../compiler/tests/on-goto/README.md) |
| File statements | [`numbered-files`](../compiler/tests/numbered-files/README.md) |
| Forms removed from the compiler (`IsNot`, `Exit While`, `Dim x As T = value`, and `Exit Loop`, which is to be put back) | [`non-vb6-forms`](../compiler/tests/non-vb6-forms/README.md) |

The facts below about the UBE-written compiler are not yet stated in those
records. They stay here until they are moved there.

- **Conditional compilation.** `#Const` and nested `#If`, `#ElseIf`, `#Else`
  and `#End If` are worked out before the source is parsed. A constant of a
  file is visible after its `#Const` line and cannot give a new value to a
  symbol supplied from outside. Text in a branch that is not chosen is
  ignored, but directives inside it must still balance. The tokens that are
  kept, and the diagnostics, keep the byte, UTF-16, line and column positions
  of the original file. A directive expression may use `Boolean`, whole
  decimal, finite `Single` and `Double`, and `String` constants; a number is
  read as in ordinary source, so `&H` and `&O` forms are accepted. `Date`,
  `Currency`, `Decimal` and general `Variant` expressions are not accepted
  there.
- **`For Each` over an array.** The array has one dimension and the control
  variable is a writable `Variant`. The expression after `In` is evaluated
  once. The loop keeps the storage the array had when the loop began, also
  when the array is replaced or resized inside the loop. It sees values
  written to that storage; it does not work on a copy of the elements.
  `For Each` over a collection object is not accepted.
- **Values in a `Variant`.** A `Variant` keeps the exact kind of a scalar,
  its own copy of a record, and the identity of an object. Conversions to and
  from the accepted `Boolean`, whole-number, `Single`, `Double`, `String`,
  record and object values are checked. `Empty` is neutral. A conversion that
  fails leaves the destination unchanged.
- **A negative zero** of a `Single` or `Double` is written as `0` when the
  number becomes text.
- **File size.** A source file or project file may hold at most
  2,147,483,646 bytes.
