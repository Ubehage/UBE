# UBE language details

The language is defined by [`language-spec.md`](language-spec.md): UBE is Visual
Basic 6 plus the additions listed there. This document holds details of those
additions that `language-spec.md` does not state. It never describes VB6
behaviour.

Nothing in this document is built. The earlier compiler, its library and its
tests were removed on 2026-12-06 (Git tag `old-compiler-final`). Where a
section says what the earlier compiler did, that is a record of it, not a
rule of UBE. The new compiler builds these details as
`../project-docs/Target-Design.md` describes.

Other details have their own documents:

| Subject | Document |
|---|---|
| Kinds of numbers, arithmetic and conversions | [`conversion-table.md`](conversion-table.md) |
| Project files | [`project-files.md`](project-files.md) |
| Run-time errors | [`error-handling.md`](error-handling.md) |
| Threads, `CallNew` and `SyncLock` | [`threading.md`](threading.md) |
| Memory | [`managed-memory.md`](managed-memory.md) |
| Calling external libraries | [`foreign-abi.md`](foreign-abi.md) |

A refused program is reported with three numbers: operation, code and reason.
They are written here as, for example, 8/2/33.

## 1. Source text

`language-spec.md` section 4 says a source file may be saved as UTF-8 as well as
in a Windows code page.

| Rule | Earlier compiler |
|---|---|
| A source file is UTF-8. It may start with a byte-order mark. | Built |
| Bytes that are not valid UTF-8 are refused. | Built |
| A line ends with LF or with CR LF. A CR that is not followed by LF is refused. | Built |
| A control character other than tab is refused. So is the character with code 127. | Built |
| A source file in a Windows code page. | Not built |

A name is made of the letters `A` to `Z`, the digits and the underscore, and
does not start with a digit. Upper and lower case are the same letter. A name
has at most 128 characters. A character outside ASCII is accepted only inside
a text and inside a comment.

A name in square brackets (`[Name]`) may hold any printable ASCII character.
A closing bracket inside it is written twice (`]]`). It has 1 to 128
characters; an empty `[]` is refused.

The words UBE adds (`CallNew`, `SyncLock`, `Intrinsic`, `LongLong`, `Asm`) do
not stop a program from using the same word as its own name: the program's
declaration wins (`language-spec.md` section 3.14). The earlier compiler
refused these words as names, `[CallNew]` excepted, and also refused words VB6
allows as names.

A line continues on the next line when it ends with a space and `_`, as in
VB6. The earlier compiler also accepted a comment after the `_`, which VB6
refuses, and did not continue a comment that ends in ` _`, which VB6 does.
Both were faults.

One word, number or text has at most 4,096 UTF-16 units.

## 2. Numbers written in a program

`language-spec.md` section 3.3 adds `LongLong` with the type character `&&`.

| Written | Kind |
|---|---|
| `5%` | `Integer` |
| `5&` | `Long` |
| `5&&` | `LongLong` |
| `5!`, `1.5!` | `Single` |
| `5#`, `1.5#` | `Double` |

- `%`, `&` and `&&` may also follow hexadecimal and octal digits: `&HFF&&`.
- A type character belongs to the number only when it touches the number.
  `1&` is a `Long`. In `1 & x` the `&` joins two texts.
- `^` is never a type character. It is always the power operator.
- Inside a text, `"&&"` is two ordinary characters.
- `!` and `#` make a number without a fraction a `Single` or a `Double`: `1!`.

## 3. Types that VB6 does not have

| Type |
|---|
| `LongLong`, a 64-bit whole number |
| `LongPtr`, a whole number the size of a pointer |

`language-spec.md` section 4 says array bounds are 64-bit.

**Native types** (`language-spec.md` 3.5). A `Native Type` block may hold
these procedures with fixed names, each optional; the full rules are in
`../project-docs/Target-Design.md` section 3.3. Not built yet.

| Procedure | Called when |
|---|---|
| `Value_Copy(ByRef Source As T)` | a value is duplicated |
| `Value_Terminate()` | a value ends; must not fail |
| `Value_Read() As T` | a value is read from a variable, field or element; its result is the value read |
| `Value_Write(ByVal NewValue As T)` | instead of the plain store; it alone writes; an error it raises makes the statement fail |
| `Value_Lock()`, `Value_Unlock()` | around `For Each`, `With` on an element, an element passed `ByRef` |
| `Value_Target(ByVal ForWrite As Boolean) As LongPtr` | before a member is reached through the value |
| `Value_New(ByVal Element As ElementInfo)` | `New` and the first use of `As New` |
| `Value_Index1` … `Value_IndexN` | indexing: the address of the element |
| `Value_EnumFirst`, `Value_EnumNext` | `For Each` |
| `Value_ReDim`, `Value_Erase` | `ReDim`, `Erase` |
| `Value_ForeignIn`, `Value_ForeignOut`, `Value_ForeignResult` | a `Declare` call |
| `Value_Trace(ByVal Visit As LongPtr)` | the cycle collector |
| `Value_Invoke(…)` | a late-bound member call |
| `Value_Display() As String` | a debugger shows the value |

Block options: `Option Set`, `Option Element`, `Option Align 16`,
`Option Bits n`, `Option Size n`. A link (`language-spec.md` 3.1) is a value
of the library's `Link` type.

## 4. `Intrinsic` procedures

`language-spec.md` section 3.3 defines an `Intrinsic` procedure: a procedure
with no body, bound to an operation the compiler supplies. The operation is
called a *primitive*. The text that names it is called a *role*.

```vb
Public Intrinsic Function ByteStorageLength(ByRef Values() As Byte) As Long
Attribute ByteStorageLength.UBE_Primitive = "Array.Length"
End Function
```

The rules:

1. The declaration is `Intrinsic Function`, with `Public` or `Private` before
   it if wanted, in a standard module. It has a header, one `Attribute` line
   and `End Function`. It has no statements. The parser also reads
   `Intrinsic Sub`, but every role requires a `Function`, so an
   `Intrinsic Sub` is refused (3/5). In a class, `Intrinsic` is refused (3/42).
2. The `Attribute` line is
   `Attribute ProcedureName.UBE_Primitive = "Role"`. The name before the dot
   must be the name of the procedure. The role is one text.
3. Upper and lower case do not matter in the procedure name, in
   `UBE_Primitive` or in the role.
4. A procedure has exactly one such line. A procedure that is not `Intrinsic`
   has none.
5. The role decides the operation. The name of the procedure does not: the
   procedure may have any name.
6. Each role has one required signature: the kind of each parameter, `ByVal`
   or `ByRef`, and the kind of the result. A declaration with another
   signature is refused.
7. In a project that builds a program, a `Main` in the project's own standard
   modules cannot be an `Intrinsic` procedure.

The operations the compiler supplies are listed in
`../project-docs/Target-Design.md` section 2.5; the library will declare its
intrinsic procedures in `std-lib/src/portable/Machine.bas`. Not built yet. The
earlier compiler's roles (73, with their signatures and refusal numbers) are
in the Git tag `old-compiler-final` (`compiler/src/PrimitiveRoles.bas` and the
earlier version of this document); they are a record, not rules of UBE.

## 5. Where a program starts

`language-spec.md` section 3.9 says a program starts in `Main`, written as
`Sub Main()` or as `Function Main() As Long`. The details:

- `Main` is a procedure of a standard module of the project itself. A `Main`
  in the standard library is an ordinary procedure.
- `Main` has no parameters.
- The result of `Function Main` is the exit code of the process.
- A project that builds a library has no `Main` rule.

Refused in a project that builds a program:

- No `Main`.
- More than one `Main`.
- A `Main` with parameters, or a `Function Main` whose result is not a `Long`.
- An `Intrinsic` or `Declare` procedure named `Main`.

## 6. Conditional compilation

`#Const`, `#If`, `#ElseIf`, `#Else` and `#End If` (also written `#EndIf`) are
VB6's. What VB6 does was measured (`../compiler/vb6-measurements/CONTROL-AND-SOURCE.md`,
"Conditional compilation"); these are the details:

- The lines are chosen before the source is read as statements. A part that is
  not chosen stays in the file as left-out text, so line numbers in messages
  stay right, and nothing in it is reported, except its `#` lines.
- A `#` line is a directive only when it is written exactly in a directive's
  form, a comment after it allowed. Any other `#` line is left out with its
  part, or is an ordinary line (a syntax error) in a chosen part, as in VB6.
- Every `#If`, `#ElseIf` and `#Const` is worked out, also in a part that is not
  chosen, and a `#Const` takes effect there too, as in VB6.
- An `Asm` block takes in every line up to its `End Asm`, `#` lines included.
- A `#Const` name belongs to its file and is known from its line on. A second
  `#Const` with the same name is refused ("Duplicate definition").
- A condition is any expression of the language without a call, worked out by
  the constant folder (`^`, `Like`, dates and text included), and converted to
  a `Boolean` as VB6 converts: `#If 1 Then` and `#If "True" Then` choose their
  part; `#If "abc" Then` is "Type mismatch". It follows the module's `Option
  Compare`. Numbers, text and dates written in the line are constants; a
  `#Const` name, a project constant and a name the compiler supplies are held as
  in a `Variant`, and so is a name nobody defined, which is the `Integer` 0. So
  `"5" = 5` is True, `UNDEFINED = "0"` is True and `UNDEFINED = ""` False, as in
  VB6. A result that is too large for its kind widens (`language-spec.md`
  section 3.10: `32767 + 1` is 32768, where VB6 says "Overflow").
- A project's `ConditionalConstants` key names constants for every file of the
  project (`project-files.md`), as VB6's Conditional Compilation Arguments; a
  `#Const` of the same name hides one.
- The compiler supplies, as `Integer`s: `Win16` 0 and `Win32` 1 (VB6's values),
  and for the 64-bit x64 target `Win64` 1, `TargetX64` 1 and `TargetArm64` 0
  (`../project-docs/Target-Design.md` section 4.1); and `IS_IN_IDE` below.
- Three of these were Claude's decisions, approved by the owner on 2026-12-07 ("I
  approve the 3 decisions."): the `ConditionalConstants` key; `Win64` as 1; and
  reporting a `#If` left open at its own line, and a `#` line that is no
  directive at its own line (VB6 reports only the end of the file or the
  `#End If` that follows). The owner approved the undefined name as the
  `Integer` 0, as VB6 has it, on the same day: "That is also approved".
- Not built yet: a call in `#Const` (VB6 works out `#Const X = Len("a")`), and
  text compared under `Option Compare Text`; both are reported as not built yet.
- The earlier compiler also accepted `AndAlso` and `OrElse` here, with
  short-circuit. They are not part of UBE.

### `IS_IN_IDE`

`IS_IN_IDE` is a `Boolean` constant that the compiler supplies. It is `False`
in a program built to run by itself and `True` in a program built to run
under the UBE IDE.

- It can be read in ordinary code and in `#If`.
- The value belongs to one build. Which build is made is chosen on the command
  line of the compiler.
- A program cannot assign to it. A program's own declaration of a name
  `IS_IN_IDE` hides it (`language-spec.md` section 3.14).
- It does not depend on the optimization level or on debug information.

The earlier compiler's record, with the rules for starting such a program, is
`compiler/IDE-CONTEXT.md` in the Git tag `old-compiler-final`.

## 7. Inline assembly

`language-spec.md` section 3.7 defines the block `Asm … End Asm`, `Asm Sub`
and `Asm Function`, and their rules (designed 2026-12-06; full rules in
`../project-docs/Target-Design.md` section 4; not built yet). The earlier
compiler only found the block:

- `Asm` and `End Asm` each stand alone on a line. A comment may follow.
- The lines between them are not read as UBE source. A `#` line inside a block
  is not a conditional-compilation line. `#If` around a block keeps or drops
  the whole block.
- A block was then refused as not supported (3/1).
- An `Asm` without `End Asm` is refused (2/5).

## 8. A `ByRef` argument that is an element of an array

A procedure may resize, erase or replace an array while one of its `ByRef`
parameters is an element of that array. In UBE the resize is done, and the
parameter stays attached to the element as it was before:

- The old element is kept alive until the call ends.
- A value written through the parameter does not reach the new array, also
  when the new array has an element with the same index.
- A parameter that is the whole array sees the new array.
- The same holds for the place an assignment is going to: `A(i) = F()` stores
  into the element chosen before `F` ran.

The earlier record is `bootstrap/DYNAMIC-STORAGE.md` in the Git tag
`old-compiler-final`. The decision register lists the rule as B17: it is
said to be the owner's choice of 2026-11-10, without his words.

## 9. `Exit Loop`

`language-spec.md` section 3.12 defines `Exit Loop`. The details:

- It leaves every loop it is inside in its procedure, and only those. A loop
  in a calling procedure, or in another call of the same procedure in a
  recursion, is not left.
- `Exit Loop` outside every loop is refused when the program is built.
- No further statement of a loop body runs, no counter is stepped and no loop
  condition is tested on the way out.
- A block that is not a loop and lies around the outermost loop stays open:
  execution continues inside it, after that loop.
- A `SyncLock` block that is left on the way out releases its lock, and the
  array kept by a `For Each` that is left is released. Variables keep their
  values.
- Files and other things the program opened itself are not closed.
- `Exit Loop` is not an error.
- `Exit For` and `Exit Do` still leave the nearest loop of their kind.

Not built yet. The earlier compiler built it and removed it on 2026-12-01 in
commit 9792834; its record is `compiler/LOOP-CONTROL.md` in the Git tag
`old-compiler-final`.

## 10. Order of evaluation

The order is defined in `language-spec.md` section 3.13: left to right, each
part once, with three cases where UBE follows VB6. Not built yet.

## Where the earlier compiler differed from VB6

These were faults, not rules. The full list, measured against VB6 on
2026-12-05, is in `compiler/Roadmap.md` in the Git tag `old-compiler-final`.
Some it refused:

| VB6 accepts | Earlier compiler |
|---|---|
| `a = b = c` (comparisons in a row) | refused, 2/13 (`SourceParser.ParseExpression`) |
| `Not` after an operator that binds more tightly than `Not`: `a + Not b`, `If a = Not b Then` (after `And`, `Or` it is accepted) | refused, 2/12 |
| `Global Const` | refused, 3/1 |
| Procedures named `Module_Initialize` or `Module_Terminate` | refused, 0/8/50 (`NativePlanning`) |
| `Attribute` lines in a procedure other than `UBE_Primitive`, such as `VB_Description` | refused, 3/25 |
| A `D` exponent in a number (`1D5`) | refused |
| A source file outside the project's folder | refused (`project-files.md`) |

## Unsorted: needs the owner or a check against the compiler

- `Sub Main` gives the exit code 0. Stated by the earlier specification; not
  checked against the compiler for this document.
- A `Static` variable that is first used by two threads at once. The earlier
  rules: one thread creates the value and the others wait for it; a creation
  that failed is tried again at a later use; a waiting thread that is asked to
  stop gets an error and does not wait further. They are entries B10 and B12
  of the decision register, without the owner's words. They were written for
  declarations with a value (`Static x As T = value`), which are not part of
  UBE. Not built yet.
- A form that is unloaded while its own procedures still run. The earlier
  text: those procedures finish, no new one starts, and the variables that
  refer to the form become `Nothing` after the last one returns. That rule is
  withdrawn: forms behave as in VB6 (`language-spec.md` section 5, owner,
  2026-12-06). Forms are not built.
- The `.UBG` and `.UBR` file layouts of the earlier documents are kept in
  [`project-files.md`](project-files.md) under "Not built yet". Nothing reads
  these files, and the layouts are not the owner's.
