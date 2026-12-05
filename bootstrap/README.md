# UBE bootstrap

The bootstrap is a Visual Basic 6 (VB6) program. It compiles the UBE-written
compiler in [`../compiler/`](../compiler/README.md) for the first time. After
that, the UBE compiler builds itself.

The bootstrap is a temporary development tool. It is not part of the final
product. Programs it builds do not depend on the VB6 runtime.

The executable that VB6 builds from this folder is called the *seed*:
`UBE-Bootstrap.exe`.

## How it works

VB6 produces 32-bit programs only. The seed therefore does not produce machine
code itself. It writes LLVM IR as text. LLVM IR is the input language of the
LLVM compiler tools. A separate LLVM tool, Clang, turns that text into a 64-bit
Windows executable. In this way a 32-bit program can build 64-bit programs.

Background:
[Microsoft's VB6 support statement](https://learn.microsoft.com/previous-versions/visualstudio/visual-basic-6/visual-basic-6-support-policy)
and the [Clang toolchain guide](https://clang.llvm.org/docs/Toolchain.html).

The record of the first test of this idea (2026-11-10, VB6 6.00.9782 and Clang
23.1.3) is in [RECORDS.md](RECORDS.md).

## What you need

- VB6, installed as [`../VB6.md`](../VB6.md) describes.
- LLVM/Clang. The scripts look for `C:\Program Files\LLVM\bin\clang.exe`.

Keep `UBE-Bootstrap.vbp` and the `.bas` files in CRLF format. `.gitattributes`
does this on checkout. VB6 fails to build LF-only files: it reported an
undefined function although the function was present.

## Building and testing

[CLAUDE.md](CLAUDE.md) holds the build and test commands. The main one builds
the seed with VB6, then the compiler with the seed, then the compiler with
itself:

```powershell
powershell -NoProfile -File bootstrap/tools/build-from-vb6.ps1 -Destination <new folder> -Verify
```

## Commands

```text
UBE-Bootstrap.exe --check      path/to/Project.UBE
UBE-Bootstrap.exe --parse      path/to/Project.UBE
UBE-Bootstrap.exe --dump-ast   path/to/Project.UBE
UBE-Bootstrap.exe --analyze    path/to/Project.UBE
UBE-Bootstrap.exe --dump-bound path/to/Project.UBE
UBE-Bootstrap.exe --emit-llvm  path/to/Project.UBE output.ll
UBE-Bootstrap.exe --build      path/to/Project.UBE output.exe
UBE-Bootstrap.exe --build      path/to/Project.UBE output.exe --clang "C:\Program Files\LLVM\bin\clang.exe"
```

Every command loads the project. Every command except `--check` also parses
it. `--analyze`, `--dump-bound`, `--emit-llvm` and `--build` also analyze it.
Only the two dump commands print dump lines:

- `--dump-ast` prints one `NODE` line for each syntax node.
- `--dump-bound` prints one `ENTRY` line, one `SYMBOL` line for each symbol
  and one `BOUND` line for each node.

`--analyze`, `--emit-llvm` and `--build` print no dump lines.

| Command | Its own step | Last output line on success |
|---|---|---|
| `--check` | Loads the project file and checks the header of every source file. It does not read procedure bodies and does not check that `Main` exists. | `CHECK OK` |
| `--parse` | Parses every module into a syntax tree. It does not resolve names or types. | `PARSE OK` |
| `--dump-ast` | Parses, then prints the syntax tree. [DESIGN.md](DESIGN.md) gives the format. | `PARSE OK` |
| `--analyze` | Resolves declarations across modules and checks names, types, calls and `Main`. [SEMANTICS.md](SEMANTICS.md) gives the rules. | `ANALYZE OK` |
| `--dump-bound` | Analyzes, then prints the resolved symbols and bindings. | `ANALYZE OK` |
| `--emit-llvm` | Writes the LLVM IR text of the project to the output file. | `EMIT OK` |
| `--build` | Writes the LLVM IR, runs Clang and writes the executable. | `BUILD OK` |

On success a command prints `PROJECT <name>`, one `MODULE <name>` line for each
module in project order, the dump lines if any, and then its last line.

| Exit code | Meaning |
|---|---|
| 0 | Success. |
| 1 | The command failed. One diagnostic is written to the error stream. A source diagnostic gives the file path, line and column. |
| 2 | The command line was wrong. The diagnostic starts with `UBE: E_USAGE`. |

A command stops at the first error. It never prints or writes a partial result
as a success. No command runs the compiled program.

## Project input

The seed reads a `.UBE` project file. Paths in it are relative to the project
file, not to the current folder. The loader keeps every source file in the
order the project file gives.

The seed accepts:

- the keys `Name`, `Kind`, `Startup`, `Source`, `Optimization` and
  `DebugInformation`;
- `Kind` `Exe` or `Library`;
- `.bas` module files with their VB6 header;
- strict UTF-8 text, with an optional byte-order mark at the start;
- project and module names that are ASCII identifiers of at most 128
  characters.

The keys `Resource`, `Reference`, `LibraryReference` and `StartupForm` are
refused with an `E_UNSUPPORTED` diagnostic. Because references are refused, a
project built by the seed lists the library source files it needs as `Source`
entries. The standard library project is `../std-lib/UBECore.UBE`.

The [two-module sample](examples/multi-module/Demo.UBE) shows the structure.
Its program calls a function in the second module and returns 42.

[`../lang-doc/bootstrap-profile.md`](../lang-doc/bootstrap-profile.md) lists
the language forms the seed accepts. The language itself is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md). The seed accepts
only as much as building the UBE compiler requires.

## Limits

These are limits of the seed. They are not limits of the UBE language.

| Limit | Value |
|---|---|
| Project file size | 64 KiB |
| One module | 1 MiB |
| All source of one project | 8 MiB |
| Modules in one project | 128 |
| Path length | 32,767 characters |
| Identifier length | 128 ASCII characters |
| Token length | 4,096 UTF-16 code units |
| Tokens in one module | 65,536 |
| Tokens in one project | 524,288 |
| Syntax nodes in one module | 65,536 |
| Nesting depth while parsing | 64 levels |

There is no separate limit on the syntax nodes of a whole project. The limits
of semantic checking are in [SEMANTICS.md](SEMANTICS.md). The limits of
emission and of the native build are in [LOWERING.md](LOWERING.md).

## Native builds

- `--build` uses the installed Clang and its linker LLD. The recorded builds
  used Clang 23.1.3. `--clang` names another Clang.
- The project key `Optimization` selects `0`, `1`, `2`, `3` or `Size`.
- A build downloads nothing.
- When a build fails at any step, an output file that existed before stays as
  it was.
- A program that allocates memory or opens files needs a small Windows import
  library. The seed makes it with `llvm-dlltool.exe`, which must be in the same
  folder as Clang.
- A `Library` project can be emitted as LLVM IR. The seed does not build a
  native library from it.
- The seed does not emit debugger information for the `Line` and `Full`
  settings. Source positions appear as comments in the LLVM IR.

[LOWERING.md](LOWERING.md) describes the generated code, its limits and what is
not supported.

## Documents in this folder

| Document | Subject |
|---|---|
| [DESIGN.md](DESIGN.md) | The pipeline of the seed: loading, scanning, parsing, and the syntax-tree dump. |
| [SEMANTICS.md](SEMANTICS.md) | Name and type checking in the seed. |
| [LOWERING.md](LOWERING.md) | LLVM IR emission and the native build in the seed. |
| [AGGREGATES.md](AGGREGATES.md) | Fixed arrays and `Type` records. |
| [COUNTED-BUFFERS.md](COUNTED-BUFFERS.md) | `Intrinsic` declarations for `Array.Length` and `Memory.CopyBytes`, and the first UBECore modules. |
| [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md) | Arrays that grow. |
| [FILE-IO.md](FILE-IO.md) | File input and output. |
| [DEPENDENCIES.md](DEPENDENCIES.md) | What the UBE-written compiler needs from the seed, and where each need is described. |
| [SOURCE-SCANNING.md](SOURCE-SCANNING.md), [MODULE-PARSING.md](MODULE-PARSING.md), [DECLARATION-BINDING.md](DECLARATION-BINDING.md), [EXPRESSION-BINDING.md](EXPRESSION-BINDING.md), [SEMANTIC-STORAGE.md](SEMANTIC-STORAGE.md), [UBE-LOWERING.md](UBE-LOWERING.md) | The parts of the UBE-written compiler, in pipeline order, as they were first built with the seed. |
| [SELF-HOSTING.md](SELF-HOSTING.md) | How the UBE compiler builds itself, and how that is checked. |
| [RECORDS.md](RECORDS.md) | Results of earlier test runs, and the list of removed test gates. |

## Test gates

A *gate* is a folder under `tests/` with a `check.ps1` script. Its `README.md`
says what the gate checks and records the run that passed. The gates of the
seed's own pipeline are:

| Gate | Checks |
|---|---|
| [project-loading](tests/project-loading/README.md) | `--check`: project files, source headers and the input limits. |
| [source-parsing](tests/source-parsing/README.md) | `--parse` and `--dump-ast`. |
| [source-semantics](tests/source-semantics/README.md) | `--analyze` and `--dump-bound`. |
| [native-compilation](tests/native-compilation/README.md) | `--emit-llvm` and `--build`, and that the built programs behave correctly. |
| [integer-types](tests/integer-types/README.md) | `Byte`, `Integer`, `Long` and `LongLong` storage and conversions. |
| [dynamic-storage](tests/dynamic-storage/README.md) | Arrays that grow. |
| [file-io](tests/file-io/README.md) | File input and output. |
| [host-ide](tests/host-ide/README.md) | That the seed ends correctly both as an executable and inside the VB6 IDE. |

The other folders under `tests/` check modules of the UBE-written compiler and
of the standard library, built with the seed.

The gates `aggregate-storage`, `counted-buffers` and `module-parsing` were
removed. [RECORDS.md](RECORDS.md) says why and keeps their results.
