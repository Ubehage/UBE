# UBE language definition

**Start with [language-spec.md](language-spec.md).** It defines the UBE
language: Visual Basic 6, compiled to native 64-bit code, plus a short list of
additions and differences, each with the owner's words. Where VB6 defines a
behaviour and the specification is silent, UBE does what VB6 does.

The other documents add detail to the specification:

| Document | Holds |
|---|---|
| [language-details.md](language-details.md) | Details of the additions: source text, numbers, types, `Intrinsic` procedures, `Main`, conditional compilation, `Asm`, `Exit Loop`, order of evaluation |
| [conversion-table.md](conversion-table.md) | Kinds of numbers, arithmetic and conversions |
| [error-handling.md](error-handling.md) | Run-time errors beyond section 3.4 of the specification |
| [threading.md](threading.md) | `CallNew`, `SyncLock` and the thread procedures |
| [managed-memory.md](managed-memory.md) | Memory management |
| [foreign-abi.md](foreign-abi.md) | Calling external libraries |
| [project-files.md](project-files.md) | Project, group and resource files |
| [bootstrap-profile.md](bootstrap-profile.md) | The part of the language the compiler's own source uses; for now a pointer to `../project-docs/Target-Design.md` section 5.7 |
| [grammar/language.ebnf](grammar/language.ebnf) | The grammar: the VB6 grammar plus the additions |
| [grammar/conditional-compilation.ebnf](grammar/conditional-compilation.ebnf) | The `#If` pre-pass |

`grammar/ube.ebnf` is the grammar of the earlier, replaced specification. The
documentation tool `../docs/assets/tools/validate-docs.ps1` (an ignored local
file) still reads it; it goes when that tool reads `language.ebnf` instead. It is not a definition of the language.

What VB6 does, measured with the real VB6 compiler, is recorded in
[`../compiler/vb6-measurements/`](../compiler/vb6-measurements/).

The compiler lives in [`../compiler/`](../compiler/README.md), the public manual
in [`../docs/`](../docs/README.md), and project architecture and roadmaps in
[`../project-docs/`](../project-docs/README.md).
