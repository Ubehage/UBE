# UBE: Work in Progress

**UBE** is a compiler for the language of Visual Basic 6 that makes small, fast,
native 64-bit programs through LLVM.

<p align="center">
  <img src="media/logo.png" alt="UBE: Ube's Basic Experiment. Visual Basic, but out of the Kindergarten." width="900">
</p>

<p align="center"><sub><em>Dreamed up by an idiot. Brought to life with AI.</em></sub></p>

## A fresh start

UBE is being built from scratch, after a period of valuable experimenting.

## Vision

UBE keeps the readable syntax and direct workflow that made classic Basic easy to learn and productive to
use, and leaves its historical limits behind: fully 64-bit, native threads, managed memory and a portable
library. In the words of its creator: *"Close to C, with Basic's friendliness."*

The road ahead:

- **The compiler builds itself.** UBE is written in the part of VB6 it understands itself. VB6 builds it
  the first time (the *seed*); after that, UBE compiles its own source into a native 64-bit program.
- **Full VB6 syntax, plus UBE's additions**: `LongLong` and `LongPtr`, threads (`CallNew`, `SyncLock`),
  types that contain themselves, extensible native types and inline assembly.
- **A minimal compiler core.** Strings, arrays, objects, `Variant`, `Currency`, `Date` and VB6's functions
  are library code written in UBE. Programs need no runtime DLL.
- **An IDE** with the simplicity of the VB6 environment.
- **Linux and macOS**, through the self-built compiler.

## Project status

*UBE is in early development and is not ready for any use.*

**Where UBE is today:** at the very beginning.

- **Works:** the smallest program that does something you can check. This compiles into a real 64-bit
  .exe of 2 KB, with no runtime, whose exit code is 42:

  ```vb
  Function Main() As Long
    Main = 42
  End Function
  ```

- **Also works:** whole-number variables, constants and expressions, hex and octal numbers, division
  (`\` and `Mod`), comparisons, logic operators, `Boolean`, `If`, `Do`, `While` and `For` loops,
  `Select Case`, `Sub` and `Function` with `ByVal` and `ByRef` parameters, variables of the module, line
  labels and `GoTo`, run-time errors (`Err`, `On Error`, `Resume`, `Err.Raise`, `WasError`), procedures in
  DLLs (`Declare`, `LongPtr`), user-defined types (members `N.A.L`, whole records `Y = X`, Functions
  that return one, `With`, `Len` and `LenB`), reading and writing memory (`VarPtr`, `PeekLong`,
  `PokeLong` and the other sizes), fixed-size arrays of whole numbers and of records, also in a `Type`
  (`Dim A(1 To 10) As Long`, up to 60 dimensions, `LBound`, `UBound`, `T(I).L`, `R.V(2)`, `Option Base`,
  large local arrays off the stack), programs
  of several modules (also `Module2.S`), a library written in UBE (so far `Abs` and `Sgn`), and the first
  strings (`Dim S As String`, `S = "text"`, `S = T & "x"`, comparisons, `Len`, `Mid$`, `Left$`, `Right$`,
  `AscW`, `ChrW$`, `String$`, the `Mid$` statement, String parameters and Functions that return a String).
- **Tested:** over 1600 test cases, and a test that feeds the compiler over five thousand damaged files:
  it never crashes.
- **Next:** more strings (`Const` of a String, `Select Case` on Strings, Strings in a `Type` and in arrays).

## Frequently Asked Questions

- **Is UBE an attempt to create Visual Basic 7?**<br>
  No. twinBASIC carries the Visual Basic legacy forward, with a strong focus on compatibility with existing
  VB6 code. UBE is a different experiment: *what if we took a language designed for beginners and kept
  extending it until it could do virtually anything?*
- **Will UBE compile existing VB6 projects?**<br>
  Valid VB6 code is meant to compile. UBE keeps VB6's syntax but deliberately reconsiders some of what
  happens underneath, so certain VB6 quirks behave differently. Two examples: whole-number arithmetic is
  done in 64 bits, so a large result does not overflow halfway; and run-time errors never stop the program
  or show a message. The failing statement is skipped, and `Err` and `WasError` tell what happened.
  *If exact VB6 behavior is a requirement, twinBASIC is likely the better choice for you.*
- **Is UBE for beginners or experienced programmers?**<br>
  Both. A beginner should be able to write a simple program without first understanding memory management
  or compiler architecture. An experienced developer should be able to reach those capabilities when
  needed. Complexity is available, not mandatory.
- **Is UBE meant to replace Visual Basic, twinBASIC or other languages?**<br>
  No. UBE is being developed just because I want to.

## How UBE is being built

UBE is created by Ube, who defines the vision, product direction and final decisions. AI coding agents
help turn that direction into compiler code, tests and documentation. Their work is checked against
automated tests and Ube's requirements; project ownership and design authority remain with Ube.

## Building

Building UBE needs only VB6: open `bootstrap\UBE.vbp` and make it. That gives `ube.exe`, the *seed*, which
will one day compile UBE's own source. Making programs with it needs [LLVM](https://llvm.org) (clang and
lld) in `C:\Program Files\LLVM`, and UBE's standard library, the `std-lib` folder, which every program is
compiled with: UBE looks for it in its own folder and one folder up, so `ube.exe` made in `bootstrap`
finds it as it is. To use `ube.exe` somewhere else, copy the `std-lib` folder next to it. That is also how a
release of UBE is laid out: the programs (`ube.exe`, later the IDE) in the UBE folder, `std-lib` beside them.

```
ube Program.bas Program.exe
ube Program.UBE Program.exe
```

A program of several modules is a project file, `.UBE`, in the form of VB6's `.vbp` (a `.vbp` works too):
its `Module=<name>; <file>` lines name the modules.

The repository's folders:

- `bootstrap`: the VB6 project that builds the seed.
- `compiler`: the compiler itself, the part that works the same on every system.
- `host\windows`: the small part that talks to Windows (files, console, running LLVM).
- `std-lib`: UBE's standard library, written in UBE and compiled into every program; what a program does
  not use is left out of it. `UBECore.vbp` lists the modules that are the same on every system, so the
  library is easy to open and edit (VB6 itself cannot run it). What is tied to one system is in its own
  folder: `win-lib` for Windows (listed in `win-lib\UBEWin.vbp`), later `lin-lib` and `mac-lib`.
- `tests`: every test case and the script that runs them (`tests\run-tests.ps1`).
- `media`: the logo and the icon.

## Changes

- **0.0.40** (2026-12-09): String parameters and Functions that return a String. A `ByVal` String
  parameter gets a copy of its own; a `ByRef` one (also without `ByRef`) is the caller's variable, while
  `(S)`, an expression or a string in quotes passes a copy, as in VB6. A String Function's value starts
  empty at each call and goes back to the caller; when it is left by `Err.Raise`, the variable it was to be
  stored in keeps its String. A number passed for a String parameter, or a String for a number, is refused
  when compiling. Strings in a `Declare` are still not supported. Fixed: at the stack's limit (error 28),
  freeing a String could fail and leave it behind, and a String made there could report error 7 instead
  of 28.
- **0.0.39** (2026-12-09): the library is now the folder `std-lib`, with `UBECore.vbp` listing its modules.
  The parts that talk to Windows (getting memory, copying and comparing it) moved to `std-lib\win-lib`
  (`UBEWin.vbp`), so `Strings` is the same code on every system. A missing or damaged Windows part, or one
  of its modules with the name of another library module, gives a message. Programs are unchanged.
- **0.0.38** (2026-12-09): `String$` with a character code. `String$(3, 65)` is "AAA": the number is a
  Unicode character, 0 to 65535, the same on every PC (VB6 keeps only its low byte and reads 128 to 255
  through the PC's code page). A code outside 0 to 65535 is error 5.
- **0.0.37** (2026-12-09): string functions. `Mid$`, `Left$`, `Right$`, `ChrW$` and `String$` (also
  written without `$`) and `AscW`, with the errors VB6 gives (`Mid$(S, 0)` is error 5). `AscW` gives 0
  to 65535, where VB6 gives a negative number above 7FFF. `Mid$` far past the end gives "" where VB6
  gives error 5 at 2147483646 and up (a 32-bit limit). `String$` repeats a String (`String$(3, "ab")` is
  "aaa"); with a character code it is not supported yet. A number where a String is needed, or a String
  where a number is needed, is refused when compiling, as for `+`. The `Mid$` statement
  (`Mid$(S, 2, 1) = "Z"`) puts characters into a String variable; its length never changes. `$` on
  other names says "not supported yet".
- **0.0.36** (2026-12-09): joining and comparing strings. `&` joins Strings, whole numbers (written in
  decimal) and Booleans (written `True` or `False`, as VB6 does), so `"x" & 5` is "x5" and `5 & 6` is "56";
  `+` of two Strings joins them too. `=`, `<>`, `<`, `>`, `<=` and `>=` compare two Strings character by
  character, as VB6's default does (`"A" = "a"` is False). `Len` works on a joined String. Strings made
  along the way are freed right after use, also when the statement fails. `+` or a comparison of a String
  and a number is refused when compiling (VB6 would read the String as a number): write `"1" & 5`.
- **0.0.35** (2026-12-09): the first strings. `Dim S As String` in procedures and modules (also `Public`
  across modules), strings in quotes, `S = "text"`, `S = T` (a copy of its own), `Len` and `LenB` of a
  String and of a string in quotes, and `VarPtr(S)`. Characters are UTF-16, as in VB6, so an emoji counts 2
  in `Len`. A String's memory goes back when it gets a new value and when its procedure ends, however it
  ends. The work is done by library code written in UBE (`library\Strings.bas`). Everything else with
  strings (`&`, comparisons, parameters, `Mid$` ...) still says "not supported yet". The library's own calls
  to Windows no longer change `Err.LastDllError`.
- **0.0.34** (2026-12-09): UBE's library. Its modules are written in UBE, in the folder `library`, and are
  compiled with every program; what a program does not use is left out, so a program that uses none of it
  is as small as before. A program's own names always win over the library's (its procedures, variables
  and module names), and the library never sees the program's names. The first part is VB6's `Abs` and
  `Sgn` for whole numbers (also as `Math.Abs`). `Abs` gives a `LongLong`, as whole numbers in UBE are
  64-bit, so `Abs` of the smallest `Long` is 2147483648 where VB6 overflows; it fails only when stored into
  a `Long`. `Abs` of the smallest `LongLong` is error 6. Without the library UBE stops with a message that
  says where it looked.
- **0.0.33** (2026-12-09): a local array of more than 64 KB no longer uses the stack: its memory comes from
  the system at each call (all 0, as before) and goes back when the procedure ends, also by `Exit`,
  `Err.Raise` or its handler. So `Dim A(100000000) As Long` (400 MB) now works where it was error 28, and
  recursion with large arrays goes as deep as memory allows. Without memory for such an array the call
  fails with error 7 (Out of memory) in the caller, whose statement is abandoned; for `Main` the program
  ends with exit code 7. `Option Base 1` makes the module's arrays start at 1 where they leave the lower
  bound out (`Dim A(3)` is `1 To 3`), but not the arrays in a `Type`, as in VB6. Refused when compiling,
  as in VB6: `Option Base` other than 0 or 1, twice in a module, after the module's first array (also one
  in a `Type`), or after a procedure.
- **0.0.32** (2026-12-09): arrays as members of a `Type`: `V(1 To N) As Long`, of several dimensions, and of
  records (`A(1 To 2) As TA`). Their bounds are constant expressions, also with `Public` constants of other
  modules. The layout is VB6's (`Len` counts each element). Elements are used like variables everywhere a
  record can be reached: `R.V(2) = 5`, `.V(I)` inside `With`, `T(1).V(3)`, `W.W.V(1)`, `R.A(2).L`,
  `MakeV(1).V(2)`, passed `ByRef`, `VarPtr(R.V(1))`, `Len(R.V(1))`; `LBound(R.V)` and `UBound(M.M, 2)`
  give the bounds, and a whole record copies its arrays. Refused when compiling: a whole array where a
  value is needed (`R.V = X.V`, `L = R.V`), a member that is no array used with an index, and bounds that
  are no constants. Not yet: dynamic arrays in a `Type` (`V() As Long`), and `LBound`/`UBound` of an array
  in an element's record (`LBound(T(1).A)`). Fixed: 0.0.31 took a whole array of records where a record
  was needed (`X = T`, `With T`) and members after an array's name (`T.L`), and silently used its first
  element; these are now refused. Messages about an index after a member that is no array now end in
  "(VB6: Expected array)".
- **0.0.31** (2026-12-09): arrays of records: `Dim T(10) As TA`, in procedures and modules (also `Public`,
  and of another module's `Public Type`). An element is a record: its members are used like variables
  (`T(I).L = 5`, `X = O(1).A.L`, passed `ByRef`, `VarPtr(T(1).L)`), a whole record can be stored into an
  element and read out of one (`T(0) = X`, `Y = T(2)`, `T(0) = Make(1)`), and an element can be passed to a
  record parameter, which then changes the element itself. `With T(I)` stays on the element it started
  with, as in VB6, even when `I` changes inside the block. Refused when compiling: an element of a record
  where a number is needed, a record of another `Type`, and members of an array of numbers.
- **0.0.30** (2026-12-09): fixed-size arrays of whole numbers and `Boolean`, in procedures and modules
  (also `Public`, used from other modules): `Dim A(10) As Long` is `0 To 10`, `Dim M(1 To 2, 1 To 3)`
  has two dimensions, up to 60. Bounds are constant expressions. An element is used like a variable
  (`A(I) = 5`, `X = M(1, 2)`, passed `ByRef`, `VarPtr(A(0))`, `Len(A(0))`), and `LBound(A)`, `UBound(M, 2)`
  give the bounds. The index is worked out before the value, as in VB6; an index outside the bounds is
  run-time error 9 and nothing is stored. Refused when compiling: a constant index outside the bounds,
  the wrong number of indexes, a dimension the array does not have, and a whole array where a value is
  needed (`X = A`, `B = A`). Not yet: dynamic arrays (`ReDim`), arrays of records, arrays in a `Type`, an
  element as a `For` counter, and arrays over 2 GB. A local array lives on the stack, so a very large one
  is error 28 for now. A call `X()` of a variable that is no array now says so ("X is no array: it is a
  variable, not a Function").
- **0.0.29** (2026-12-09): fixed: a procedure whose local records add up to more than a few KB could not be
  made (the linker missed `__chkstk`, `memset` and `memcpy`, which UBE now brings itself, so programs still
  need no C library). The stack check before a call now counts the frame of the procedure it calls, so
  even large frames end in error 28 (out of stack space) instead of a crash; a `Main` too large for the
  stack ends the program at once with exit code 28.
- **0.0.28** (2026-12-09): reading and writing memory, built in with nothing to declare. `VarPtr(X)` gives
  the address of a variable or a member (a `LongPtr`); `PeekByte`, `PeekInteger`, `PeekLong`, `PeekLongLong`
  and `PeekLongPtr` read at an address, `PokeByte` ... `PokeLongPtr` write there (`PokeLong VarPtr(X), 5`).
  An address with no memory, or memory that may not be written, is run-time error 5, never a crash. A
  value that does not fit is error 6. `VarPtr` of a number, constant, expression or Function result is
  refused (it would be the address of a temporary copy), and so are `VarPtr` and `PeekLong` as statements.
  A program's own `VarPtr` or `PeekLong` still wins.
- **0.0.27** (2026-12-09): `With ... End With` on a record: a variable, members of one, or a Function's
  record (`With Make(5)` calls it once). Inside, `.L`, `.A.L` and `.A` are its members, wherever a name
  may stand (`.L = 5`, `Bump .L`, `Y = .A`); Withs may be nested (`With .A`). As in VB6, a With on a
  variable sees later changes to it, and a With block entered by GoTo is not set: its dots fail with
  run-time error 91.
- **0.0.26** (2026-12-09): Whole records, and their sizes. `Y = X` copies a record (also nested ones and
  those of the module or another module); a Function may return a record (`Y = Make(42)`, `Make(7).L`,
  `MakeN(8).A.L`), and its record can be passed to a record parameter. A record of another Type is
  refused, as in VB6. `Len(X)` and `LenB(X)` give the size of a variable, a member or a record, as in VB6:
  `Len` of a record adds its members' sizes, `LenB` is its size as laid out (`LongPtr` counts 8). `Len`
  and `LenB` are now keywords, as in VB6, so they can no longer be the name of a variable or a procedure.
  A record larger than 64 KB, which VB6 refuses too, is not supported yet (before, a very large Type was
  laid out wrongly).
- **0.0.25** (2026-12-09): User-defined types. `Type ... End Type` (also `Public`, `Private`, `Global`)
  with whole-number members and records of earlier Types; records in procedures and modules, `Public`
  ones across modules, `Dim X As Module2.TP`. Members are read, set and passed ByRef like variables
  (`N.A.L = 5`, `Bump X.L`), and a record goes ByRef to a record parameter. As in VB6, members start at
  0, a member may be named like a keyword, and a record is no value (`X + 1` is refused). Records are laid
  out as on 64-bit Windows.
- **0.0.24** (2026-12-09): Calling the operating system. `LongPtr` holds a pointer or a handle (64 bits).
  `Declare Function GetTickCount Lib "kernel32" () As Long` calls a procedure in a DLL, with `Alias` (a
  name or `"#<number>"`), `ByVal` and `ByRef` whole-number parameters, `Public` and `Private`. As in VB6,
  the DLL is loaded at the first call; when it or the procedure is missing, the statement fails with error
  53 or 453. `Err.LastDllError` is the error the last DLL call left, and only `Err.Clear` clears it. Not
  yet: `String`, `As Any` and `Optional` parameters.
- **0.0.23** (2026-12-09): Run-time errors in full. Line labels and `GoTo` (`Retry:`, or a line number
  such as `10`). `Err` or `Err.Number` is the number of the last run-time error, `Err.Clear` clears it,
  and `Err = 5` sets it; UBE's own `WasError` is True once after each error:
  `X = A \ B: If WasError Then ...`. `On Error GoTo Fail` sends an error to the label `Fail`, where
  `Resume Next`, `Resume` or `Resume <label>` goes back; `On Error GoTo 0` turns the handler off, and
  `On Error Resume Next` means the same in UBE, since errors never stop a program. `Err.Raise 1001` goes
  to the handler, or without one leaves the procedure, and the caller's statement fails. As in VB6, `Err`
  keeps an error until it is cleared, a jump may go into a loop or out of it, and a program's own `Err`
  wins over UBE's. Unlike VB6, an error inside a handler skips its statement instead of leaving the
  procedure, and `Resume Next` after a failed `If` condition goes on as if it were False.
- **0.0.22** (2026-12-09): `Const`, in modules (`Public`, `Private`, `Global`) and in procedures, for whole
  numbers and `Boolean`. As in VB6, a constant without a type takes the type of its value, a constant can use
  the constants above it and the `Public` ones of other modules, and a value too large for its type is
  refused. Constants are worked out when the program is compiled, in 64 bits and more like everything else
  (`Const BIG = 3000000000 * 4` works). String constants come with strings.
- **0.0.21** (2026-12-09): Hex and octal numbers (`&HFF`, `&O17`) and the type characters `%` (Integer),
  `&` (Long) and `&&` (LongLong) on numbers. As in VB6, hex and octal numbers have a sign: `&HFFFF` is -1
  and `&HFFFF&` is 65535. Beyond 32 bits, where VB6 refuses them, they are a LongLong (`&H100000000`).
  A number too large for its type character, such as `40000%`, is refused.
- **0.0.20** (2026-12-08): Names with their module in front: `Module2.S`, `Call Module2.S(7)`,
  `X = Module2.F`, `Module2.G = 1`, `For Module2.G = 1 To 3`. As in VB6, this picks one of two `Public` names
  of the same name, works for the module's own `Private` names too, and passes a variable `ByRef` as
  itself. A variable or procedure named like the module hides the module, and inside a `Function` its own
  name with the module in front calls it again. The project's name in front (`Program.Module2.S`) is not
  supported yet.
- **0.0.19** (2026-12-08): Programs of several modules: `ube Program.UBE Program.exe` compiles a project
  file in VB6's `.vbp` form (a `.vbp` works too). As in VB6, a module sees its own names first, then the
  `Public` procedures and variables of the other modules; `Private` ones and those declared with `Dim` stay
  in their module; a name that two other modules make `Public` is refused where it is used ("ambiguous");
  a program has one `Main`, in any module. Forms, classes and other parts of a project are refused as not
  supported yet.
- **0.0.18** (2026-12-08): `ByRef` parameters, VB6's default: `Sub S(V As Long)` or `ByRef V As Long`. A
  variable passed to one is changed by the procedure. Anything else is passed as a copy: a number, an
  expression, or a variable in parentheses (`S (X)`, `Call S((X))`). As in VB6, a variable of another type
  than the parameter is refused ("ByRef argument type mismatch"); in parentheses it is converted.
- **0.0.17** (2026-12-08): `ByVal` parameters and arguments: `S 1, 2`, `Call S(1, 2)`, `F(1, 2)`. As in
  VB6, arguments are worked out left to right, and one that does not fit its parameter's type is a run-time
  error (6): the call is not made. Parameters without `ByVal` are `ByRef` in VB6; they come next and are
  refused until then.
- **0.0.16** (2026-12-08): variables of the module (`Dim`, `Private`, `Public`, `Global` before the first
  procedure); they keep their values between calls, and a procedure's own variable of the same name wins.
  A name and a colon at the start of a line (`Bump:`) is a line label in VB6, not a call: UBE 0.0.15 called
  it, and now refuses it until labels are supported.
- **0.0.15** (2026-12-08): `Sub` and `Function` (without parameters yet), in any order, `Public` or
  `Private`; calls with and without `Call`; `Exit Sub` and `Exit Function`; recursion. Inside a Function,
  its name reads its value, as in VB6, so `Main = Main + 1` now works. Calling too deep never crashes a
  program: the call is not made, and it is a run-time error (28).
- **0.0.14** (2026-12-08): whole-number division `\` and `Mod`, with the same results and order as VB6, on
  values of any size up to 128 bits. Division by 0 is a run-time error (11) that skips the statement. UBE
  divides with its own code, so programs still need no C library.
- **0.0.13** (2026-12-08): if the value after `Select Case` fails with a run-time error, no `Case` can
  match, so `Case Else` runs.
- **0.0.12** (2026-12-08): `Select Case` with lists, ranges (`1 To 5`), comparisons (`Is > 5`) and
  `Case Else`.
- **0.0.11** (2026-12-08): a `For` loop's start, end and step must each fit the counter's type, as in VB6;
  otherwise the loop is skipped.
- **0.0.10** (2026-12-08): `For ... Next` with `Step`, `Next I, J`, and `Exit For`. As in VB6, the start,
  the end and the step are worked out once, when the loop starts; if one of them fails, the loop is
  skipped.
- **0.0.9** (2026-12-08): a loop whose condition fails with a run-time error is left: the program goes on
  after the whole loop, as in VB6 with `On Error Resume Next`.
- **0.0.8** (2026-12-08): loops: `Do ... Loop` with `While` or `Until` at either end, `While ... Wend`,
  `Exit Do`, and UBE's `Exit Loop`, which leaves every loop at once. Loops nest as deeply as needed.
- **0.0.7** (2026-12-08): running the compiler in the VB6 IDE no longer closes VB6 when it finishes. The
  exit code is set only by the compiled `ube.exe`.
- **0.0.6** (2026-12-08): `If`: block `If`/`ElseIf`/`Else`/`End If`, nested as deeply as needed, and the
  one-line `If ... Then ... Else ...`; several statements on a line with `:`. A condition that fails with a
  run-time error counts as False.
- **0.0.5** (2026-12-08): comparisons (`=`, `<>`, `<`, `>`, `<=`, `>=`), `Not`, `And`, `Or`, `Xor`, `Eqv`,
  `Imp`, `True` and `False`, and `Boolean` variables, with the same results and order as VB6.
- **0.0.4** (2026-12-08): local variables: `Dim X As Long` (also `Byte`, `Integer`, `LongLong`), several in one
  `Dim`, `Let`. A variable must be declared before it is used. A value that does not fit a variable's type
  is a run-time error that skips the statement.
- **0.0.3** (2026-12-08): whole-number expressions: `+`, `-`, `*`, signs and parentheses, worked out in
  128 bits, so a value on the way may be as large as needed. A result that does not fit where it is stored
  is a run-time error: the statement is skipped and the program goes on, as UBE's errors are silent.
- **0.0.2** (2026-12-08): the first programs. `Sub Main()` and `Function Main() As Long` with
  `Main = <whole number>` compile into native 64-bit programs through LLVM; the value of `Main` is the exit
  code. Source files may be UTF-8 (with or without the mark) or in the machine's code page, with any line
  ends. Everything else is refused with a message that names the line and column.
- **0.0.1** (2026-12-08): `ube.exe` exists. Run as `ube <source file> <output program>`, it checks its
  arguments and both files, and refuses every source with a clear message: it cannot compile anything
  yet.

## License and credits

UBE is open-source software. See [LICENSE](LICENSE) for license terms and
[CONTRIBUTORS.md](CONTRIBUTORS.md) for project credits.

## Support development

UBE is free and open-source. Donations are appreciated and help the project progress faster. You can
support it through [GitHub Sponsors](https://github.com/sponsors/Ubehage) or
[PayPal](https://www.paypal.me/Ubehage).

## Community

Join the [UBE Discord](https://discord.gg/XZjSw6wxhR) to suggest ideas, report bugs, and follow
development.
