# UBE language-definition instructions

This folder contains the definition of the UBE language. `README.md` is a
reader-facing map; agent rules live here.

- `language-spec.md` is the language definition and wins over every other
  document. Its rule: UBE is Visual Basic 6 plus the differences it lists.
  Where VB6 defines a behaviour and `language-spec.md` is silent, VB6 applies.
- The other documents here add detail to `language-spec.md`. They never
  contradict it and never restate VB6.
- What VB6 actually does is measured, not remembered: see
  `../compiler/vb6-measurements/` and `../VB6.md`.
- A decision by the owner is recorded with his own words and the date. Never
  write "the owner approved" without the words.
- Keep `grammar/language.ebnf` and `language-spec.md` in step.
- `bootstrap-profile.md` points to the profile of the compiler's own source,
  `../project-docs/Target-Design.md` section 5.7. When it is rewritten as that
  profile (step S2), keep it aligned with section 5.7 and with the gate
  "shared source profile".
- Nothing in this folder is built: the earlier compiler was removed on
  2026-12-06 (Git tag `old-compiler-final`). Name a file of the earlier
  compiler only as a record in that tag, never as current code or tests.
- Keep `project-files.md` aligned with manifest and build-system behaviour.
- Never document planned behaviour as implemented: mark it "Not built yet".

Repository architecture and project roadmaps live in `../project-docs/`.
