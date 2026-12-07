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

UBE is being rebuilt from scratch to a new, checked
[design](project-docs/Target-Design.md): a small compiler core, with `String`,
`Variant`, arrays, objects and the runtime support written in UBE as library
code. The compiler's own source is valid VB6, so VB6 builds the first
compiler directly. Nothing compiles yet. The earlier compiler is kept under
the Git tag `old-compiler-final`.

**What is happening now**

The VB6 bootstrap is finished: the project that VB6 turns into the first
compiler, with the host modules that connect it to Windows. It builds on a
clean Windows 11 with VB6, and all its tests pass there. The first library
module is in: the one table of VB6's rules for operators and conversions.
The second is in too: the code that lets the compiler work out decimal
numbers in your source exactly as the finished program would at run time.
An independent review found a crash and some smaller faults; they are fixed,
and the code now passes almost 13 million test cases. Along the way UBE
settled how numbers are shown as text: always correctly rounded, where VB6
sometimes gets the last digit wrong.

Work on the compiler's front end, the part that reads and checks your
source, has begun. The compiler now reads a project file and all its source
files, and reports any mistake in the project file with the exact line and
column, without ever crashing on a damaged file. It reads the source text in
UTF-8 or in an older Windows code page, the same way on every system, and
splits it into words, numbers, strings and symbols just as VB6 does. It now
also understands the structure of VB6 code: every statement, declaration and
expression, with VB6's own error messages, and it reads the compiler's own
source without a single complaint. It understands UBE's own additions too:
inline assembly, native types and the words for multithreading. It can now
also work out constant values while it builds, exactly as the finished
program would: every operator and conversion, with whole numbers that never
overflow while 128 bits can hold them, checked against more than 6,000
answers, many of them recorded from VB6 itself. Along the way the tests
found a VB6 rule nobody had written down, which UBE now follows too. It now
also understands `#If` and `#Const`, which choose the lines a build uses. They
behave exactly as in VB6, checked against more than a hundred small programs
built with VB6 itself. Next comes collecting each file's declarations.

See the [language definition](lang-doc/language-spec.md) and the
[roadmap](compiler/Roadmap.md) for details.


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
    UBE aims to allow developers to define their own native data types, including their memory representation and how values are accessed and destroyed.<br>
  - **Modern compilation.**<br>
    UBE uses LLVM as its backend, allowing the compiler to target different architectures without requiring a separate code generator for each platform.<br>
  - **Strict declarations, friendly conversions.**<br>
    Variables must be explicitly declared and types are checked, but the runtime still supports convenient automatic conversions where they make sense.<br>
  - **A different approach to runtime errors.**<br>
    Runtime errors happen silently. A failed function or statement returns nothing and aborts the whole statement it is part of. Err records the error information, and WasError tells whether an error has happened. An enabled handler can redirect execution. Err.Raise goes to the raising procedure's own error handler when one is enabled and not already running; under On Error Resume Next the next statement runs; otherwise Err.Raise exits the raising procedure immediately, so it must perform its own resource cleanup beforehand.<br>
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

The compiler is not yet available as a packaged release. Building it needs
only VB6 and LLVM/Clang, and no scripts: open `bootstrap\UBE-Bootstrap.vbp` in
VB6 and make it. That gives the *seed*, the compiler's own source built by
VB6. Run once, the seed builds the compiler, which then builds itself twice
and checks that both results are identical. The compiler itself is not
written yet, so today the seed only checks its command line and reports what
is missing. See the [bootstrap documentation](bootstrap/README.md).

## Repository guide

- [docs/](docs/index.html) — the UBE language manual, readable offline
- [lang-doc/](lang-doc/README.md) — the language specification and grammar
- [project-docs/](project-docs/README.md) — the design, architecture and development roadmap
- [compiler/](compiler/README.md) — the UBE compiler, written in UBE, and its tests
- [std-lib/](std-lib/README.md) — UBECore, the standard library, including the runtime support every program uses
- [bootstrap/](bootstrap/README.md) — the VB6 project and host modules with which VB6 builds the first compiler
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
