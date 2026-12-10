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

**Where UBE is today:** the compiler builds itself.

- **Milestone (2026-12-10, UBE 0.0.63): UBE compiles itself.** The seed, made by VB6, compiles UBE's own
  source into a native 64-bit `ube.exe`. That compiler compiles the same source again into the very same
  program, byte for byte (only the link time differs), in about 27 seconds, and passes every test.

- **Works:** the smallest program that does something you can check. This compiles into a real 64-bit
  .exe of 2 KB, with no runtime, whose exit code is 42:

  ```vb
  Function Main() As Long
    Main = 42
  End Function
  ```

- **Also works:** whole-number variables, constants (also `Enum`) and expressions, hex and octal numbers, division
  (`\` and `Mod`), `Single` and `Double` (`1.5`, `2.5E-3`, `/`, as text with `&` and `CStr` and back), comparisons, logic operators, `Boolean`, `If`, `Do`, `While` and `For` loops,
  `Select Case`, `Sub` and `Function` with `ByVal`, `ByRef` and `Optional` parameters, named arguments (`F(B:=5)`), `Static` variables, variables of the module, line
  labels and `GoTo`, run-time errors (`Err`, `On Error`, `Resume`, `Err.Raise`, `WasError`), procedures in
  DLLs (`Declare`, `LongPtr`), user-defined types (members `N.A.L`, whole records `Y = X`, Functions
  that return one, `With`, `Len` and `LenB`), reading and writing memory (`VarPtr`, `PeekLong`,
  `PokeLong` and the other sizes), fixed-size arrays of whole numbers and of records, also in a `Type`
  (`Dim A(1 To 10) As Long`, up to 60 dimensions, `LBound`, `UBound`, `T(I).L`, `R.V(2)`, `Option Base`,
  large local arrays off the stack, dynamic arrays with `ReDim`, `ReDim Preserve` and `Erase`, also inside a `Type`, arrays as parameters), programs
  of several modules (also `Module2.S`), a library written in UBE (so far `Abs`, `Sgn` and the console), and the first
  strings (`Dim S As String`, `S = "text"`, `S = T & "x"`, comparisons, `Len`, `Mid$`, `Left$`, `Right$`,
  `AscW`, `ChrW$`, `String$`, the `Mid$` statement, String parameters and Functions that return a String,
  String constants, `vbCrLf` and the other built-in constants, `StrComp`, `InStr`, `CStr`, `CLng`, `Hex$`, `Join`, `StrPtr`, `Err.Description` (also a text of the program's own), a String stored into a Byte array, a whole array copied (`B = A`), `Select Case` on Strings, arrays of Strings, Strings in a `Type`, a String stored in a
  number and back), and the console (`Console.WriteLine "Hello"`, `S = Console.ReadLine()`, `Console.InKey()`,
  `Console.Color 14, 1`).
- **The console works:** most of the `Console` module is in place and tested. Writing text (`WriteLine`,
  `WriteText`) in every alphabet, reading lines (`ReadLine`, `AtEnd`) and single keys (`InKey`, `ReadKey`),
  and colors (`Color`, `ResetColor`). It works in a console window, also one Windows opens when a program
  is started by a double-click, and with input and output redirected to files or other programs (as UTF-8).
  Still to come: clearing the screen, moving the cursor and the window's title.
- **Tested:** over 2100 test cases, and a test that feeds the compiler over six thousand damaged files:
  it never crashes.
- **Next:** more of VB6 (functions of `Double` and `Single` such as `Int`, `Round` and `^`, `Currency`, `Date`, `Variant`, classes and objects), built
  with the self-built compiler; later an IDE, and Linux and macOS.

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

The seed then builds the 64-bit compiler from UBE's own source, `bootstrap\UBE64.vbp` (the same modules,
with the 64-bit Windows host):

```
bootstrap\ube.exe bootstrap\UBE64.vbp ube.exe
```

That `ube.exe`, in the UBE folder beside `std-lib`, is a native 64-bit program and builds itself the same
way. `tests\self-build.ps1 -Compiler bootstrap\ube.exe` does all of it and checks that the compiler built
by the seed and the one built by itself are the same program.

The repository's folders:

- `bootstrap`: the VB6 project that builds the seed (`UBE.vbp`), and the project UBE builds itself from
- `compiler`: the compiler itself, the part that works the same on every system.
- `host\windows`: the small part that talks to Windows (files, console, running LLVM): `modHost.bas` for
- `std-lib`: UBE's standard library, written in UBE and compiled into every program; what a program does
  not use is left out of it. `UBECore.vbp` lists the modules that are the same on every system, so the
  library is easy to open and edit (VB6 itself cannot run it). What is tied to one system is in its own
  folder: `win-lib` for Windows (listed in `win-lib\UBEWin.vbp`), later `lin-lib` and `mac-lib`.
- `tests`: every test case and the script that runs them (`tests\run-tests.ps1`), and the self-build check
- `media`: the logo and the icon.
- `change-log.txt`: the list of changes.

## Changes

The list of changes is in `change-log.txt`, newest first.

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
