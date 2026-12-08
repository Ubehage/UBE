# UBE language-definition instructions

This folder holds the definition of the UBE language.

- `language-spec.md` is the language definition and wins over every other
  document. Its rule: UBE is Visual Basic 6 plus the differences it lists.
  Where VB6 defines a behaviour and `language-spec.md` is silent, VB6 applies.
- `compiler-source.md` says what the compiler's own source may use. It
  changes only together with a line in `../project-docs/Roadmap.md`.
- A decision by the owner is recorded with his own words and the date. Never
  write "the owner approved" without the words.
- Only the owner's decisions change what a program means. An agent may add
  the details of a feature in the roadmap step that builds it, and presents
  any choice that changes a program's meaning to the owner first.
- What VB6 does is measured with real VB6 on the build machine, not
  remembered (`../VB6.md`).
- Never describe planned behaviour as built. Nothing is built until the
  roadmap step that builds it has passed its test.
- The documents deleted on 2026-12-08 (Git tags `second-rewrite-final` and
  `old-compiler-final`) are not a source. Nothing comes back from them
  because it existed.

Project plans live in `../project-docs/`.
