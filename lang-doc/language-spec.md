# The UBE language specification

This is the definition of the UBE language. It wins over every other document.
It is short on purpose: it states only where UBE differs from Visual Basic 6,
and it changes when the owner decides something.

The other documents in this folder add detail to it: `language-details.md`,
`conversion-table.md`, `error-handling.md`, `threading.md`,
`managed-memory.md`, `foreign-abi.md`, `project-files.md` and
`bootstrap-profile.md`. The grammar is `grammar/language.ebnf`.

History: the earlier specification documents, written by another agent, were
audited on 2026-11-30 and found unreliable
([`../project-docs/Specification-Audit.md`](../project-docs/Specification-Audit.md)).
This document replaced them. On 2026-12-05 they were deleted, after an
independent check that nothing established was lost, and this document took
the name `language-spec.md`.

## 1. What UBE is

UBE is Visual Basic 6, compiled to native 64-bit code, with seven additions:
self-referencing types, multithreading, what it needs to compile itself, silent
errors, extensible native types, inline assembly, and `Exit Loop`.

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
- **A different approach to runtime errors.** "Runtime errors happen silently.
  A failed function or statement returns nothing and aborts the whole statement
  it is part of. Err records the error information, and WasError tells whether
  an error has happened. An enabled handler can redirect execution." (The
  README entry was reworded on 2026-12-05 from the owner's words quoted in
  section 3.4; the wording before it spoke of a "FAIL" result, which the owner
  rejected.) Its last sentence, on `Err.Raise`, said that `Err.Raise` exits the
  raising procedure at once; the owner's decision of 2026-12-05 in section 3.4
  rule 4 replaced it. In Claude's summary of that rule (2026-12-06): `Err.Raise`
  goes to the raising procedure's own `On Error GoTo` handler when one is
  enabled and not running; under an `On Error Resume Next` written in that
  procedure, the next statement runs; otherwise the procedure is left at once,
  so it must do its own cleanup before it raises. The README's sentence was
  brought into line with this on 2026-12-06.

The owner's words, 2026-11-30:

> I did mandate some changes that go beyond VB6's scope and normal behavior.
> Basically, my new additions were self-referencing controls and multithreading.
> And then whatever VB needs of extended functionality to be able to compile
> itself.

A principle for choosing between compatibility and a better rule. The owner,
2026-12-06, answering whether old API code that keeps addresses in `Long`
variables should get a 2 GB compatibility mode: "No. UBE is not intended to be
able to flawlessly run any badly written VB6-program. It is intended to accept
the syntax, but step out of the Kindergarten. Close to C, with Basic's
friendliness." Claude's reading, for the case it answered: UBE accepts VB6's
syntax and keeps VB6's meaning for correct programs (section 2); it does not
add modes that preserve the behaviour of
code that only worked by accident of VB6's 32-bit world.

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

A field that contains its record again *inline* (directly, through a nested
record or through a fixed-size array) is a **link**: it refers to a record
value elsewhere, or to nothing. It is used like an object variable:
`Set Head.Next = New Node`, `Set P.Next = Head.Next`, `If Head.Next Is
Nothing`, `Set Head.Next = Nothing`. `Head.Next.Value = 5` reads and writes
through the link; reading through a link that is `Nothing` is error 91. `Let`
on a link (`Head.Next = SomeNode`) copies a record value into what the link
refers to, making it first if the link is `Nothing`. Copying a record copies
its links, not the records behind them, so two copies share those records. A
field that reaches the record only through a dynamic array (`Children() As
Node`) is not a link and keeps VB6's value semantics. A record with links
cannot be passed to a `Declare` procedure. Records reached only through links
are freed when nothing refers to them, rings included (section 7).

Claude proposed this; the owner, 2026-12-06: "I approve your other
recommendations." (The design is `../project-docs/Target-Design.md`, section
7.6. The earlier text, with memory allocated by merely reading a field and the
whole chain copied on every assignment, is not adopted.)

### 3.2 Multithreading

A program may run several threads. VB6 has none, so everything here is new and
is kept as small as possible:

- `CallNew Procedure(arguments)` starts a procedure on a new thread.
- `SyncLock object … End SyncLock` lets one thread at a time run a block.
- Waiting for a thread, asking it to stop, and other tools are library
  procedures, not grammar. Yes/no answers from them are `Boolean`: a wait
  returns `True` when what it waited for happened and `False` when the time
  ran out or the waiting thread was asked to stop. A time-out is not an error.
  (Earlier documents gave these answers as the numbers 1 and 0. The owner left
  the choice to Claude on 2026-12-05: "You decide the most meaningful and
  reasonable answer to that." The library already returns `Boolean`.)
- A missing lock can give a wrong answer but must never crash the program.

`CallNew` and `SyncLock` are the words the earlier compiler implemented
(removed on 2026-12-06; Git tag `old-compiler-final`). They stay unless the
owner prefers others.

### 3.3 What the language needs to compile its own compiler

**Whatever the compiler or the standard library needs is part of the
language, open to every program.** Nothing is reserved for the library. The
owner, 2026-12-06: "For all "new" things that we need to add for the compiler
to work, the general rule is: If the compiler needs it, then it needs to be
part of the language that is also available to the end user."

What this covers so far:

- **`LongLong`**, a 64-bit integer, with the literal suffix `&&`. A hex or
  octal number without a suffix whose value needs more than 32 bits
  (`&H100000000`, up to 16 hex digits) is a `LongLong` read as two's
  complement, as a shorter one is an `Integer` or a `Long`; VB6 refuses it.
  (Claude's application of the owner's rule in section 3.11, 2026-12-07: "We
  must get rid of all such artificial limitations.") The owner, 2026-12-07:
  "I approve that decision. Thank you."
- **`LongPtr`**, an integer the size of a pointer, as in 64-bit VBA. Not built
  yet.
- **`Intrinsic` procedures**: a procedure declared with no body, bound to an
  operation the compiler supplies (reading and writing memory, atomic
  operations, and the like). The library is written with them, and a program
  may declare and use them too.
- **Extensible native types** (section 3.5) and **inline assembly** (section
  3.7).
- Anything else the library turns out to need (for example element types, as in
  an array type written in UBE) becomes part of the language when it is
  added. When to add element types for programs' own types is Claude's
  decision (the owner, 2026-12-06: "You decide when to do that.").

### 3.4 Silent errors

The owner's words, 2026-12-05:

> Runtime-errors will happen silently. They return nothing. A failed function
> or statement aborts the entire expression/operation.
> Err records the error information, and it also holds a flag that it set to
> True when an error happens.
> This flag is not visible to the user. It can only be read with the statement
> `WasError`, which returns True if the flag is set. And it resets the flag on
> read.
> The flag is also reset when Err is cleared, or when an errorhandler has
> reacted on it.
> A new error overwrites Err and sets the flag to True.

And on conditions, the same day:

> Yes, statements in an If-condition (or other conditional statements like Loop
> etc.), will be treated as false.
> The main thing is, if one part of the statement fails then any remaining
> computing in that statement is aborted and it returns False.

Earlier, on 2026-11-30, asked what happens when `CLng("abc")` fails inside a
function: "In the above example, nothing happens. It will execute as if "On
Error Resume Next" was active. The function that fails (in this case CLng), is
responsible for reporting the error. When Err.Raise is called, the procedure
should exit immediately and return control to the calling procedure."

A failed call gives its caller **no value at all**. There is no fail code, fail
constant or other special result, and nothing of that kind exists in the
language. Documents written before 2026-12-05 call the outcome of a failed call
"FAIL"; that word is withdrawn.

The rules:

1. A run-time error never shows a message and never stops the program.
2. When any part of a statement fails, everything that remains to be worked out
   in that statement is abandoned. Nothing is stored and no later call in the
   statement is made. Execution continues with the next statement of the same
   procedure, as if `On Error Resume Next` were active.
3. A failed condition counts as False (see "A failed condition" below).
4. The procedure that detects a failure reports it by calling `Err.Raise`.
   `Err.Raise` records the error in `Err` and goes to the nearest active error
   handler:
   - If the procedure that raises has an active `On Error GoTo` handler, that
     handler receives the error, as in VB6.
   - If the procedure has an `On Error Resume Next` written in it and in
     effect, the error is recorded and execution continues with the next
     statement, as in VB6. The silent default of rule 2 does not count: in a
     procedure with no `On Error` statement, `Err.Raise` leaves it. The
     owner, 2026-12-05: "`On Error Resume Next` is a way to actively ignore
     errors raised in the scope of that routine."
   - Otherwise the procedure is left immediately and returns control to its
     caller. It returns nothing, and the caller's statement that made the call
     is the one that fails (rule 2 then applies to it).

   A handler that is running is not active: `Err.Raise` inside the handler
   leaves the procedure, as in VB6. This is how a handler passes an error on
   after cleaning up. The `Error` statement behaves like `Err.Raise`.

   The owner, 2026-12-05: "Let the nearest error handler react to Err.Raise.
   If the code that raises the error already has an active errorhandler, then
   it will handle the error. If there is no errorhandler active in the scope,
   then exit the sub or function immediately." (That a running handler is not
   active, and that `Error` follows the same rule, is Claude's reading, as VB6
   does it.)
5. A procedure does not fail merely because one of its statements failed. To
   pass a failure on to its own caller, it calls `Err.Raise` itself.
6. `Err` holds the most recent error. A new error overwrites it.

What was done before the failure stays done: a statement is not undone.

```vb
Dim x As Long
x = ThisFunctionFails() + 23
```

The `+ 23` is not calculated and `x` is not changed.

`On Error GoTo label` remains available: with it, a failed statement jumps to
the label instead of continuing with the next statement.

#### A failed condition

```vb
If MyFunction(ThisParameterFails, 23) = True Then
```

Working out the first argument fails. `MyFunction` is never called and the
condition is False: the `Then` part is skipped, and an `ElseIf` or `Else` is
tried as for any False condition.

The condition of a loop is treated the same way: a `While` condition that fails
is False, so the loop ends. An `Until` condition that fails ends its loop too.
Taken as False it would repeat the loop, without end when the condition fails
every time.

A block whose opening line fails and has no condition to call False (the
start, end or step of a `For`, the collection of a `For Each`, the object of a
`SyncLock`, the value tested by a `Select Case`, the object or record of a
`With`) is skipped as a whole.

The `Until` rule and the skipped block were proposed by Claude. The owner,
2026-12-05: "I approve your decisions." `With` was added to the list later on
Claude's recommendation; the owner, 2026-12-06: "I approve your other
recommendations."

#### `WasError`

`Err` holds a flag that says an error has happened. A program cannot see the
flag itself; it reads it with `WasError`:

```vb
Number = CLng(Text)
If WasError Then
    ' Text was not a number. Err holds the details.
End If
```

The rules:

1. Every error sets the flag, even when it has the same number as the error
   before it.
2. `WasError` is `True` if the flag is set, and reading it resets the flag. The
   next read is `False`.
3. Reading `WasError` does not change `Err`. The error's number and description
   stay available.
4. Clearing `Err` resets the flag. `Err` is cleared by `Err.Clear`, by a
   `Resume` statement and by an `On Error` statement. The owner, 2026-12-05:
   "Err is cleared automatically on a Resume-statement." and "an On Error
   statement clears Err too."
5. The flag is reset when an error handler reacts to the error: when a failed
   statement jumps to an `On Error GoTo` label. (The moment was proposed by
   Claude and approved by the owner on 2026-12-05.)
6. Like `Err`, the flag belongs to one thread. It is not tied to a procedure:
   `WasError` in a caller is `True` after an error inside a procedure it
   called, unless something has reset the flag since.

The owner first described `WasError` on 2026-11-30: "a statement that returns
True if there was an error that has not yet been handled. [...] It only reports
True once. After that, it considers that error to be handled regardless of
information in Err. Until a new error is raised. Even if its the same
errorcode."

#### A failure while an error handler runs

When a statement fails while an `On Error GoTo` handler is running, the rest
of that statement is abandoned and the handler continues with its next
statement, by rule 2. VB6 instead leaves the procedure and passes the error to
the caller. In UBE an error is passed on only by `Err.Raise` (rule 4). Claude
proposed this; the owner approved it on 2026-12-05.

#### Implementation state

Not built yet. The earlier compiler (removed on 2026-12-06; Git tag
`old-compiler-final`) built part of these rules; the new compiler builds them
in full in step S3 of `../project-docs/Target-Design.md` section 11.3, tracked
in `../compiler/Roadmap.md`.

### 3.5 Extensible native types

A programmer can define a new native data type: what it looks like in memory,
and what happens when a value of it is created, read, written and destroyed.
The standard library uses the same means to define types that the compiler does
not need to know about. This is what keeps the compiler core minimal.

The owner's README: "UBE's compiler is designed to understand only the
essential building blocks of the language. Much of the higher-level
functionality is implemented in a separate standard library." In the design
(`../project-docs/Target-Design.md`, sections 2 and 3) the standard library
defines `String`, `Variant`, dynamic arrays, object references, `Currency`,
`Decimal` and `Date` this way, and the compiler knows only the core, such as
machine numbers, `Boolean`, `Enum`, records and fixed-size arrays, addresses,
procedures and `Declare`, control flow, errors, atomic operations, inline
assembly and the type mechanism itself.

**Form:** a type is defined as a block inside an ordinary module, holding its
fields and the procedures that say how a value is created, copied, read,
written, converted, compared and destroyed. The owner, 2026-12-06: "They should
be typed as a block inside the module." The block form must not change the
meaning of any valid VB6 program.

The syntax, as Claude proposed it and the owner accepted it on 2026-12-06:
"I have thought about that for many years, but I realize I'm not tech-savvy
enough to answer that.
I accept your recommendation, yet I think you should see how I have tried to
imagine it.
Here is one of my simple ideas:"

```
Native Type MyNewType
    Int | String                'Tells the compiler if this is a native number or a string; 2 types it knows how to handle.
                                'It doesn't have to be either.
    Bits <number>               'If the type is a native number, this value specifies how many bits it uses.
                                'If the compiler needs to round it up to whole bytes or base16 or whatever, then it does so internally.
    Size <number>               'Use only when the type is not a native number. Specify a whole number of bytes reserved to this type.
                                'If Size is specified, then it can never be larger or smaller than this.
    OnCreate <sub/function>     'Sub or function that is called with the handle/address to the variable being created.
    OnDestroy <sub/function>    'Sub or function that is called with the handle/address to the variable when it is being destroyed/unloaded.
    OnRead <function>           'Function that is called with the handle/address to the variable just before reading its value.
                                'If this is set, the value is what the function returns.
    OnWrite <function>          'Function that is called with 2 parameters; the handle/address to the variable and the new value, just before writing.
                                'If this is set, this function alone writes to the type/variable.
                                'Returns False on failed write.
End Type
```

(Tabs in his message are shown as spaces.)

The form, decided by Claude on that basis (the full rules are in
`../project-docs/Target-Design.md`, section 3):

- `[Public | Private] Native Type Name` … `End Type`, in any module, holding
  its fields, its procedures, and `Operator` and `Convert` procedures that
  declare its operators and conversions.
- Option lines at the top of the block: `Option Set` (assigned with `Set`,
  `Nothing` is its empty value), `Option Element` (it takes an element type,
  used as `Dim Items As List Of Customer`), `Option Align 16`, and from the
  sketch `Option Bits n` (a signed whole number of exactly n bits, any n,
  stored rounded up internally) and `Option Size n` (exactly n bytes of
  storage, never more or less; not combined with fields or `Bits`).
- Procedures with fixed names are called at fixed places: `Value_Copy` when
  a value is duplicated, `Value_Terminate` when it ends (the sketch's
  `OnDestroy`), `Value_Read` when it is read, whose result is the value read
  (`OnRead`), `Value_Write(NewValue)` instead of the plain store, which alone
  writes and raises an error when the write fails, so the statement fails
  (`OnWrite`'s "Returns False on failed write"), and others for indexing,
  `For Each`, `New`, `Declare` calls and the debugger.
- A new value is always all zero bits, and zero is its empty value. There is
  no create hook (the sketch's `OnCreate`): this keeps `Dim`, `ReDim` and
  `New` a plain memory clear that can never fail, as every VB6 type already
  works.
- `ByRef Target As Any` together with a parameter of the type `ElementInfo`,
  which the compiler fills with the argument's type, lets a procedure work on
  a value of any type in place (this is how `Mid$ =` reaches a `String`, a
  `String * n` or a `Variant`).

Two pieces of the earlier specification are not adopted: `Type Name As Byte …
End Type`, which chose a representation but gave no control over a value's
life, and "variable hooks" (`On Get`, `On Set`), which attached procedures to
one variable instead of a type.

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
such. Assembly gives as much low-level freedom as possible: jumps, calls,
any register, the stack. The only rules are those the Basic runtime support
needs to keep working (for example, what must be the same when the block
ends). Where that freedom needs more work in the compiler, the compiler does
it. The owner, 2026-12-06: "We should give as much low-level freedom as
possible within the sole limitation that the Basic runtime-support needs to
function. If it means that some more needs to go into the compiler, then so be
it."

The design, as Claude proposed it and the owner approved it, 2026-12-06: "I
approve your other recommendations." (Full rules:
`../project-docs/Target-Design.md`, section 4.)

- Intel syntax on x86-64; LLVM's AArch64 syntax on ARM64. A program chooses by
  `#If` on a target constant. Assembly is specific to one processor, so code
  that uses it is not portable.
- `{Name}` in the text names anything in scope: a variable, a parameter, a
  constant (as an immediate), a procedure (as a call target), `{Context}` (the
  thread context) and a line label of the same procedure (as a jump target).
- A block may jump within itself and to the procedure's labels, call
  anything, use every register and the stack.
- `Asm Sub` and `Asm Function` are procedures written wholly in assembly, with
  the platform's calling convention; an `Attribute` gives one a fixed linker
  name.
- The only rules are the ten the runtime support needs (design section 4.3):
  `RSP` and `RBP` restored at the end of a block; the stack used page by page
  and within the thread's stack limit; the direction flag clear and the
  floating-point control state restored at the end and at calls; the calling
  convention of each callee; callee-saved registers and unwind information in
  whole-assembly procedures; managed values left well formed; long waits
  switched to "native" in many-thread programs; `Err` changed only through
  the library; no exception crossing a UBE frame.

Not built yet.

### 3.8 One function for `Left` and `Left$`

A function may be called with or without its type character: `Left` and `Left$`
share one implementation. The name with `$` returns a `String`; the name
without it returns a `Variant` (below); VB6's ordinary conversions give the
caller the type it needs (`Count = Left("12345", 2)` stores 12).

This replaces the owner's earlier idea of an `Adaptive Function` keyword, which
had the same aim: "an easy fix to making identical functions like Left, Left$
and similar." Claude recommended this smaller rule instead and the owner
approved it on 2026-11-30: "I approve your feedback." `Adaptive` is not part of
UBE.

**`Null` passes through the name without `$`.** In VB6 `Left(Null, 1)` is
`Null` and `Left$(Null, 1)` is error 94 (measured, review item RF11 of the
design); database code relies on this. So there is still one implementation,
but the name without `$` returns a `Variant` as in VB6: `Null` in gives `Null`
out, anything else goes through the `String` version. The name with `$`
returns a `String`. This holds for every function of this kind (`Left`,
`Right`, `Mid`, `Trim`, `LTrim`, `RTrim`, `LCase`, `UCase` and the others VB6
has in both forms). Claude recommended it; the owner, 2026-12-06: "I approve
your other recommendations."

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

This holds for `+`, `-`, `*`, `/`, `\`, `Mod` and the minus sign. Intermediate
results are worked out exactly, in 128 bits where 64 are not enough (section
3.11). A whole-number result beyond `LongLong` becomes a `Double`, and so
does a `Single` result too large for a `Single` (`3E+38! / 0.1!`): the kind
that holds it (section 3.11, "The rule behind all of this"). (Claude's
application of the owner's rule, 2026-12-06.) What the result is given to
still sets its limit: `Const Small As Integer = 30000 + 30000` is refused, and
so is a value that does not fit a declared kind. Arithmetic on
variables is not widened this way: section 3.11 gives its kind, and a result
that does not fit that kind is error 6 when the statement runs.

The owner's words, 2026-12-03: "Let constant expressions be whatever the user
want them to be; within their limits obviously."

### 3.11 Arithmetic does not fail while a kind holds the result

In VB6 two `Integer`s are added as an `Integer` and two `Byte`s as a `Byte`,
so `i * 1000` with an `Integer` of 30000 is error 6 even when the result is
going to a `Long`.

In UBE `+`, `-`, `*`, `\`, `Mod` and the minus sign before a value are worked
out in 64 bits, whatever the kinds of the whole numbers involved (`Byte`,
`Integer`, `Long`, `LongLong`). A result beyond 64 bits does not fail
either. Between typed values the calculation goes on in 128 bits, and in a
`Variant` the result becomes a `Double` (both below). Storing the result in a
variable that is too narrow for it fails, with error 6, at the assignment.

The owner's words, 2026-12-05: "Any operation that can be done in 64bit, must
not fail regardless of the receiving datatype. Assigning the value will the
fail in that case."

Not built yet.

This rule says what the answer is, not how the compiler must work it out. The
compiler may use narrower arithmetic wherever the answer cannot differ, so
code that stays within `Long` need not become slower.

Where no variable gives the result a kind (in a `Variant`, for example), it
has the kind VB6 gives it when the value fits that kind, and otherwise the
next wider kind that holds it. This is the same rule as for constants in
section 3.10. (These two paragraphs are Claude's design for the owner's aim,
2026-12-05: "My main concern is that we get around that stupid artificial
limitation that VB6 has.")

```vb
Dim i As Integer, l As Long, b As Byte
i = 30000
l = i * 1000     ' 30000000; error 6 in VB6
l = i + i        ' 60000; error 6 in VB6
i = i + i        ' error 6: 60000 does not fit an Integer
b = 200
l = b + b        ' 400; error 6 in VB6
```

A `Long` result that overflows inside a `Variant` becomes a `LongLong` (VB6
makes it a `Double`). Only a result beyond 64 bits becomes a `Double`. The
owner, 2026-12-05: "An overflowing Long in a Variant, should be a LongLong."

The same holds where VB6 first turns a value into a whole number: `\`, `Mod`,
`And`, `Or`, `Xor`, `Eqv`, `Imp` and `Not` with a `Single`, `Double`,
`Currency` or `Decimal` value, or with a number written in the program that is
too large for a `Long`. The value is rounded as VB6 rounds it (to even), and
the operation works in 64 bits. VB6 makes such a value a `Long` and gives
error 6 above the range of a `Long`. In UBE the limit goes too. A rounded
value beyond 64 bits is carried exactly in 128 bits. With a `Single` or
`Double` value beyond 128 bits, `Mod` is worked out exactly on the
floating-point value, and `\` gives the exact quotient, cut towards zero,
then rounded to the nearest `Double`. So
`1E+19 Mod 7` and `1E+300 \ 7` work. Only the logical operators fail, with
error 6, on a value beyond 128 bits, because no kind holds its bits. The
result has the kind VB6 gives it when it fits, otherwise `LongLong`. (Claude's
application of the owner's rule below, 2026-12-06.) A result beyond 64 bits
follows the rule above:
in a `Variant` it becomes a `Double`, and stored into a variable that is too
narrow for it, it is error 6 at the assignment. So
`V(-9223372036854775808#) \ V(-1)` is the `Double` 9223372036854775808. The
owner, 2026-12-05: "I don't want any stupid artificial limitations on
arithmetic operations as in VB6. It should be native 64bit."

**The rule behind all of this:** where a kind exists that holds the larger
result, the result takes that kind instead of failing, and nothing a
calculation works with in between fails while the machine can still hold
it. The owner, 2026-12-06: "Basically, if we have a datatype that can store
the larger result, then default to that. One thing that always annoyed me
with VB6, is that for example Mod-operations are limited to Long. Any
temporary result or whatever the algorithm works with that exceeds a Long,
fails the statement. We must get rid of all such artificial limitations."
The larger kind for a whole-number result beyond 64 bits is `Double`, as in
VB6, where a `Long` result too large for a `Variant` becomes a `Double`.
`Decimal` would keep more digits up to 96 bits, but VB6 makes a `Decimal`
only from `CDec` or a `Decimal` value. A `Decimal` appearing by itself would
make later arithmetic slower and change its results. (Claude's choice of
kind, 2026-12-06.)

**The same rule for every kind.** It covers every arithmetic result, not
only whole numbers (Claude's application of the owner's rule, 2026-12-06):

| Result too large for its kind | Becomes |
|---|---|
| `Single` | `Double` |
| `Date` | `Double` (VB6 already does so when a value is in a `Variant`) |
| `Currency` | `Decimal`, while it fits 96 bits; beyond that, `Double` |
| `Decimal` beyond 96 bits | `Double` |
| A whole number beyond 64 bits | between typed values, 128 bits (below); in a `Variant`, `Double` |

`Currency` becomes a `Decimal`, not a `Double`, because money must stay exact
to the last digit. VB6 itself ranks `Decimal` above `Currency` in precision.
Between typed values the calculation goes on in the larger kind, and only
the final value must fit the place it is stored in, as for whole numbers.
Code whose results fit pays nothing: the larger kind is used only after an
overflow.

What still fails with error 6:
- a `Double` result beyond the largest `Double`, including `^`: no larger
  kind exists;
- the logical operators on a value beyond 128 bits;
- a whole-number intermediate beyond 128 bits between typed values, when the
  final value goes into a whole-number kind. Going on as a `Double` there
  would give a whole-number answer that is silently wrong in its last digits,
  and an error is better than a wrong answer. When the final value goes into
  a `Single`, a `Double` or a `Variant`, the calculation goes on as a `Double`
  instead;
- storing any value into a declared kind that does not hold it.

**Intermediate results between typed values.** When a whole-number
intermediate result goes beyond 64 bits, the calculation goes on exactly in
128 bits. Only the final value must fit the place it is stored in. So with
`LongLong` variables, `r = (a * b) \ c` gives the right answer when `a * b`
is beyond 64 bits but the quotient fits `r`. An intermediate beyond 128 bits
is error 6. Code whose values stay within 64 bits pays nothing: the 128-bit
path runs only after an overflow. Claude proposed this; the owner,
2026-12-06: "Yes, I approve that recommendation."

A comparison of such an intermediate is exact and never fails
(`a * b > c`). Converting one to `Single` or `Double` rounds it correctly.
Next to a `Variant` value it becomes a `Double`, as any result beyond 64
bits does there. (Claude's reading of the approved rule, 2026-12-06.)

Everything else is as in VB6: `And`, `Or` and `Not` keep the kind of their
whole-number values (`Not` of a `Byte` is a `Byte`); a number written in a
program keeps its kind (`5` is an `Integer`, `&HFFFF` is -1).

The owner's words, 2026-12-03: "VB6 had a tendency to assume that everything
that wasn't type-defined was an Integer. That also extended to arithmetic
operations and even Mod. It put so many artificial limitations on what should
have been 32bit. We must avoid such behavior."

### 3.12 `Exit Loop`

`Exit Loop` leaves every loop it is inside in its procedure, at once: `For`,
`For Each`, `Do` and `While` loops alike. Execution continues in the same
procedure, with the statement after the outermost of those loops. It does not
reach into the procedure that made the call: a loop there keeps running.

```vb
For Row = 1 To 10
    Do While Column < 10
        If Found(Row, Column) Then Exit Loop
        Column = Column + 1
    Loop
Next
' Exit Loop continues here.
```

VB6 has `Exit For` and `Exit Do`, which leave one loop. Both stay as they are.

The owner's words, 2026-12-05: "`Exit Loop` must be preserved. It is my
addition. It exits all loops at once; For, Do, While, etc... `Exit Loop` is a
quick out-of-all-loops statement." And: "I mean it exits all loops in its
procedure."

Not built yet. The earlier compiler built it, and then removed it on
2026-12-01 because the first version of this document wrongly listed it as not
part of UBE; the record of that work is `compiler/LOOP-CONTROL.md` in the Git
tag `old-compiler-final`.

### 3.13 Order of evaluation

VB6 has no single order in which it works out the parts of a statement. Real
VB6 builds measured on 2026-12-05 work them out in different orders depending
on the kinds of the values, on whether the program is compiled to native code
or to P-code, and on compiler switches. In floating-point arithmetic, for
example, the leftmost operand is worked out last. No VB6 program can rely on
these orders, so UBE defines one:

- Everything is worked out from left to right: the operands of an operator,
  the arguments of a call, the parts of a `For` line other than those listed
  below, the index and the value of an assignment.
- Each part is worked out once.

In three cases UBE follows VB6, because VB6's builds agree on them (for the
second, they agree for an object held in a variable and for calls with two or
more arguments; with one argument and an object returned by a function, native
code and P-code differ, and UBE applies the same rule):

- A `For` line works out the end value, then the step, then the start value,
  and assigns the counter after all three.
- In a call of a method or property of an object, the arguments are worked out
  first; then the object is read and checked for `Nothing` (error 91). An
  object held in a variable is read after the arguments, so an argument that
  replaces the object in that variable changes which object is called.
- A `Select Case` works out its tested value once, and a `Case` line after the
  one that matched is not worked out.

Claude proposed this rule after measuring VB6; the owner approved it on
2026-12-05. The measurements are recorded in
`../compiler/vb6-measurements/ORDER-AND-CALLS.md`.

### 3.14 A program's own names win

A name the program declares itself takes precedence over a name the language
or the library supplies: `CallNew`, `SyncLock`, `Intrinsic`, `LongLong`,
`Asm`, `IS_IN_IDE`, and the names of library procedures. So a valid VB6
program that uses one of these as its own name compiles unchanged, as VB6
lets it use them. The owner, 2026-12-05: "that is solved by the fact that the
user has written their own routines with that name. The nearest wins."

Not built yet.

`IS_IN_IDE` is a `Boolean` constant the compiler supplies: `True` in a program
built to run under the UBE IDE, otherwise `False` (details in
`language-details.md`). It is kept, as a name a program's own declaration may
hide; Claude proposed this and the owner approved it on 2026-12-05.

## 4. Differences that follow from being 64-bit and native

**No artificial limits.** A compiled program is limited only by the machine:
its memory, its address space and its disks. Where VB6 sets a size limit that
does not come from the hardware (a 2 GB string, a file position that must fit
a `Long`, 60 array dimensions, a 1 MB stack), UBE does not have it. When a
program does reach the end of the machine's memory, that is an error it can
handle (error 7; error 14, "Out of string space", where VB6 gives it for a
string; error 28 for the stack), never a crash. The owner,
2026-12-05: "There should be no stack-limit or similar artificial limitations
in the compiled programs. Only what the hardware limits it."

Where a value VB6 gives as a `Long` can exceed a `Long` in UBE (a string
length or position, a file size or position, a record number, a count), the
value is a `Long` when it fits and a `LongLong` otherwise, by the rule of
section 3.11. Not designed in detail yet: which functions this touches is part
of the design of the library.

**Floating-point rounding.** `Single` and `Double` arithmetic is done with the
processor's IEEE 754 instructions (SSE2 on x86-64), and every operation is
rounded correctly to its type. VB6 calculates on the x87 unit with extra
internal precision, so in about 2 cases in 10,000 a VB6 result differs from
UBE's in the last bit. UBE does not copy those differences. Claude
recommended this and the owner answered, 2026-12-06: "Yes. I approve your
recommendation."

Other differences:

- The compiler understands only the essential building blocks. Everything else,
  including the functions VB6 programmers know as built in, is standard-library
  code written in UBE.
- Code is generated through LLVM.

- Pointers and handles are 64-bit. An address can lie above 2 GB, so old API
  code that stores `StrPtr`, `VarPtr`, `ObjPtr` or a handle in a `Long` gets
  error 6 when the value does not fit; it must use `LongPtr`, as 64-bit VBA
  requires, and the compiler warns where it sees such code. There is no mode
  that keeps a program below 2 GB for such code. The owner, 2026-12-06: "No.
  UBE is not intended to be able to flawlessly run any badly written
  VB6-program. It is intended to accept the syntax, but step out of the
  Kindergarten. Close to C, with Basic's friendliness."
- Records (`Type`) are laid out as on 64-bit Windows, as in 64-bit VBA: each
  field at a multiple of its natural alignment, so field offsets, padding and
  `LenB` follow the 64-bit layout and differ from VB6's. The owner,
  2026-12-06: "As for record layouts and such, that will break
  VB6-compatibility. The syntax is the same, but addresses and memoryspaces
  etc are now 64bit." `Len` of a record and `Put`/`Get` of a record keep VB6's
  behaviour (fields one after another without padding, `Len` as VB6 computes
  it), so existing data files stay readable. Claude decided this; the owner,
  2026-12-06: "I approve your decision."
- Every bound is a `LongLong`: the lower and upper bound of every array, what
  `LBound` and `UBound` return, and every index, in the language and in the
  runtime. The owner, 2026-12-05: "bounds should be 64bit LongLong. All bounds
  in the entire language and runtime." In a `Variant`, a bound has VB6's kind
  (`Long`) when it fits, as any result does by section 3.11 (Claude's reading
  of that rule, 2026-12-06). (Not built
  yet.)
- There is no VB runtime DLL. Library code is compiled into the program.
- Source files may be saved as UTF-8 as well as in a Windows code page. (Not
  built yet.)
- Binary compatibility with ActiveX and COM components is not promised. COM
  objects (`CreateObject`, `GetObject` and the components VB6 programs use
  through them) are not part of the first versions. Later, late-bound COM
  objects come through a library class; early binding, COM events and ActiveX
  controls are planned with the owner as separate work. Claude recommended
  this; the owner, 2026-12-06: "I approve your other recommendations."
- Project files are `.UBE` (project), `.UBG` (group) and `.UBR` (binary
  resources). Source files keep their VB6 extensions and their VB6 headers
  (`Attribute VB_Name`, `VERSION 1.0 CLASS`). No other header is required.
- A project may list source files in any folder, including outside its own
  folder (`..\Shared\Common.bas`), as a VB6 project may. Claude proposed this;
  the owner approved it on 2026-12-05. Not built yet.

**Deliberate differences where VB6 would crash, damage memory or end the
program, or where UBE keeps a rule exact.** Each is a line the VB6 comparison
suite may cite. Claude recommended them; the owner, 2026-12-06: "I approve
your other recommendations." (Reasons and details:
`../project-docs/Target-Design.md`, the section named in brackets.)

- An array that is locked (an element passed `ByRef`, `With` on an element,
  `For Each`) is never freed: copying or clearing the record, object or
  `Variant` that holds it fails with error 10. VB6 gives no error and writes
  into freed memory. (7.5)
- `LSet` between records that hold strings, objects, `Variant`s, arrays or
  links is refused when the program is built. VB6 refuses strings only and
  copies the other pointers without counting them. (7.6)
- A procedure named by `AddressOf` may not take a `ByVal` string, an object,
  a `Variant`, an array or a record that holds such values, nor return a
  string, an object, a `Variant`, an array or any record (foreign callers
  expect a C return value).
  Foreign code cannot pass UBE values. (8.2)
- An error that leaves an event handler makes the `RaiseEvent` statement fail
  with that error, and the later handlers are not called. VB6 ends the
  program. (7.7)
- A damaged guard word after the copy UBE makes for a `Declare` call (the
  ANSI copy of a string, the 8-byte temporary for a `Long`) is error 5 for
  that statement. VB6 silently overruns its heap. (7.3, 8.4)
- VB6's "Advanced Optimizations" (no bounds, overflow or floating-point checks,
  no aliasing, unrounded floating point) are read from a project and not
  applied; the compiler warns. (6.16)
- Converting an operand is part of working it out, in the left-to-right order
  of section 3.13: `t + F(1)` with `t = "abc"` fails before `F` is called.
  (6.14)
- At program end, global variables are released newest object first. VB6's
  order follows this where it does not reuse the memory of freed objects.
  (7.11)
- A decimal literal, and text converted to a number, give the nearest
  `Double`; VB6 sometimes does not. (6.9)
- `^`, `Exp`, `Log`, `Sin`, `Cos`, `Tan` and `Atn` use UBE's own algorithms,
  accurate to within one unit in the last place and identical between a
  `Const` and the same expression at run time; VB6's x87 results can differ.
  (6.9)
- `CStr` of a `Double` or a `Single` (and every conversion of one to text by
  the same rule) writes the exact value rounded half up to 15 (7) significant
  digits, as the 64-bit `oleaut32` does. VB6's 32-bit `CStr` does not round
  the exact value and differs in the last digit for some values (162 of
  44,385 measured finite Doubles; no Single). A negative
  zero, which a VB6 program can make (`d = -d` with `d = 0`), is written `0`
  as in VB6 (the owner, 2026-12-07: "I approve the -0 thing."). An infinity or a NaN is written as the 64-bit `oleaut32` writes
  it (`inf`, `nan`), not as VB6 (`1.#INF`, `1.#QNAN`). Claude decided this;
  the owner, 2026-12-07: "I approve that." Built for constants (`SoftFloat`); the run-time `CStr` is not
  built yet. (6.9, 8.4)
- `Decimal` to and from `Double` and `Single` follow exact rules: a `Decimal`
  becomes the nearest `Double` (`Single`); a `Double` (`Single`) becomes its
  exact value rounded to 15 (7) significant digits and then to at most 28
  decimal places, ties to even each time. The 64-bit `oleaut32` is not exact
  here. VB6's own 32-bit results are measured by an S1 probe, which records
  how far they differ. Claude decided this; the owner, 2026-12-07: "I
  approve that." Built for constants
  (`SoftFloat`); the run-time conversions are not built yet. (6.9)
- No effect on a program's results, listed for completeness: `s = s & x` and
  `ReDim Preserve` may keep the same `StrPtr` or `VarPtr` where VB6 makes a new
  block; a `Variant` that becomes `Empty` or `Null` has its unused bytes
  cleared.

## 5. Form behaviour

Forms behave as in VB6, also after `Unload`. `Form.Show` always works and
loads the form automatically, as in VB6.

An earlier decision is withdrawn: "After `Unload`, every variable that refers
to the unloaded form becomes `Nothing`." When Claude showed the owner that
this breaks the common dialog idiom (the dialog does `Unload Me`, the caller
then reads `frmDlg.Result`), the owner answered, 2026-12-06: "The question
about forms, I did not know that. Let's keep that the VB6-way."

What VB6 does after `Unload` is measured before forms are built
(`../project-docs/Target-Design.md`, sections 7.8 and 12).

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
`Exit While`, `Dim x As T = value`, variable hooks (`On Get`,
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

The earlier compiler once accepted `IsNot`, `Exit Loop`, `Exit While`,
`Dim x As T = value` and the `UBE SOURCE` header. They were removed from it on
2026-11-30 and 2026-12-01; the record is `compiler/tests/non-vb6-forms/README.md`
in the Git tag `old-compiler-final`. `Exit Loop` should not have been
removed: it is the owner's addition (section 3.12).

## 7. Memory

Memory is managed for the programmer, as in VB6: strings, arrays and objects
are freed automatically, and an object's `Class_Terminate` runs as soon as
nothing refers to it. In addition, objects that only refer to each other are
cleaned up instead of leaking. How the runtime does this is not part of the
language.

## 8. Open points

Kept short. Each needs one answer from the owner.

The designs of self-referencing types (section 3.1), extensible native types
(section 3.5) and inline assembly (section 3.7) were open here; the owner
decided them on 2026-12-06.

1. **A short way to write "the address of".** The owner, 2026-12-05: "I propose
   we introduce brackets `[]` as is standard in many other languages. Besides
   the few standard address-functions in VB6, brackets can be used on any
   identifier, routine or known external call." Not decided yet, because
   brackets already have a meaning: in VB6 `[Name]` is the name itself,
   written so that it may be a reserved word. VB6 accepts it where a name is
   used (`[abc] = 3`) and for `Enum` members, not in most declarations
   (measured 2026-12-05, `../compiler/vb6-measurements/CONTROL-AND-SOURCE.md`).
   The earlier compiler also accepted it in declarations. VB6's own `VarPtr`, `StrPtr`, `ObjPtr`
   and `AddressOf` stay in any case.

Details of the error rules that follow VB6 unless the owner says otherwise:
the members of `Err`, where `Resume` continues, and the `Error` statement.

One detail cannot follow VB6. VB6 also clears `Err` when a procedure is left.
In UBE a caller learns of an error inside a procedure it called by reading
`Err` or `WasError` afterwards (section 3.4), so leaving a procedure does not
clear `Err`.

## 9. What happens next

1. This document is extended only where UBE differs from VB6. It never
   re-describes VB6.
2. The grammar is rewritten as the VB6 grammar plus the additions in section 3.
   A first version is [`grammar/language.ebnf`](grammar/language.ebnf). It was
   written from knowledge of VB6 and has not yet been checked against real VB6
   source or by a tool.
3. The older documents are removed or reduced to implementation notes, one at a
   time, once nothing depends on them.
4. The compiler is built anew to this document, as
   `../project-docs/Target-Design.md` describes. What is built and what is
   missing is listed in `../compiler/Roadmap.md`.
