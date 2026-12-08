# The UBE language

This is the definition of the UBE language. It wins over every other document.
It is short on purpose: it lists only where UBE differs from Visual Basic 6.
Nothing in it is built yet; `../project-docs/Roadmap.md` says in which step
each part is built. The details of a feature are written in the step that
builds it, and added here when they change what a program means.

Written 2026-12-08, from the owner's own words and the decisions he made. A
decision is recorded with his words and the date. The owner approved this
definition on 2026-12-08: "Yes, I think. I can't read all that. I skimmed it,
and it looks right. Without all the old mess."

## 1. The rule

1. **If VB6 defines it, UBE does it the way VB6 does**, unless this document
   says otherwise. A valid VB6 source file is a valid UBE source file.
2. **UBE differs from VB6 only where this document says so.**
3. **Nothing is added because another language has it.** UBE is VB6 plus the
   owner's additions. The owner, 2026-11-30: "my new additions were
   self-referencing controls and multithreading. And then whatever VB needs of
   extended functionality to be able to compile itself."
4. **Correct VB6 programs keep their meaning; sloppy ones get no crutches.**
   The owner, 2026-12-06: "UBE is not intended to be able to flawlessly run any
   badly written VB6-program. It is intended to accept the syntax, but step out
   of the Kindergarten. Close to C, with Basic's friendliness."

## 2. What makes UBE different (the owner's list, from the README)

- **A minimal compiler core.** "UBE's compiler is designed to understand only
  the essential building blocks of the language. Much of the higher-level
  functionality is implemented in a separate standard library." `String`,
  dynamic arrays, objects, `Variant`, `Currency`, `Date`, `Decimal` and VB6's
  functions are library code written in UBE.
- **Extensible native types** (section 3.5).
- **Modern compilation**: native 64-bit code through LLVM. There is no
  runtime DLL; library code is compiled into the program.
- **Strict declarations, friendly conversions.** Every variable must be
  declared; `Option Explicit` is always on and cannot be switched off. Types
  are checked. Conversions between types are VB6's.
- **Silent run-time errors** (section 3.4).

## 3. The owner's additions

### 3.1 Types that contain themselves

A `Type` may contain a field of its own type, directly or through other types.
The owner, 2026-11-30: "A type that contains itself (self-referencing and
cross-referencing) is mandated by me." Such a field refers to a record
elsewhere, or to nothing, and is used like an object variable (`Set
Head.Next = New Node`, `If Head.Next Is Nothing`). The full rules are written
in the step that builds it.

### 3.2 Multithreading

- `CallNew Procedure(arguments)` starts a procedure on a new thread.
- `SyncLock object … End SyncLock` lets one thread at a time run a block.
- Waiting for a thread and the other tools are library procedures, not
  grammar.
- A missing lock can give a wrong answer, but never crashes the program.

### 3.3 What the compiler needs is part of the language

The owner, 2026-12-06: "If the compiler needs it, then it needs to be part of
the language that is also available to the end user." So far:

- `LongLong`, a 64-bit whole number, with the suffix `&&`.
- `LongPtr`, a whole number the size of an address, as in 64-bit VBA.
- `Intrinsic` procedures: declared without a body, bound to an operation the
  compiler supplies (reading and writing memory, atomic operations and the
  like).
- Extensible native types (3.5) and inline assembly (3.7).

### 3.4 Silent errors

The owner, 2026-12-05:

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

The rules:

1. A run-time error never shows a message and never stops the program.
2. When any part of a statement fails, the rest of that statement is
   abandoned: nothing is stored and no later call in it is made. Execution
   goes on with the next statement, as if `On Error Resume Next` were active.
   What was done before the failure stays done.
3. A failed condition counts as False. The owner, 2026-12-05: "statements in
   an If-condition (or other conditional statements like Loop etc.), will be
   treated as false." An `Until` condition that fails also ends its loop. A
   block whose opening line fails and has no condition (`For`, `Select Case`,
   `With`, `SyncLock`) is skipped. (The owner, 2026-12-05: "I approve your
   decisions.")
4. The procedure that finds a failure reports it with `Err.Raise`, which goes
   to the nearest active handler. The owner, 2026-12-05: "Let the nearest
   error handler react to Err.Raise. If the code that raises the error already
   has an active errorhandler, then it will handle the error. If there is no
   errorhandler active in the scope, then exit the sub or function
   immediately." An `On Error Resume Next` written in the procedure counts as
   active: "`On Error Resume Next` is a way to actively ignore errors raised in
   the scope of that routine." The silent default of rule 2 does not count. A
   handler that is running is not active, as in VB6.
5. A procedure does not fail just because one of its statements failed. To
   pass a failure on, it calls `Err.Raise` itself.
6. `Err` holds the most recent error. It is cleared by `Err.Clear`, by
   `Resume` and by `On Error` (the owner, 2026-12-05: "Err is cleared
   automatically on a Resume-statement." and "an On Error statement clears Err
   too."). Leaving a procedure does not clear it, so a caller can read it.
7. `WasError` is True once per error, even when the same error number comes
   again, and reading it does not change `Err`. The flag is also reset when a
   failed statement jumps to an `On Error GoTo` handler. The flag belongs to
   one thread.
8. A statement that fails inside a running handler abandons only that
   statement; the handler goes on (approved by the owner 2026-12-05).

A failed call gives its caller no value at all. There is no fail code.

```vb
x = ThisFunctionFails() + 23     ' + 23 is not worked out; x is unchanged
If WasError Then Debug.Print Err.Description
```

### 3.5 Extensible native types

A programmer can define a new native data type: what it looks like in memory,
and what happens when a value of it is created, read, written and destroyed.
The library defines `String`, arrays, objects and the other VB6 types with the
same means. The owner, 2026-12-06: "They should be typed as a block inside the
module." His sketch of 2026-12-06 is the starting point:

```
Native Type MyNewType
    Int | String
    Bits <number>
    Size <number>
    OnCreate <sub/function>
    OnDestroy <sub/function>
    OnRead <function>
    OnWrite <function>
End Type
```

The exact form is designed in the step that builds it (roadmap step 4) and
presented to the owner before it is built. The block must not change the
meaning of any valid VB6 program.

### 3.6 Arithmetic without VB6's narrow limits

The owner, 2026-12-03: "VB6 had a tendency to assume that everything that
wasn't type-defined was an Integer. That also extended to arithmetic
operations and even Mod. It put so many artificial limitations on what should
have been 32bit. We must avoid such behavior." And 2026-12-06: "Basically, if
we have a datatype that can store the larger result, then default to that."

1. **Whole-number arithmetic is done in 64 bits**, whatever the kinds of the
   values (`Byte`, `Integer`, `Long`, `LongLong`). The owner, 2026-12-05: "Any
   operation that can be done in 64bit, must not fail regardless of the
   receiving datatype. Assigning the value will the fail in that case." So
   with an `Integer` `i = 30000`, `l = i * 1000` gives 30000000; `i = i + i`
   is error 6 at the assignment. An `Integer` is still stored in 16 bits.
2. **A result beyond 64 bits** goes on exactly in 128 bits between typed
   values; only the final value must fit where it is stored (the owner,
   2026-12-06: "Yes, I approve that recommendation.").
3. **In a `Variant`**, an overflowing `Long` becomes a `LongLong` (the owner,
   2026-12-05: "An overflowing Long in a Variant, should be a LongLong.").
4. **Constants.** The owner, 2026-12-03: "Let constant expressions be whatever
   the user want them to be; within their limits obviously."
   `Const Day As Long = 24 * 60 * 60` is 86400.
5. A number written in a program keeps VB6's kind (`5` is an `Integer`,
   `&HFFFF` is -1). A hex or octal number too large for a `Long` is a
   `LongLong` (the owner, 2026-12-07: "I approve that decision.").

### 3.7 Inline assembly

The owner, 2026-11-30: "Inline assembly too, obviously :)"; 2026-12-06: "We
should give as much low-level freedom as possible within the sole limitation
that the Basic runtime-support needs to function. If it means that some more
needs to go into the compiler, then so be it."

```vb
Asm
    ' assembly instructions
End Asm
```

The text between `Asm` and `End Asm` is not UBE source. The rest is designed
in the step that builds it.

### 3.8 `Exit Loop`

`Exit Loop` leaves every loop it is inside, in its own procedure, at once. The
owner, 2026-12-05: "`Exit Loop` must be preserved. It is my addition. It exits
all loops at once; For, Do, While, etc..." and "I mean it exits all loops in
its procedure."

### 3.9 A program starts in `Main`

The owner, 2026-11-30: "Application entry point is always Main. It can be
`Sub Main()` or `Function Main() As Long`. Support for starting in a form
will be added automatically by the IDE, for compatibility with older projects.
Native UBE projects only start in Main." The value `Main` returns is the
program's exit code.

### 3.10 A program's own names win

A name the program declares itself wins over a name the language or the
library supplies (`CallNew`, `LongLong`, `Asm`, a library procedure). The
owner, 2026-12-05: "The nearest wins."

### 3.11 One function for `Left` and `Left$`

`Left` and `Left$` (and the other VB6 pairs) share one implementation: the `$`
name returns a `String`, the other a `Variant`, as in VB6 (the owner,
2026-11-30: "I approve your feedback.").

### 3.12 Order of work

Everything in a statement is worked out once, from left to right. VB6 has no
single order, so no VB6 program can rely on one. The exceptions follow VB6
(a `For` line works out its end, then step, then start). Approved by the owner
2026-12-05.

## 4. Because UBE is 64-bit and native

- **No artificial limits.** The owner, 2026-12-05: "There should be no
  stack-limit or similar artificial limitations in the compiled programs.
  Only what the hardware limits it." Running out of memory or stack is an
  error a program can handle (7, 14, 28), never a crash.
- **Bounds are `LongLong`.** The owner, 2026-12-05: "bounds should be 64bit
  LongLong. All bounds in the entire language and runtime." A length,
  position or count that VB6 gives as a `Long` must not be cut off at the
  `Long` range either. Which type each such function returns is fixed per
  function (never chosen while the program runs) and decided in the step that
  builds it.
- **Addresses are 64-bit.** `StrPtr`, `VarPtr`, `ObjPtr` and handles need
  `LongPtr`, as in 64-bit VBA. There is no 2 GB mode (rule 4 of section 1).
- **Records** are laid out as on 64-bit Windows. The owner, 2026-12-06: "As
  for record layouts and such, that will break VB6-compatibility. The syntax
  is the same, but addresses and memoryspaces etc are now 64bit." `Len` of a
  record and `Put`/`Get` keep VB6's behaviour, so data files stay readable
  (the owner, 2026-12-06: "I approve your decision.").
- **Floating point** is IEEE with correct rounding, not VB6's x87 results (the
  owner, 2026-12-06: "Yes. I approve your recommendation.").
- **Text** is UTF-16, as in VB6.
- **Source files** keep VB6's formats and extensions. A source file may be
  saved as UTF-8 or in a Windows code page (section 6).
- **Project files** are `.UBE` (project), `.UBG` (group), `.UBR` (binary
  resources). A project may list sources in any folder.

## 5. As VB6, because the owner said so

- **Forms**, also after `Unload`. The owner, 2026-12-06: "Let's keep that the
  VB6-way."
- **`Print`, `Spc` and `Tab`** exist only as methods of objects (`Debug`,
  forms, printers), as in VB6. The owner, 2026-11-30: "Those are
  legacy-statements from a text-based BASIC. In this version, those
  statements only exist on objects."
- **Memory** is managed as in VB6: strings, arrays and objects are freed
  automatically and `Class_Terminate` runs as soon as nothing refers to the
  object. Objects that only refer to each other are cleaned up too.

Not part of UBE: `Bytecode` (the owner withdrew it, 2026-11-30: "It is not
Basic, not in any meaningful way."), `Adaptive`, and `Inline` (the compiler
inlines by itself; the owner, 2026-11-30: "Your recommendation is sound.").

## 6. Reading source files

The owner, 2026-12-08: "It must be able to read "standard" files from
different systems, as it will be cross-platform eventually. VB6-default is a
good start." So:

- A file that starts with the UTF-8 mark is UTF-8. Otherwise a file that is
  valid UTF-8 is read as UTF-8 (the standard on Linux and macOS, and in modern
  editors). Otherwise it is read in the project's code page: the machine's
  Windows code page unless the project names another, as VB6 reads it.
- Lines may end in CR LF (Windows), LF (Linux, macOS) or CR alone.

## 7. Open points

1. **A short way to write "the address of"** (the owner's proposal,
   2026-12-05: "I propose we introduce brackets `[]` as is standard in many
   other languages."). Open, because VB6 already uses `[Name]` for a name
   written as a reserved word. Not needed before inline assembly.
