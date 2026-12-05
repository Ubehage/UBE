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
- Keep `bootstrap-profile.md` aligned with what the bootstrap accepts.
- Keep `project-files.md` aligned with manifest and build-system behaviour.
- Never document planned behaviour as implemented: mark it "Not built yet".

Repository architecture and project roadmaps live in `../project-docs/`.
