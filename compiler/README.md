# UBE compiler

This folder holds the UBE compiler. It is written in UBE and produces native
programs for Windows x64 through LLVM.

**State: being rewritten. Nothing here compiles programs yet.** The design is
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md); the
steps are in [Roadmap.md](Roadmap.md). The earlier compiler was removed on
2026-12-06 and is kept under the Git tag `old-compiler-final`.

## What is here

| Path | Holds |
|---|---|
| `Compiler.UBE` | The project file of the compiler: the shared source and the UBE host (Target-Design 5.10). Not written yet. |
| `src/` | The shared source: valid VB6 within the profile of Target-Design 5.7, built by VB6 into the seed and by UBE into the compiler |
| `host/` | The UBE host modules (Target-Design 5.6). Not written yet. |
| `tests/` | The compiler's gates, run by `tests/run-gates.ps1` (Target-Design 9.3). Not written yet. |
| [vb6-measurements/](vb6-measurements/) | What VB6 does, measured with the real VB6 compiler |
| [Roadmap.md](Roadmap.md) | The steps of the rewrite, what is done and what is next |
| [Progress.md](Progress.md) | The task in hand |

The language is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md).

## Build

Not possible yet. When the bootstrap exists, the compiler is built from
nothing with VB6 and LLVM alone, as Target-Design 5.1 describes: open
`../bootstrap/UBE-Bootstrap.vbp` in VB6, make `bootstrap\bin\UBE-Bootstrap.exe`,
and run it; from step S6 it builds the compiler three times and checks that
the results are identical. See `../bootstrap/README.md`.
