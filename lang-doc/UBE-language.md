# The UBE language

**Status:** first version, written by Claude on 2026-11-30 at the owner's
request, to replace the specification documents written earlier. It is short on
purpose. It is not "frozen"; it changes when the owner decides something.

The older documents in this folder (`language-spec.md`, `language-definition.md`,
`grammar/ube.ebnf` and the focused contracts) were audited on 2026-11-30 and
found unreliable; see
[`../project-docs/Specification-Audit.md`](../project-docs/Specification-Audit.md).
Until each is rewritten or removed, **this document wins wherever they
disagree with it.**

## 1. What UBE is

UBE is Visual Basic 6, compiled to native 64-bit code, with six additions:
self-referencing types, multithreading, what it needs to compile itself, silent
errors, extensible native types, and inline assembly.

The owner also pointed to the list he wrote in the root `README.md` under
"How is UBE different from VB6?" as his own, on 2026-11-30: "I think the most
profound changes to Visual Basic that I introduced, is listed in the Readme
under differences from VB6." That list is the authority for this document:

- **A minimal compiler core.** "UBE's compiler is designed to understand only
  the essential building blocks of the language. Much of the higher-level
  functionality is implemented in a separate standard library."
- **Extensible native types.** "UBE aims to allow developers to define their
  own native data types, including their memory representation and how values
  are initialized, accessed and destroyed."
- **Modern compilation.** "UBE uses LLVM as its backend."
- **Strict declarations, friendly conversions.** "Variables must be explicitly
  declared and types are checked, but the runtime still supports convenient
  automatic conversions where they make sense."
- **A different approach to runtime errors.** "A failing call reports FAIL and
  records error information. By default, the caller skips the failed statement;
  an enabled handler can redirect execution. Err.Raise exits the raising
  procedure immediately, so it must perform its own resource cleanup
  beforehand."

The owner's words, 2026-11-30:

> I did mandate some changes that go beyond VB6's scope and normal behavior.
> Basically, my new additions were self-referencing controls and multithreading.
> And then whatever VB needs of extended functionality to be able to compile
> itself.

## 2. The rule

1. **If VB6 defines it, UBE does it the way VB6 does.** Syntax, statements,
   types, operators, conversions, objects, forms and error handling. A valid VB6
   source file is a valid UBE source file.
2. **UBE differs from VB6 only where this document says so.** Every difference
   is listed in sections 3 to 5, with the reason for it.
3. **A statement belongs in the language only if it is a VB6 language
   statement.** What VB6 provides as a method of an object, or in its library,
   is not grammar. `Print`, `Spc` and `Tab` are methods of objects such as
   `Debug`, forms and printers, not free-standing statements.
4. **Nothing is added because it exists in VB.NET or another language.**

When this document is silent, rule 1 applies. No other document may narrow it.

## 3. The owner's additions

### 3.1 Self-referencing types

A `Type` may contain a field of its own type, directly or through other types.
VB6 rejects this; UBE must support it. Owner, 2026-11-30: "A type that contains
itself (self-referencing and cross-referencing) is mandated by me."

How such a value is created, tested for "nothing there", copied and freed is
**not designed yet**. The earlier text (memory allocated by merely reading a
field, no way to find the end of a list, the whole chain copied on every
assignment) is not adopted. This is designed with the owner before it is built.

### 3.2 Multithreading

A program may run several threads. VB6 has none, so everything here is new and
is kept as small as possible:

- `CallNew Procedure(arguments)` starts a procedure on a new thread.
- `SyncLock object … End SyncLock` lets one thread at a time run a block.
- Waiting for a thread, asking it to stop, and other tools are library
  procedures, not grammar. Yes/no answers from them are `Boolean`.
- A missing lock can give a wrong answer but must never crash the program.

`CallNew` and `SyncLock` are the words the compiler implements today. They stay
unless the owner prefers others.

### 3.3 What the language needs to compile its own compiler

Only what the compiler and the standard library really use:

- **`LongLong`**, a 64-bit integer, with the literal suffix `&&`.
- **`LongPtr`**, an integer the size of a pointer, as in 64-bit VBA.
- **`Intrinsic` procedures**: a procedure declared in the standard library with
  no body, bound to an operation the compiler supplies. They exist so that the
  library can be written in UBE. Ordinary programs do not need them.

### 3.4 Silent errors

Owner, 2026-11-30: "that was also one of my suggestions: Errors happen in
silence and only returns a failcode; some constant that cannot be mistaken for
anything else."

And, asked what happens when `CLng("abc")` fails inside a function:

> In the above example, nothing happens. It will execute as if "On Error Resume
> Next" was active. The function that fails (in this case CLng), is responsible
> for reporting the error. When Err.Raise is called, the procedure should exit
> immediately and return control to the calling procedure. The failing procedure
> returns a FAIL-constant (or nothing if it is a regular Sub), and error
> information is recorded in Err.

The rules:

1. A run-time error never shows a message and never stops the program.
2. Every procedure runs as if `On Error Resume Next` were active. When a
   statement fails, the rest of that statement is abandoned and execution
   continues with the next statement of the same procedure.
3. The procedure that detects a failure reports it by calling `Err.Raise`.
   `Err.Raise` records the error in `Err`, leaves that procedure immediately and
   returns control to its caller.
4. A `Function` that fails returns FAIL, a value that cannot be mistaken for a
   real result. A `Sub` that fails returns nothing. The caller's statement that
   made the call is the one that fails (rule 2 then applies to it).
5. A procedure does not fail merely because one of its statements failed. To
   pass a failure on to its own caller, it calls `Err.Raise` itself.

In the example, `CLng` raises; the assignment `Number = CLng(Text)` is
abandoned, so `Number` keeps its value; `ReadAge` carries on and returns
normally. `Main` learns of the failure only by looking at `Err`.

`On Error GoTo label` remains available: with it, a failed statement jumps to
the label instead of continuing with the next statement.

This is what the compiler implements today.

#### `WasError`

Owner, 2026-11-30:

> I want to also introduce `WasError`, a statement that returns True if there
> was an error that has not yet been handled. Meaning, if Err contains
> information about a recent error. It only reports True once. After that, it
> considers that error to be handled regardless of information in Err. Until a
> new error is raised. Even if its the same errorcode.

`WasError` is a `Boolean` value that a program can test:

```vb
Number = CLng(Text)
If WasError Then
    ' Text was not a number. Err holds the details.
End If
```

The rules:

1. Every error that is recorded in `Err` also marks itself as not yet handled.
2. `WasError` is `True` if an error is marked as not yet handled, and reading it
   removes the mark. The next read is `False`.
3. Reading `WasError` does not change `Err`. The error's number and description
   stay available.
4. A new error sets the mark again, even if it has the same error number.
5. `Err.Clear` also removes the mark.
6. Like `Err`, the mark belongs to one thread.

Not implemented yet.

### 3.5 Extensible native types

A programmer can define a new native data type: what it looks like in memory,
and what happens when a value of it is created, read, written and destroyed.
The standard library uses the same means to define types that the compiler does
not need to know about. This is what keeps the compiler core minimal.

**Not designed yet.** Two pieces of the earlier specification were attempts at
it and are not adopted as they stand:

- `Type Name As Byte … End Type` gives a type a chosen representation, but
  offers no control over creating, reading, writing or destroying a value. The
  compiler implements part of it.
- "Variable hooks" (`On Get`, `On Set`) attach procedures to reads and writes of
  one variable rather than of a type. Nothing implements them.

The design is made with the owner before anything more is built on either.

### 3.6 Strict declarations, friendly conversions

Every variable must be declared; `Option Explicit` cannot be switched off.
Types are checked. Conversions between types are VB6's: a number assigned to a
`String` becomes text, text assigned to a number is converted, and so on.

### 3.7 Inline assembly

Owner, 2026-11-30: "I just remember: Inline assembly too, obviously :)"

A procedure may contain machine instructions written as assembly text:

```vb
Asm
    ' assembly instructions
End Asm
```

The text between `Asm` and `End Asm` is not UBE source and is not parsed as
such. **Not designed yet:** which assembly dialect is accepted on each target,
how the block reads and writes UBE variables, and what a block may not do.
Assembly is by nature specific to one processor, so code that uses it is not
portable. Nothing implements it today.

### 3.8 One function for `Left` and `Left$`

A function may be called with or without its type character: `Left` and `Left$`
are the same function. The library therefore holds one of each such function,
returning a `String`, and VB6's ordinary conversions give the caller the type
it needs (`Count = Left("12345", 2)` stores 12).

This replaces the owner's earlier idea of an `Adaptive Function` keyword, which
had the same aim: "an easy fix to making identical functions like Left, Left$
and similar." Claude recommended this smaller rule instead and the owner
approved it on 2026-11-30: "I approve your feedback." `Adaptive` is not part of
UBE.

### 3.9 A program starts in `Main`

A UBE program always starts in `Main`, written as `Sub Main()` or as
`Function Main() As Long`. A UBE project cannot name a form as its start, as a
VB6 project can.

For an older project that starts in a form, the IDE adds the `Main` that shows
that form, so the project keeps working. The language itself knows only `Main`.

The owner's words, 2026-11-30: "Application entry point is always Main. It can
be `Sub Main()` or `Function Main() As Long`. Support for starting in a form
will be added automatically by the IDE, for compatibility with older projects.
Native UBE projects only start in Main."

The compiler already works this way (`DeclarationBinder.SelectEntry`). The
`StartupForm` project key described in `project-files.md` comes from the
earlier documents and must be checked against this rule when the IDE is built.

### 3.10 A constant expression is not held to the kind of its numbers

In VB6 the arithmetic on numbers written in a program is done in the kind of
those numbers, so `Const Number As Long = 30000 + 30000` is error 6: two
`Integer`s are added as an `Integer`, although the result is going to a
`Long`.

In UBE a result that is worked out when the program is built, from numbers
written in the program and from constants, takes the kind VB6 gives it when it
fits that kind, and otherwise the next wider kind that holds it: `Byte`,
`Integer`, `Long`, `LongLong`, and `Single`, `Double`.

```vb
Const Number As Long = 30000 + 30000   ' 60000
Const Day As Long = 24 * 60 * 60       ' 86400
Const Big As LongLong = 65536 * 65536  ' 4294967296
```

This holds for `+`, `-`, `*`, `\` and the minus sign. What the result
is given to still sets its limit: `Const Small As Integer = 30000 + 30000`
is refused, and so is a whole number outside a `LongLong`. Arithmetic on
variables is not widened this way: section 3.11 gives its kind, and a result
that does not fit that kind is error 6 when the statement runs.

The owner's words, 2026-12-03: "Let constant expressions be whatever the user
want them to be; within their limits obviously."

### 3.11 Whole-number arithmetic works in 32 bits at least

In VB6 two `Integer`s are added as an `Integer` and two `Byte`s as a `Byte`,
so `i * 1000` with an `Integer` of 30000 is error 6 even when the result is
going to a `Long`.

In UBE `+`, `-`, `*`, `\`, `Mod` and the minus sign before a value work as a
`Long` when VB6 would work as a `Byte` or an `Integer`. Only storing the
result in a narrower variable can fail.

```vb
Dim i As Integer, l As Long, b As Byte
i = 30000
l = i * 1000     ' 30000000; error 6 in VB6
l = i + i        ' 60000; error 6 in VB6
i = i + i        ' error 6: 60000 does not fit an Integer
b = 200
l = b + b        ' 400; error 6 in VB6
```

Everything else is as in VB6: two `Long`s are added as a `Long` and a result
that does not fit is error 6; `And`, `Or` and `Not` keep the kind of their
values (`Not` of a `Byte` is a `Byte`); a number written in a program keeps
its kind (`5` is an `Integer`, `&HFFFF` is -1).

The owner's words, 2026-12-03: "VB6 had a tendency to assume that everything
that wasn't type-defined was an Integer. That also extended to arithmetic
operations and even Mod. It put so many artificial limitations on what should
have been 32bit. We must avoid such behavior."

## 4. Differences that follow from being 64-bit and native

- The compiler understands only the essential building blocks. Everything else,
  including the functions VB6 programmers know as built in, is standard-library
  code written in UBE.
- Code is generated through LLVM.

- Pointers, handles and array bounds are 64-bit.
- There is no VB runtime DLL. Library code is compiled into the program.
- Source files may be saved as UTF-8 as well as in a Windows code page.
- Binary compatibility with ActiveX and COM components is not promised.
- Project files are `.UBE` (project), `.UBG` (group) and `.UBR` (binary
  resources). Source files keep their VB6 extensions and their VB6 headers
  (`Attribute VB_Name`, `VERSION 1.0 CLASS`). No other header is required.

## 5. Differences in form behaviour, decided by the owner

- After `Unload`, every variable that refers to the unloaded form becomes
  `Nothing`. (VB6 leaves them referring to the form object.)
- `Form.Show` always works and loads the form automatically, as in VB6.

## 6. What VB6 behaviour means for things the earlier documents changed

These follow from rule 1. They are listed because the earlier documents said
otherwise.

| Topic | UBE, as VB6 |
|---|---|
| Declarations | `Option Explicit` is always on. Beyond that, VB6 forms are valid: `Dim s$`, `Const MAX = 10`, type-declaration characters |
| Library names | `Mid$`, `Left$`, `Chr$` and the rest exist under their VB6 names |
| Strings | `&` and `+` both join strings; a `String` is a value you can change with `Mid(...) =` |
| Dates | A `Date` is a number of days; `Now + 1` and date differences work; `#10/13/2026#` is a date literal |
| Conversions | VB6's implicit conversions, including regional settings where VB6 uses them |
| Arithmetic | VB6 result types and overflow behaviour |
| Enums | `Long` |
| Procedures | `Optional` without a default; `IsMissing`; `ParamArray`; passing an expression to a `ByRef` parameter passes a temporary |
| Properties | Each of `Get`, `Let`, `Set` may have its own visibility; default properties work (`Text1 = "abc"`) |
| Objects | `Class_Initialize` and `Class_Terminate`; `Class_Terminate` runs as soon as the last reference is gone; `As New` creates on first use; late binding on `Object` |
| Interfaces | A class module used with `Implements`, with members named `IName_Member` |
| API calls | `Declare` in any module, `ByVal` at the call site, `AddressOf`, `As Any`, `Err.LastDllError` |
| Files | The VB6 file statements, including `Print #` for writing text to a file |
| Control flow | Everything VB6 has, including `GoSub`, `On … GoTo`, line numbers and `While … Wend` |

Not part of UBE, because they are not VB6 and are not among the owner's
additions: `Interface … End Interface`, `AndAlso`, `OrElse`, `IsNot`,
`Exit Loop`, `Exit While`, `Dim x As T = value`, variable hooks (`On Get`,
`On Set`), `Module_Initialize`, a start-up form that loads before `Main`,
`Export`, `Inline`, `ForceInline`, the `Default` keyword, `Bytecode`,
`IntPtr`, `UIntPtr`, `Enum … As`, the `UBE SOURCE` file header,
`.UBL` files, and comparing whole `Type` values with `=`.

`Inline` and `ForceInline` were discussed with the owner on 2026-11-30. His aim
was "functions that are incorporated directly into the caller and thus is
technically not a called function." The compiler does this by itself where it
pays, so no keyword is needed; the owner agreed: "Your recommendation is
sound." Where the language needs a guarantee, as for the accessors of
extensible native types, the compiler gives it without being asked.

`Bytecode` was the owner's own idea and he withdrew it on 2026-11-30: "It is
not Basic, not in any meaningful way. People who want to play with that, can do
it manually with advanced coding."

The compiler once accepted `IsNot`, `Exit Loop`, `Exit While`,
`Dim x As T = value` and the `UBE SOURCE` header. They were removed from it on
2026-11-30 and 2026-12-01; the record is
`../compiler/tests/non-vb6-forms/README.md`. Anything else in the list that the
compiler still accepts is removed as it is brought in line with this document.

## 7. Memory

Memory is managed for the programmer, as in VB6: strings, arrays and objects
are freed automatically, and an object's `Class_Terminate` runs as soon as
nothing refers to it. In addition, objects that only refer to each other are
cleaned up instead of leaking. How the runtime does this is not part of the
language.

## 8. Open points

Kept short. Each needs one answer from the owner.

1. **The design of self-referencing types** (section 3.1).
2. **The design of extensible native types** (section 3.5).
3. **The design of inline assembly** (section 3.7).

Details of the error rules that follow VB6 unless the owner says otherwise:
when `Err` is cleared, the members of `Err`, `Resume`, and the `Error`
statement.

## 9. What happens next

1. This document is extended only where UBE differs from VB6. It never
   re-describes VB6.
2. The grammar is rewritten as the VB6 grammar plus the additions in section 3.
   A first version is [`grammar/language.ebnf`](grammar/language.ebnf). It was
   written from knowledge of VB6 and has not yet been checked against real VB6
   source or by a tool.
3. The older documents are removed or reduced to implementation notes, one at a
   time, once nothing depends on them.
4. The compiler is brought in line, and the plain VB6 features it still lacks
   (`Select Case`, `With`, `Property`, `Enum`, `Optional`, `ReDim`, `Declare`)
   are built.
