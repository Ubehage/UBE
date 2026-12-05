# UBE runtime-support instructions

This folder contains the native runtime support that every compiled UBE program
links: thread, managed-memory and object support, with its tests and packaging
scripts. It is part of the final product, so every golden rule in the root
`CLAUDE.md` applies here.

## Layout

| Path | Contains |
|---|---|
| `bootstrap/` | The seed's own copy of the thread, managed-memory and object runtime, as VB6 modules that hold LLVM text. The VB6 project in `../bootstrap/` includes them directly. Not the compiler's runtime: that is `../std-lib/src/win-lib/runtime/`. |
| `managed-support-sources.txt` | The ordered list of UBECore modules that are installed as managed support. |
| `managed-source-identities.ps1` | Generates or verifies the corruption checks for those modules. |
| `package-managed-support.ps1` | Copies the managed-support modules into a compiler package. |
| `tests/` | One folder per runtime test gate. |
| `managed-memory.md`, `support-linkage.md` | Internal contracts. `README.md` is the reader-facing entry point. |

## Rules

- The runtime that compiled programs link is written in
  `../std-lib/src/win-lib/runtime/*.ll` (part of UBECore). Do not edit
  `../compiler/llvm/windows-runtime.ll` by hand: change a part, run
  `../std-lib/tools/build-runtime.ps1 -Write`, and commit both together.
- The modules in `bootstrap/` here are the seed's own runtime, built into the
  VB6 bootstrap. They serve only to build the first compiler, are frozen, and
  are not compared with the compiler's runtime. Change them only if the seed
  itself must change.
- Keep `.bas` files in CRLF format.
- Runtime code must be thread-safe and must never crash. Allocation failure and
  operating-system failure must produce a controlled error.
- Algorithms that can be ordinary UBE code belong in UBECore
  (`../std-lib/src/portable/`), not here. Keep this folder to the mechanics that
  cannot be written as ordinary UBE.
- Platform-specific runtime code must be selected by the compilation target,
  not by the machine running the compiler.
- Keep `../lang-doc/managed-memory.md` and `../lang-doc/threading.md` as the
  normative contracts; the documents here describe the implementation.

## Recording work

Runtime work is tracked in `../compiler/Roadmap.md` and
`../compiler/Progress.md`. The lasting record of a finished item belongs in the
matching test folder's `README.md`, as `../Hierarchy.md` describes.
