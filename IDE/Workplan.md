# UBE IDE workplan

**Not built yet.** The repository holds no `UBE-IDE/` application. Every item
below is open. The list follows [DESIGN.md](DESIGN.md).

## Dependencies and order

The compiler is being rebuilt to `../project-docs/Target-Design.md`; the
earlier compiler, with its host-session fixture (`compiler/IDE-CONTEXT.md`),
was removed in commit 76066fc on 2026-12-06 and is kept under the Git tag
`old-compiler-final`. What the IDE needs from the compiler (debug information,
the shared front end, the `.ubd` file, the debugger) is planned in
Target-Design.md 6.18, 6.21 and step S10, and tracked in
[compiler/Roadmap.md](../compiler/Roadmap.md). Before an IDE feature is presented as
supported, check it against what the compiler can do at that time.

Keep this order:

1. Document ownership, save and recovery, and process isolation come before
   the user can edit work in the IDE.
2. Grayscale prototypes of interaction and docking are validated before the
   detailed visual identity is decided.
3. The localization resource format is chosen before production interface text
   is introduced.
4. Semantic editor features need versioned compiler interfaces.
5. Debug views need real debug metadata and real debugger capabilities, not
   the host-session fixture.

## Work list

Each item ends with its acceptance check.

- [ ] Build the native application shell and the shared command service in
  `UBE-IDE/`. Keep the compiler, the debugger adapter and user programs
  outside the editor process; limit and validate their output.
  Acceptance: a failure of a service or a program leaves the editor and the
  unsaved work usable.
- [ ] Build document-owned undo, handling of modified documents, atomic saves,
  regular recovery copies, reconciliation of outside changes, and recovery
  after an abnormal exit.
  Acceptance: a failed write keeps the previous file; view changes do not
  discard undo; local unsaved changes are never silently overwritten.
- [ ] Build the central document workspace and the default tool positions of
  DESIGN, full docking, tabbing, auto-hide and floating of tools, document
  groups, and keyboard equivalents.
  Acceptance: every tool can be reopened, moved and restored; layout
  operations keep document contents, the active document and editor focus.
- [ ] Build the Code, Design and Debug starting layouts and saved Custom
  layouts. Automatic switching stays off by default.
  Acceptance: validated layout restoration repairs missing monitors, changed
  DPI, corrupt or versioned settings and off-screen bounds without preventing
  startup; Reset Layout restores the defaults.
- [ ] Finish the grayscale interaction prototypes, then decide what DESIGN
  leaves open: palette, typography, spacing, icon family and control metrics.
  Acceptance: keyboard navigation, light, dark and high-contrast presentation,
  scaling, and status cues that do not depend on color meet the accessibility
  requirements of DESIGN.
- [ ] Define and build the repository-owned UTF-8 localization resources that
  DESIGN requires: stable keys, typed named placeholders, English source
  locale, explicit fallback and limited, validated loading.
  Acceptance: missing or corrupt resources have a usable emergency path;
  longer translated text and supported bidirectional presentation do not hide
  essential controls or information.
- [ ] Build project and group exploration and project settings against
  [project-files.md](../lang-doc/project-files.md).
  Acceptance: source order, unknown metadata and unchanged file bytes survive
  round trips; changes are deterministic and generated content is disclosed.
  VB6 import gives an explicit migration report and does not silently guess
  unsupported behavior.
- [ ] Connect versioned syntax, semantic and refactoring requests through
  documented compiler services, with cancellation, rejection of stale results,
  recovery after a restart, incremental work that follows dependencies, and a
  deterministic full build.
  Acceptance: the editor stays usable while a service fails, and never
  presents stale or self-invented semantic results as compiler truth.
- [ ] Build the code editor, search, navigation and View Definition.
  Acceptance: resolution follows the symbol and source identity that the
  compiler selected, including references and conditional compilation; an
  ambiguous or unavailable target gives an explanation, not a guessed place.
- [ ] Build standard-library source browsing and project-local customization.
  Acceptance: the original UBECore stays unchanged; a local copy includes the
  dependency closure it needs; manifest edits are recoverable; original
  identities and hashes stay recorded; a library update never replaces
  customized code automatically. Customization that is unsafe or unavailable
  is explained.
- [ ] Build the form and control designers, Toolbox, Properties and Events,
  and the UBR resource editor against the accepted format and runtime
  contracts.
  Acceptance: only owned metadata changes; paired source and resource writes
  are recoverable and never leave a silently mismatched pair; where a round
  trip is unsafe, text editing is offered.
- [ ] Build build-and-run coordination and Problems and Output, with explicit
  project and source-version identity, limited progress reporting and
  cancellation. Use the existing guarded host-session fixture for running; do
  not treat it as a debugger.
  Acceptance: failed or cancelled work keeps the documents and a coherent
  build state.
- [ ] Build source-level debugging, Immediate, breakpoints, Call Stack,
  Locals, Watches, Registers and debug controls, once the compiler and
  debugger dependencies are in place.
  Acceptance: the values of the selected thread and frame come from real
  debugger snapshots; stale, unavailable and optimized-away values are shown
  as such. Registers obey normal docking, show the age of the snapshot, and
  never suggest safe live sampling where the target cannot give it. Editing
  registers is not part of the first version.
- [ ] Make the completed sample programs of the repository easy to find,
  through project creation or the sample browser.
  Acceptance: each sample shown opens against compiler support that has been
  demonstrated. Listing planned samples does not complete the sample
  requirement.
- [ ] Test the complete IDE against the safety and responsiveness rules of
  DESIGN: malformed files, protocols and settings, low memory, cancellation,
  lost events, startup, typing, layout changes, large files and projects, and
  long debug sessions.
  Acceptance: UI work stays limited and does no compilation and no blocking
  child-process or file work; failures keep the edits and give diagnostics the
  user can act on.
- [ ] Finish native packaging, offline resources, settings migration,
  accessibility and localization, and signing, as DESIGN and the product
  roadmap require. No platform is claimed as supported without tests on that
  platform.

## Records

No acceptance command has been run for the IDE.

The next task must:

1. choose one item from the work list;
2. name the compiler and runtime features it depends on and confirm they work;
3. define concrete assertions before the item is marked complete.

Record the exact commands, results, negative controls and limits here as the
work goes on.
