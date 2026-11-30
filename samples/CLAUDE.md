# UBE sample-program instructions

This folder contains the sample programs that will ship with the UBE compiler
and IDE. Each sample lives in its own numbered folder with a `ROADPLAN.md`.
`README.md` lists the samples and the rules they share; `../samples-to-make.md`
is the owner's list of samples to make.

## Rules

- Follow the shared rules in `README.md` and the comment rules in
  `../COMMENTS.md`.
- Use only language and library behavior that the compiler actually supports.
  Before starting a phase, check its capability gates against
  `../lang-doc/language-spec.md` and `../compiler/Roadmap.md`.
- Do not add a private API or workaround that bypasses the compiler, UBECore or
  the project format to make a sample run.
- Keep each sample self-contained: its `.UBE` project, sources, tests, fixtures
  and reader-facing `README.md` stay in its own folder.
- Update a sample's `ROADPLAN.md` in the same change that completes or changes
  one of its items. Mark an item complete only when the sample builds with the
  current compiler and its tests pass.
- A sample test must use the current compiler. Do not point a test at a
  compiler executable that is not built from this repository.
