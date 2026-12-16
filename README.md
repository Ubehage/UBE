# UBE: Work in Progress

**UBE** is a compiler for the language of Visual Basic 6 that makes small, fast,
native 64-bit programs through LLVM.

<p align="center">
  <img src="media/logo.png" alt="UBE: Ube's Basic Experiment. Visual Basic, but out of the Kindergarten." width="900">
</p>

<p align="center"><sub><em>Dreamed up by an idiot. Made real with AI.</em></sub></p>

## Vision

UBE keeps the readable syntax and direct workflow that made classic Basic easy to learn and productive to use, and leaves its historical limits behind: fully 64-bit, native threads, managed memory and a portable library.

The road ahead:

- **The compiler builds itself.** UBE is written in the part of VB6 it understands itself. VB6 builds it the first time (the *seed*); after that, UBE compiles its own source into a native 64-bit program. :heavy_check_mark:
- **Full VB6 syntax, plus UBE's additions**: `LongLong` and `LongPtr`, threads (`CallNew`, `SyncLock`), types that contain themselves, extensible native types and inline assembly. :construction:
- **A minimal compiler core.** Strings, arrays, objects, `Variant`, `Currency`, `Date` and VB6's functions are library code written in UBE. Programs need no runtime DLL. :construction:
- **An IDE** with the simplicity of the VB6 environment.
- **Linux and macOS**, through the self-built compiler.

## Project status

*UBE is in early development and is not ready for any use.*

**Where UBE is today:** the compiler builds itself.

### "Hello World!" in UBE
```vb
Option Explicit
Option Console

Function Main() As Long
  Dim Answer As String

  Console.Show
  Console.WriteLine "Hello world!"
  Console.WriteText "Type a number: "
  Answer = Console.ReadLine()
  Console.WriteLine "You typed " & Answer & ". It is the exit code."
  Main = Val(Answer)
End Function
```
  
`Hello.exe` is a native 64-bit program of about 45 KB that needs no runtime DLL. A program starts in `Sub Main()`, or in `Function Main() As Long`, whose value is the program's exit code: after the run above, `echo %ERRORLEVEL%` in the command prompt shows the number that was typed.

### What UBE can do today

**UBE compiles itself.** VB6 builds UBE the first time. From then on, UBE turns its own source code into a
native 64-bit compiler, and that compiler rebuilds itself into exactly the same program.

The programs UBE makes are real 64-bit Windows programs, often just a few KB, and they need no runtime DLL.
In them you can use:

- **Numbers of every kind:** whole numbers, decimals, `Currency` and dates, with all the arithmetic and
  VB6's math, conversion and date functions.
- **Text:** strings and most of VB6's string functions.
- **Collections of data:** arrays, both fixed and resizable, and your own types (`Type`).
- **Variants**, which hold any kind of value, just as in VB6.
- **Classes and objects:** your own classes with properties and methods, and `As Object`. Memory is cleaned
  up for you, even when objects refer to each other.
- **Program flow:** `If`, `Select Case`, every kind of loop, and VB6's error handling (`On Error`).
- **Subs and Functions,** programs made of several modules, and calls into Windows DLLs.
- **A console** for writing text, reading input and keys, and using colors (QBasic's 16, or any RGB color).

**Tested:** almost 2,500 test cases, plus a test that feeds the compiler thousands of damaged files. It
never crashes.

### What's next

- UBE's own additions to the language, such as threads.
- An IDE, as simple to use as VB6's.
- Linux and macOS.

## Frequently Asked Questions

- **Is UBE an attempt to create Visual Basic 7?**<br>
  No.  
  UBE is an experiment: *what if a language designed for beginners kept growing until it could do virtually anything?*  
  If you are looking for a true successor to VB6, twinBASIC carries that legacy forward.
- **Will UBE compile existing VB6 projects?**<br>
  Valid VB6 code is meant to compile. UBE keeps VB6's syntax but deliberately rethinks some of what happens underneath, so
  certain VB6 quirks behave differently.  
  Two examples: whole-number arithmetic is done in 64 bits, so a
  large result does not overflow halfway;  
  and a run-time error never stops the program or shows a message. The failing statement is skipped, and `Err` and `WasError` tell what happened.  
  *If your code depends on exact VB6 behavior, twinBASIC is likely the better choice.*
- **Is UBE for beginners or experienced programmers?**<br>
  Both. A beginner can write a simple program without first learning about memory management or how compilers work. An experienced developer can reach for those things when needed. The complexity is
  there if you want it, never forced on you.
- **Is UBE meant to replace Visual Basic, twinBASIC or other languages?**<br>
  It isn't meant to replace anything. UBE is a personal project with no company, no deadlines and nothing
  to sell. It exists because I wanted to find out how far the friendliness of Basic can be taken, and
  because building it is fun. If UBE turns out to be useful to you too, that makes me very happy.

## How UBE is being built

UBE is created by Ube, who defines the vision, product direction and final decisions. AI coding agents
help turn that direction into compiler code, tests and documentation. Their work is checked against
automated tests and Ube's requirements; project ownership and design authority remain with Ube.

## Building

UBE is built in two steps. You need VB6 and [LLVM](https://llvm.org) (clang and lld, installed in
`C:\Program Files\LLVM`).

1. **The seed.** Open `bootstrap\UBE.vbp` in VB6 and make it. That gives `bootstrap\ube.exe`, a 32-bit
   compiler built from UBE's own source by VB6.
2. **UBE.** The seed compiles the same source again, with the 64-bit Windows host, into a native 64-bit
   compiler:

   ```
   bootstrap\ube.exe bootstrap\UBE64.vbp ube.exe
   ```

That `ube.exe` is UBE: it compiles itself into the same program again, and it is the compiler to use (it is
faster than the seed). The seed is only needed again to start over from VB6.

```
powershell -NoProfile -File tests\self-build.ps1 -Compiler bootstrap\ube.exe
```

does step 2 and two more rounds of UBE compiling itself, and checks that all three compilers are the same
program.

Every program is compiled with UBE's standard library, the `std-lib` folder. UBE looks for it in its own
folder and one folder up, so both `ube.exe` in the UBE folder and the seed in `bootstrap` find it as it is.
To use `ube.exe` somewhere else, copy `std-lib` next to it. That is also how a release of UBE is laid out:
the programs (`ube.exe`, later the IDE) in the UBE folder, `std-lib` beside them.

```
ube Program.bas Program.exe
ube Program.UBE Program.exe
```

A program of several modules is a project file, `.UBE`, in the form of VB6's `.vbp` (a `.vbp` works too):
its `Module=<name>; <file>` lines name the modules.

**UBE on Linux.** UBE on Windows makes the Linux compiler (`-target linux` makes a program for Linux):

```
ube.exe bootstrap\UBELinux.vbp ube -target linux
```

Copy that `ube` and the repository to Linux, with `std-lib` beside it or one folder up. It needs LLVM's
`clang` and `ld.lld` in `/usr/bin` (on Debian, Ubuntu or Mint: `sudo apt install clang lld`). There it builds
itself the same way, and makes programs for Linux:

```
./ube bootstrap/UBELinux.vbp ube2
./ube Program.bas Program
```

The repository's folders:

- `bootstrap`: the VB6 project that builds the seed (`UBE.vbp`), and the project UBE builds itself from
  (`UBE64.vbp`), and the one for UBE on Linux (`UBELinux.vbp`). All list the same compiler modules; only the
  host differs.
- `compiler`: the compiler itself, the part that works the same on every system.
- `compiler`'s `modBuild.bas`, `modTargetWindows.bas` and `modTargetLinux.bas` turn a program into one for the
  system it is made for (`-target windows` or `-target linux`), whichever system UBE runs on.
- `host\windows`: the small part that talks to Windows (command line, console, files, running LLVM):
  `modHost.bas` for the seed, `modHost64.bas` for UBE. `host\linux\modHost64.bas` is the same for Linux,
  through the system's C library.
- `std-lib`: UBE's standard library, written in UBE and compiled into every program; what a program does
  not use is left out of it. `UBECore.vbp` lists the modules that are the same on every system, so the
  library is easy to open and edit (VB6 itself cannot run it). What is tied to one system is in its own
  folder: `std-lib\win-lib` for Windows (listed in `UBEWin.vbp`), `std-lib\lin-lib` for Linux (`UBELin.vbp`),
  later `mac-lib`.
- `tests`: every test case and the script that runs them, then feeds the compiler damaged files
  (`tests\run-tests.ps1`), the self-build check (`tests\self-build.ps1`), and the script that runs the cases'
  programs made for Linux in a Linux VM (`tests\cross-linux.ps1`); on Linux, `tests/run-tests.sh` runs the cases
  with UBE on Linux.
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
