# UBE compiler

This folder holds the UBE compiler. It is written in UBE and produces native
programs for Windows x64 through LLVM.

## What is here

| Path | Holds |
|---|---|
| [Compiler.UBE](Compiler.UBE) | The project file of the compiler: its sources in order, its own from `src/` and the library's from `../std-lib/` |
| `src/` | The compiler's source |
| [llvm/](llvm/README.md) | The fixed LLVM text the compiler uses, and the list of Windows imports |
| [text/](text/README.md) | The catalog of the compiler's fixed texts (messages, tool arguments, names) |
| `tests/` | The compiler's gates. Each folder has its own `README.md` |
| [Roadmap.md](Roadmap.md) | Milestones, remaining work and known gaps |
| [Progress.md](Progress.md) | The task in hand |
| [ACCEPTANCE.md](ACCEPTANCE.md) | What each acceptance gate must check |
| [LANGUAGE-SURFACE.md](LANGUAGE-SURFACE.md) | What belongs to the compiler and what to the UBECore library |
| [RECORDS.md](RECORDS.md) and the other `.md` files | Records of finished features |

The language is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md).

## Build

You need a UBE compiler that works, and LLVM. A fresh checkout has no
compiler: build the first one with VB6 as described in
[the bootstrap README](../bootstrap/README.md). No compiler executable is
kept in the repository.

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe C:\path\to\UBE.exe -Destination C:\path\to\new-build
```

- The destination folder must not exist yet.
- The script reads `compiler/Compiler.UBE`, copies the sources it names into
  a build folder that holds everything it needs, and compiles the project
  there.
- It puts the new `UBE.exe` together with its LLVM assets and its managed
  support.
- The compiler given with `-CompilerExe` needs its own `llvm` and `support`
  folders beside it.
- LLVM is taken from `C:\Program Files\LLVM\bin\clang.exe`. Use `-Clang` for
  another path.
- The script prints "Compiler process elapsed milliseconds". Compare that
  time with the time before your change (rule in the root `CLAUDE.md`).
- The build folder keeps `build-input.json` with the build log, the real
  command and the hash of the project, and a copy of the sources with their
  hashes. The script checks that the project and the sources did not change
  while it compiled.

`UBE.exe --build compiler/Compiler.UBE ...` does not work directly: a
`Source` path in a project file may not point outside the folder of the
project file, and this project names library sources in `../std-lib/`. The
build script resolves those paths when it copies the sources.

## Check that the compiler builds itself

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe C:\path\to\UBE.exe
```

This builds the compiler twice from the sources in the repository, the
second time with the result of the first. It then compares the sources and
assets, the emitted LLVM and the executables. Only the time stamp in the
executable may differ.
