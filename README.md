# UBE — Work in Progress

**UBE** is a new native, 64-bit programming language and compiler inspired by classic Visual Basic 6.

<p align="center">
  <img src="media/logo.png" alt="UBE — Ube's Basic Experiment. Visual Basic, but out of the Kindergarten." width="900">
</p>

<p align="center"><sub><em>Dreamed up by an idiot. Brought to life with AI.</em></sub></p>

## Vision
UBE keeps the readable syntax and direct workflow that made classic Basic easy
to learn and productive to use. It adds clearly defined modern behavior,
strict types, native threads, managed memory, portable libraries, and a fully
64-bit toolchain.

UBE programs should compile to small, fast native executables. The compiler and
standard library are intended to remain understandable, dependency-minimal,
and portable across supported operating systems.

The long-term goal is a complete native development system:

- the UBE language and optimizing compiler;
- a portable standard library written in UBE;
- source-level debugging;
- a responsive native IDE with the simplicity of the VB6 environment; and
- tools for building, testing, packaging, and maintaining UBE programs.


## Project status
*UBE is in early development and is not ready for production use.*

**Where UBE is today**

The compiler runs on 64-bit Windows, is written in UBE itself, and can build
itself. It handles the core of the language: procedures, numbers, text, arrays,
custom types and simple classes. Much of the language, most of the standard
library, the debugger and the IDE are not built yet.

**What is happening now**

In November 2026 the AI side of the project moved to Claude, made by Anthropic.
Before any new features are added, Claude is putting the existing work in order:

1. Tidying the project's documentation and instructions. *Done.*
2. Rebuilding the compiler from scratch and checking that every existing test
   still passes. *Done.*
3. Cleaning up the compiler and standard-library code so it is easier to read
   and maintain, without changing what it does. *In progress.*
4. Checking the language specification against the project's vision. *Done.*
   The check found that the earlier specification had drifted away from Visual
   Basic in many places. It has been replaced by a short definition: UBE is
   Visual Basic 6 plus a small number of deliberate additions.
5. Bringing the grammar and the compiler in line with that definition.
   *In progress.* Finished so far: source files start exactly as Visual
   Basic 6 writes them, names may carry VB6's type characters
   (`Dim s$`, `Const MAX = 10`), and the forms that Visual Basic 6 does not
   have (`Dim x As Long = 1`, `IsNot`, `Exit While`) are gone from the
   compiler and from its own source. (`Exit Loop` was removed with them by
   mistake; it is an addition of UBE's and is coming back.) The VB6 statements the
   compiler does not have yet are being added one at a time: `Select Case`,
   `With`, `Enum`, `Optional` parameters, `ReDim`, `Erase` and `Property`
   procedures work, and so does `Declare`, so a program can call Windows
   functions with numbers, text and custom types. `GoSub`, `Return`, `On … GoTo`
   and `On … GoSub` work too. A program can read and write files by number: text
   files (`Open`, `Line Input #`, `Input #`, `Print #`, `Write #`, `Close`)
   and binary files (`Get`, `Put`, `Seek`). That finishes the statements. The
   values VB6 has are being brought in line next: a number becomes text as
   VB6 writes it, and text becomes a number as VB6 reads it, both with your
   system's decimal sign (`"1.000,5"` is 1000.5 where the decimal sign is a
   comma). The conversion functions are there: `CLng`, `CDbl`, `CStr` and
   their relatives, `Hex`, `Oct`, `Str`, `Val`, `Int` and `Fix`. A number
   written in a program now has the type VB6 gives it (`30000` is an
   `Integer`, `&HFFFF` is -1), and so has the result of arithmetic on two
   numbers. Two things are deliberately not as in VB6. A constant expression
   is not held to the size of the numbers in it, so
   `Const Number As Long = 30000 + 30000` is 60000 and not an overflow. And
   arithmetic on whole numbers does not stop at VB6's 16-bit limits: with an
   `Integer` of 30000, `Total = Count * 1000` is 30000000 where VB6 stops with
   an overflow. (Today it works in 32 bits; UBE's definition asks for 64, and
   that is being built.) The rest of VB6's arithmetic is there too: `Xor`, `Eqv` and
   `Imp`, a `Boolean` or a text used as a number (`"5" + 5` is 10), and
   `And`, `Or` and `Not` on a number with a fraction. `LBound` and `UBound`
   give the bounds of an array. Every operator works on a `Variant`, with
   the results Visual Basic 6 gives: one test program was built by both,
   and its 3,766 answers agree apart from the 32-bit rule above. `Empty`
   and `Null` can be written as values and behave as in VB6: `Null` spreads
   through a calculation, counts as not true in an `If`, and cannot be
   given to a variable of a declared type. A declaration without a type
   (`Dim x`, a parameter, a `Function`) is a `Variant`, and a number or an
   expression can be handed to a `ByRef` parameter, as in VB6. An `Optional`
   parameter can be a `Variant`, and `IsMissing` tells whether its argument
   was left out. The rest of `Variant` (`ParamArray`, `For` with a `Variant`
   counter), `Date` and `Currency` follow.
6. Checking the compiler against the real Visual Basic 6. *Done in December
   2026.* Every part of the language was compared with programs built by
   VB6 itself, and each difference was checked a second time. About sixty
   places were found where the compiler behaved differently from VB6 for no
   good reason, such as `Dim` clearing a variable each time it is passed, or
   recursion stopping at 256 calls. They are listed, with VB6's exact
   answers, in [`compiler/vb6-measurements/`](compiler/vb6-measurements/),
   and are being corrected one by one.
7. Repairing the foundations. *Starting.* The way the compiler stores text,
   objects and other values does not fit Visual Basic: text is slow and
   cannot be changed in place, and objects are not freed the moment they
   are no longer used. These parts are being replaced step by step, while
   the compiler keeps building itself after every step.

**After that**

Work returns to the language itself: filling in the Visual Basic features that
are still missing, designing the two additions that go furthest beyond VB6
(self-referencing types and extensible native types), and growing the standard
library. Then come the debugger and the IDE.

See the [language definition](lang-doc/language-spec.md), the
[build instructions](compiler/README.md) and the
[development plan](project-docs/Development-Plan.md) for details.


## Frequently Asked Questions
- Is UBE an attempt to create Visual Basic 7?<br>
  **No.**<br>
  TwinBASIC is carrying the Visual Basic legacy forward, with a strong focus on compatibility with existing VB6 code.<br>
  UBE is a different experiment.<br>
  The idea behind UBE is simple: <i>What if we took a language designed for beginners and kept extending it until it could do virtually anything?</i><br>
  UBE takes inspiration from the simplicity, readability and accessibility of classic Visual Basic, but does not consider VB6 Runtime-compatibility a design requirement.<br>
- So, what exactly is UBE?<br>
  UBE is an attempt to build a powerful, modern, general-purpose programming language around the original philosophy of BASIC: Programming should be understandable, approachable and enjoyable.<br>
  The goal is not to make a simpler language. It is to make advanced capabilities accessible through a simple language.<br>
  In other words, UBE aims to preserve VB's friendliness without preserving its historical limitations.<br>
- What makes UBE different from Visual Basic 6?<br>
  Several things, both internally and in the language itself:
  - **A minimal compiler core.**<br>
    UBE's compiler is designed to understand only the essential building blocks of the language. Much of the higher-level functionality is implemented in a separate standard library.<br>
  - **Extensible native types.**<br>
    UBE aims to allow developers to define their own native data types, including their memory representation and how values are initialized, accessed and destroyed.<br>
  - **Modern compilation.**<br>
    UBE uses LLVM as its backend, allowing the compiler to target different architectures without requiring a separate code generator for each platform.<br>
  - **Strict declarations, friendly conversions.**<br>
    Variables must be explicitly declared and types are checked, but the runtime still supports convenient automatic conversions where they make sense.<br>
  - **A different approach to runtime errors.**<br>
    Runtime errors happen silently. A failed function or statement returns nothing and aborts the whole statement it is part of. Err records the error information, and WasError tells whether an error has happened. An enabled handler can redirect execution. Err.Raise exits the raising procedure immediately, so it must perform its own resource cleanup beforehand.<br>
- Will UBE compile existing VB6 projects?<br>
  **Yes. All valid VB6 code is intended to compile in UBE.**<br>
  UBE preserves VB6 syntax while deliberately reconsidering some of its underlying semantics, including error handling, type conversions, and other runtime behaviors.<br>
  This means existing VB6 code will compile without modification, but certain VB6 quirks may behave differently.<br>
  *If exact VB6 behavior is a requirement, TwinBASIC is likely the better choice for you.*
- Is UBE designed for beginners or experienced programmers?<br>
  **Both.**<br>
  A beginner should be able to write a simple program without first understanding memory management, compiler architecture or complex type systems.<br>
  An experienced developer should be able to access those capabilities when needed.<br>
  Complexity is available, not mandatory.<br>
- Is UBE ready for production use?<br>
  **Not yet.**<br>
  UBE is under active development.<br>
- Is UBE intended to replace Visual Basic, TwinBASIC or other programming languages?<br>
  **No.**<br>
  UBE is being developed just because I want to.<br>


## How UBE is being built
UBE is created by Ube, who defines the vision, product direction, and final
decisions. AI coding agents help turn that direction into specifications,
compiler code, tests, documentation, and project tooling.

The agents work inside repository-defined boundaries. Their work is reviewed
against the language specification, automated tests, and Ube's requirements.
AI is used as an engineering tool; project
ownership and design authority remain with Ube.

## First public-release goals

- Familiar Basic syntax with clearly defined modern behavior.
- Small, fast 64-bit native programs.
- Reliable compilation with support for multithreaded builds.
- A reusable, portable standard library.
- Clear diagnostics, debugging support, and complete offline documentation.

## Development builds

The compiler is not yet available as a packaged release. To build it yourself
you need VB6 and LLVM/Clang: VB6 builds a small starter compiler, which builds
the real compiler, which can then rebuild itself. See the
[bootstrap documentation](bootstrap/README.md) for the first step and the
[compiler build instructions](compiler/README.md) for the rest.

## Repository guide

- [docs/](docs/index.html) — the UBE language manual, readable offline
- [lang-doc/](lang-doc/README.md) — the language specification and grammar
- [project-docs/](project-docs/README.md) — architecture and development roadmap
- [compiler/](compiler/README.md) — the UBE compiler, written in UBE
- [std-lib/](std-lib/README.md) — UBECore, the standard library
- [bootstrap/](bootstrap/README.md) — the VB6 starter compiler that builds the first UBE compiler
- [runtime/](runtime/README.md) — support code that every compiled UBE program includes
- [samples/](samples/README.md) — plans for the sample programs
- [Workplan.md](Workplan.md) — the current work checkpoint

## License and credits

UBE is open-source software. See [LICENSE](LICENSE) for license terms and
[CONTRIBUTORS.md](CONTRIBUTORS.md) for project credits.

## Support development

UBE is free and open-source. Donations are appreciated and help the project
progress faster. You can support it through
[GitHub Sponsors](https://github.com/sponsors/Ubehage) or
[PayPal](https://www.paypal.me/Ubehage).

## Community

Join the [UBE Discord](https://discord.gg/XZjSw6wxhR) to suggest ideas, report
bugs, and follow development.
