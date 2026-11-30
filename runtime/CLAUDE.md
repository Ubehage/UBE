# UBE runtime-support instructions

This folder contains the native runtime support that every compiled UBE program
links: thread, managed-memory and object support, with its tests and packaging
scripts. It is part of the final product, so every golden rule in the root
`CLAUDE.md` applies here.

## Layout

| Path | Contains |
|---|---|
| `bootstrap/` | The authoritative source of the native runtime, written as VB6 modules that hold LLVM text: `NativeThreadRuntime.bas`, `NativeManagedRuntime.bas` and `NativeObjectRuntime.bas`. The VB6 project in `../bootstrap/` includes them directly. |
| `managed-support-sources.txt` | The ordered list of UBECore modules that are installed as managed support. |
| `managed-source-identities.ps1` | Generates or verifies the corruption checks for those modules. |
| `package-managed-support.ps1` | Copies the managed-support modules into a compiler package. |
| `tests/` | One folder per runtime test gate. |
| `managed-memory.md`, `support-linkage.md` | Internal contracts. `README.md` is the reader-facing entry point. |

## Rules

- Do not edit `../compiler/llvm/windows-runtime.ll` by hand. It is generated
  from the modules in `bootstrap/` by `../bootstrap/tools/runtime-text.ps1`.
  Change the source module, regenerate, and commit both together.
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
