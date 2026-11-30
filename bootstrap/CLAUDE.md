# UBE bootstrap instructions

This folder contains the bootstrap: a VB6 program that compiles the UBE-written
compiler in `../compiler/` for the first time. It is a temporary development
tool, not part of the final product. Generated UBE programs never depend on VB6.

## Layout

| Path | Contains |
|---|---|
| `UBE-Bootstrap.vbp` | The VB6 project. Building it produces the seed, `UBE-Bootstrap.exe`. |
| `src/` | The VB6 source: project loader, lexer, parser, semantic checker, LLVM emitter and native backend. |
| `tools/` | PowerShell scripts that build the compiler and keep generated compiler assets in step with their sources. |
| `tests/` | One folder per test gate, each with a `check.ps1` and usually a `README.md`. |
| `examples/` | Small sample projects used by the documentation and tests. |
| `*.md` | Internal contracts for each part of the pipeline. `README.md` is the reader-facing entry point and `DESIGN.md` describes the pipeline. |

## Rules

- The golden rules in the root `CLAUDE.md` are written for the final compiler.
  The bootstrap may be modified as needed to reach it, and may stay
  single-threaded.
- Extend the bootstrap only as far as building the UBE-written compiler
  requires. New language features belong in `../compiler/`, not here.
- Reject unsupported input with a diagnostic. The bootstrap must not crash on a
  malformed project or source file.
- Keep `.vbp` and `.bas` files in CRLF format. VB6 fails to build LF-only files.
- Keep `../lang-doc/bootstrap-profile.md` aligned with what the bootstrap
  actually accepts.
- Some modules of the VB6 project live in `../runtime/bootstrap/`; follow
  `../runtime/CLAUDE.md` when changing them.

## Prerequisites

- VB6, installed as described in `../VB6.md`. The recorded builds used VB6 6.00.9782.
- LLVM/Clang. The recorded builds used Clang 23.1.3; the scripts default to
  `C:\Program Files\LLVM\bin\clang.exe`.

Both are temporary prerequisites under `../Dependencies.md`. Do not add others
without the owner's approval.

## Building and testing

Run these from the repository root. Build output never goes inside the
repository; give a folder outside it, for example under `%TEMP%`.

Build everything from VB6 and the sources:

```powershell
powershell -NoProfile -File bootstrap/tools/build-from-vb6.ps1 -Destination <new folder> -Verify
```

This writes three folders under the destination:

| Folder | Contains | Built by |
|---|---|---|
| `seed` | `UBE-Bootstrap.exe` | VB6, from `UBE-Bootstrap.vbp` |
| `initial` | `UBE.exe` | the seed |
| `compiler` | `UBE.exe`, the compiler to use | the `initial` compiler |

`-Verify` then rebuilds the compiler twice more with itself and requires the
two results to be identical (`tests/self-hosting/rebuild-check.ps1`).

Run every test gate against a built compiler and seed:

```powershell
powershell -NoProfile -File bootstrap/tools/run-gates.ps1 -CompilerExe <compiler\UBE.exe> -BootstrapExe <seed\UBE-Bootstrap.exe> -Output <new folder>
```

It writes `results.tsv` with one line per gate and exits 0 only when no gate
failed. `-Filter <regex>` limits the run to gates whose path matches.

To rebuild only the compiler with an existing compiler, use
`tools/build-compiler.ps1`, as `../compiler/README.md` describes.

A single gate is run directly, for example
`powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <UBE.exe>`.
Test projects that do not test debug information set
`DebugInformation = "None"`, because a default build prints a warning that
source-level debugging is not available yet.

## Recording work

Bootstrap work is tracked in `../compiler/Roadmap.md` and
`../compiler/Progress.md`. The lasting record of a finished item belongs in the
matching contract document in this folder or in its test folder's `README.md`,
as `../Hierarchy.md` describes.
