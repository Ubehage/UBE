# UBE IDE design

**Not built yet.** This document is a design. No IDE application exists in the
repository. Every sentence below describes how the IDE is planned to work.
The order of the work is in [`Workplan.md`](Workplan.md).

## What the IDE is

The UBE IDE is a fast, native development environment. It joins the direct
workflow of Visual Basic 6 with modern safety, accessibility, debugging and
support for large projects.

The workflow is short: create or open a project, edit code or design a form,
then build, run or debug it without extra configuration. The IDE does not
imitate Visual Studio or VS Code.

The IDE is meant to be:

- fast, calm, obvious and trustworthy;
- compact without being cramped;
- friendly to beginners without hiding the real project structure;
- efficient for keyboard users and for users with several monitors;
- native, usable offline, with as few dependencies as possible (see
  `../Dependencies.md`), and in the end written mostly in UBE;
- safe: a failure of the IDE, the compiler, a designer, an extension point or
  the program being debugged, a malformed file or a corrupt setting must not
  cost the user their work.

The IDE is a native application. It does not use Tauri, Electron or a webview
shell.

The IDE must offer:

- project creation, editing, building, running and debugging;
- a code editor and designers for forms and controls;
- Project Explorer, Properties, Toolbox, Immediate and debugger windows;
- integration with the compiler, the build system, the language service and
  the debugger;
- incremental compilation that follows dependencies;
- compiler interfaces for syntax, semantic and refactoring queries;
- stable designer serialization, and safe paired writes of `.frm`/`.ctl` files
  and their `.UBR` resource files;
- VB6 project import. For an older project that starts in a form, the IDE adds
  the `Main` that shows the form (`../lang-doc/language-spec.md` section 3.9);
- accessibility, localization, keyboard navigation, recovery and settings
  migration;
- tests with large projects, native packaging and signing;
- easy discovery and opening of the sample programs in `../samples/`.

The file formats and project rules that IDE tooling must obey are in
`../lang-doc/project-files.md`.

## Default workspace

The main working window is in the center of the IDE. Tool windows dock around
its edges.

```text
+-----------------------------------------------------------------+
| Menu and compact command toolbar                                |
+------------+-----------------------------------+----------------+
| Toolbox    |                                   | Project        |
|            |       Document workspace          | Explorer       |
|            |                                   +----------------+
|            |       Code / Form Designer        | Properties /   |
|            |                                   | Events         |
+------------+-----------------------------------+----------------+
| Problems | Output | Immediate | Debug | Search                  |
+-----------------------------------------------------------------+
| Build state | target | cursor position | encoding               |
+-----------------------------------------------------------------+
```

| Area | Default content |
|---|---|
| Center | Documents |
| Left | Toolbox |
| Upper right | Project Explorer |
| Lower right | Properties and Events |
| Bottom | Problems, Output, Immediate, Debug and Search, sharing one area |

This layout is a starting point. The user may change it.

## Documents and tool windows

The IDE has two kinds of windows:

- **Documents** are in the central workspace: source files, form designers,
  control designers, project settings and resource editors.
- **Tool windows** support the work around the edges: Project Explorer,
  Toolbox, Properties, Events, Problems, Output, Immediate, Search and the
  debugger views.

Every tool window can be moved, resized, hidden, shown, docked, tabbed,
auto-hidden or floated. No tool window is tied to one edge.

The docking system must support:

- docking on any outer edge of the main window;
- horizontal and vertical splits whose proportions the user can change;
- several tool windows grouped as tabs;
- reordering inside a tab group;
- pinning, and auto-hide tabs at the edges;
- native floating windows, also on another monitor;
- a clear preview of the new place before a dragged window is dropped;
- docking, moving, resizing and activating windows from the keyboard;
- reopening every closed tool through the View menu or the command system;
- a Reset Layout command that restores the default layout.

Moving a tool window must not change document contents, must not silently
activate a different document, and must not take keyboard focus from the
editor unexpectedly.

Document tabs may be split into several central document groups. Documents are
not treated as ordinary edge-docked tool windows. Open question: whether a
document can later be torn off into its own native window.

## Workspace layouts

The IDE provides named starting layouts:

| Layout | Arrangement |
|---|---|
| Code | Project Explorer and Properties on the right, a compact bottom area |
| Design | Toolbox on the left, Project Explorer and Properties on the right, the designer in the center |
| Debug | Debugger tools and the Immediate window expanded along the bottom |
| Custom | Arrangements saved by the user |

Named layouts are starting points, not modes. The IDE must not rearrange a
customized workspace because a build or a debug session starts. Automatic
layout switching, if offered, is a user preference and is off by default.

A saved layout records window state, dock site, tab group and order, split
proportions, active tool, floating bounds, monitor identity and DPI. Settings
are validated before use. Missing monitors, changed DPI, corrupt settings,
unsupported versions and off-screen bounds are repaired safely, or the default
layout is used. Restoring a layout must never prevent the IDE from starting.

## Interaction principles

1. Common actions stay visible and need few steps.
2. Menus, toolbars, shortcuts and context menus call the same command
   implementation and report the same result.
3. Advanced features are shown only when asked for. They do not complicate the
   default workspace.
4. Background activity never takes focus and never silently rearranges windows.
5. Build, Run and Debug show clearly which project and which source version
   they use.
6. A destructive action names the affected files before it runs.
7. Every mouse workflow also has an accessible keyboard path.
8. Essential meaning is never carried by color, icon shape, animation or
   position alone.

## Safety of the user's work

The never-crash rule of the root `CLAUDE.md` applies with special force to the
IDE. Unsaved work is more important than UI state, caches, logs, indexes and
build products.

- A failure of the compiler, the language service, the debugger, a designer,
  an imported file or the debugged program must not end the editor process.
- Recovery copies are written regularly and are kept after an abnormal exit.
- A save writes a temporary file and replaces the old file atomically wherever
  the platform allows it. A failed save leaves the previous file on disk intact.
- Paired updates of `.frm`/`.ctl` and `.UBR` files use a transaction or a
  recovery journal, so that they can never be left as a silently mismatched
  pair.
- Before close, reload, project removal or any other operation that could
  discard changes, the IDE accounts for every modified document.
- Changes made to files outside the IDE are detected. Unsaved local changes
  are never silently overwritten.
- Undo history belongs to the document. It does not disappear when a view
  closes, floats, docks or is created again.
- Every fix for a crash or for lost data comes with a small synthetic
  regression test that failed before the fix.

## Source and project fidelity

The formats in `../lang-doc/project-files.md` are authoritative.

- Opening and saving an unchanged document must not rewrite it.
- Unknown manifest keys and unknown designer metadata are preserved.
- Comments, ordering, original spelling and formatting outside the edited
  regions are kept wherever the format allows.
- The visual designer changes only the metadata it understands and owns.
- If the IDE cannot guarantee a safe round trip, it explains the limit and
  offers text editing. It does not guess.
- Generated content is deterministic and is visible or clearly disclosed. It
  is never secretly inserted into user source.
- The order in Project Explorer follows the significant order in the `.UBE`
  and `.UBG` manifests. The IDE never silently sorts the build order.

## Component boundaries

```text
Native IDE process
|- application shell and command service
|- workspace, documents, undo, save, and recovery
|- docking, layout, and window management
|- project explorer and project settings
|- code editor and form/control designer
|- build, run, and debug coordination
|- search, navigation, and tool-window views
`- narrow platform abstraction

Isolated services and child processes
|- UBE compiler and build tools
|- UBE language service
|- debugger adapter
`- program being run or debugged
```

The IDE should in the end be written mostly in UBE and use UBE's own GUI
facilities. Windows is the first host. Platform-specific behavior stays behind
narrow interfaces, so that a later native front end or back end does not
require rewriting the workspace and editor logic.

The compiler, the debugger adapter and the user's program run outside the IDE
process. Their output is limited in size and is treated as untrusted input.

## Language and compiler authority

There is one authoritative implementation of the UBE language.

- Compiler services own the truth about syntax and meaning.
- The editor may scan text locally for immediate presentation. It cannot
  issue authoritative semantic results from a separate language
  implementation.
- Diagnostics, completion, navigation, references, rename, formatting and
  refactoring use documented compiler or language-service interfaces.
- Requests and results carry document versions. Stale results are discarded.
- The editor stays usable while language services are unavailable or
  restarting.
- Language services and builds do incremental work that follows dependencies
  where that is safe. A deterministic full build stays available for
  verification.
- The interfaces for syntax trees, semantic queries and refactoring are
  documented compiler interfaces, not access to compiler internals.

## View Definition and customizing library source

### View Definition

The code editor offers **View Definition** in the context menu of a resolved
name. The same command is available from the keyboard and from other suitable
navigation places. It goes to the exact definition of a procedure, constant,
variable, type, member, property, event, form, control or other symbol the
compiler resolved. Example: on `InitCommonControls` it opens the declaration
that the compiler bound to that use, not the first text match.

Navigation uses the semantic identity and the source ranges that compiler
services supply. It respects case-insensitive lookup, qualification, project
references, conditional compilation, generated mappings and the version of the
source library that the build selected. When a name is unresolved or
ambiguous, the command explains why. It does not guess.

### Library source

Definitions in the UBE standard source library open in the same editor as
project source. The source shown must be the exact `UBECore` source and
interface identity that was selected. The IDE must not quietly show a
different installed or repository version. A library tab shows its package,
its version and its read-only origin.

### Project-local customization

An attempt to edit a standard-library definition that can be customized
creates a copy in the project and leaves the standard library unchanged
(copy-on-write):

1. The original library view cannot be changed.
2. At the first attempt to edit, the IDE finds the smallest complete semantic
   unit that can safely be customized.
3. Unless the operation is a simple copy of one declaration, the IDE first
   shows the local file, the declarations, the dependencies and the manifest
   changes.
4. It writes the local source and updates the project manifest as one
   recoverable transaction.
5. The editor moves to the local copy, keeps the selection and the intended
   edit, applies the change, and labels the document
   **Project-local customization**.
6. The original definition stays reachable through a command such as
   **View Original Library Definition**.

An ordinary public procedure, constant or type may be copied as one complete
declaration when it is semantically independent. Required private helpers,
module state, initialization, related type identity, conditional definitions
and other context that cannot be separated must be included in a visible
dependency closure, or the whole owning module is copied. The IDE never
produces an override it knows to be incomplete.

The customization uses the ordinary name-resolution rules of UBE: an
accessible declaration in the current project takes precedence over a
declaration from a directly referenced package. Fully qualified access to the
original package stays possible. The IDE does not secretly patch `UBECore`,
does not alter a compiled library bundle and does not introduce a second
runtime library identity. The local declaration changes the calls resolved
from the project that uses it. It does not rewrite calls compiled inside
`UBECore`. Changing behavior inside the library needs the explicit fork
workflow below.

A symbol may be impossible to customize safely: a compiler intrinsic, a target
adapter that is not available as source, an incompatible library version, or a
dependency closure that is not available. Then the source stays viewable and
the editor explains why. A wider, explicit **Fork Library Module** or
**Fork Library Project** workflow may be offered where a local declaration is
not enough.

A project-local customization records its original package, module, semantic
version, interface hash, symbol identity and source hash. With these the IDE
can show whether a customization is current and whether the original
definition has changed, and can show a three-way comparison during a library
upgrade. The IDE never replaces customized code automatically.

## Registers tool window

The debugger includes a dockable **Registers** tool window. It follows the
same rules as every other tool window for moving, tabs, auto-hide, floating,
several monitors, persistence and Reset Layout.

By default it is a compact grid with at least the name and the value of each
register. It follows the selected debug process, thread and stack frame. It
groups registers by the architecture of the active target. Where meaningful it
may show hexadecimal, unsigned, signed, binary, floating-point, vector, flag
or decoded views. Changed values are highlighted, not by color alone. The user
can filter registers and copy a name or a value.

While execution is paused, the values are an exact debugger snapshot, shown
with the state and the time of the snapshot. During stepping the window
refreshes and compares with the snapshot before.

While the program runs, a continuous display depends on what the target can
do:

- Where the target can give values without secretly suspending or materially
  disturbing the program, the window may offer a live refresh at a rate the
  user sets. It must be labelled **Live (sampled)** with the age of the
  sample. It must not suggest that all registers were read at the same moment.
- Where sampling would need hidden pause and resume cycles or would otherwise
  disturb execution, it is off by default, and turning it on explains the
  effect.
- Stale, unavailable, optimized-away, architecture-specific and unreadable
  values each have their own explicit state. They are never shown as invented
  zeroes.

The first version only shows values. Editing register values is a separate
later decision, because it changes the running program and needs further
rules for architecture, safety and confirmation.

## Responsiveness and limits

- The UI thread does not compile, index projects, hash large files, wait for
  child processes or do file operations without a limit.
- Long operations show progress and can be cancelled.
- Cancellation is ordinary behavior and leaves a coherent state.
- File watching merges repeated events. When events are lost, it reconciles
  safely.
- Project inputs, layouts, protocol messages, designer metadata and tool
  output have documented limits on size and work.
- Performance gates cover startup, typing delay, layout changes, large files,
  large projects, low memory and long debug sessions.

## Text and localization resources

Normal user-facing IDE text is stored outside program source, in versioned
localization resources owned by the repository. This covers menus, commands,
tool-window titles, buttons, prompts, settings descriptions, tooltips, status
text, accessibility names and descriptions, IDE-owned diagnostics, recovery
messages and other interface text.

Locale resources are plain UTF-8 text in a documented, deterministic format.
They are checked into the repository, packaged with the IDE and usable
offline. They need no package manager, network service, registry lookup or
external localization runtime. English is the complete source locale. Every
other locale states its identity, the resource-format version it is compatible
with, and its fallback chain.

Source code refers to stable keys, not to English sentences. A key describes
purpose and context, not screen coordinates and not the current wording.
Renaming a command or moving a tool window therefore does not needlessly
invalidate translations.

Localized messages use named, typed placeholders. Program code must not build
a sentence by joining translated fragments and must not assume English word
order. The resource format defines plural, selection, accelerator, newline,
quoting and escaping behavior; individual controls do not improvise it.
Untrusted placeholder contents cannot be interpreted as formatting syntax.

Locale loading is limited in size and validated. Translation tools may keep
unknown keys. Duplicate keys, invalid encoding, malformed placeholders,
incompatible versions, fallback cycles and oversized resources produce
controlled diagnostics. A missing translation falls back in a deterministic
way and can be reported in localization diagnostics. It never becomes an
unexplained empty label.

The IDE keeps only a very small built-in emergency vocabulary: enough to
report that localization resources are missing, corrupt or incompatible, and
to offer recovery or exit. This is an exception to the external-resource
rule, so that a damaged locale file cannot prevent a usable start. It is not a
second general English catalog.

Every layout must tolerate longer translated text, different word order, font
fallback and supported bidirectional presentation. Essential meaning is never
carried only by an icon, a color, a mnemonic or an untranslated technical
abbreviation. Compiler and debugger protocol identifiers stay stable and
untranslated. Their explanations for the user are localized where they are
presented.

The file extension and the grammar of the resource format are not chosen yet.
They are chosen before production interface text is introduced. The format
must stay easy for human translators and simple enough for UBE to parse safely
without a third-party dependency.

## Visual identity

The palette, typography, icon family, spacing scale and control metrics are
not decided yet. `Workplan.md` schedules them after grayscale interaction
prototypes have validated the information hierarchy and the docking behavior,
but before the number of production UI components grows.

The visual direction is **modern classic**:

- compact, dense with information, and readable;
- little decoration and little animation;
- strong visual hierarchy, and unambiguous active and focus states;
- light, dark and high-contrast presentations of equal rank;
- original assets owned by the repository, with no downloads at run time;
- icons designed for small native toolbar and tree sizes, not scaled down from
  large illustrations.

Visual choices must meet accessibility requirements for contrast and scaling.
The application icon and the product identity use the product name **UBE**.
They must not make the IDE look like an unrelated product or like a VB6-branded
derivative.

## Built-in tools of the first complete IDE

- Project and project-group explorer;
- code editor;
- form and user-control designer;
- Toolbox;
- Properties and Events;
- Problems and build Output;
- Find in Files and symbol search;
- Immediate window;
- breakpoints, Call Stack, Locals, Watches, Registers and debug controls;
- browser and editor for named `.UBR` resources;
- project settings editor;
- a sample-project browser, or entry points in project creation, for the
  completed sample programs of the repository;
- VB6 project import with an explicit migration report;
- crash-recovery manager.

Object browsing, dependency visualization, profiling, binary-size analysis,
benchmarking, test exploration, accessibility inspection and packaging may be
added later, after their boundaries and their value are shown. The first IDE
does not become a general collection of unrelated tools.

## Documentation structure

| File or folder | Holds |
|---|---|
| `IDE/DESIGN.md` | The IDE-wide design (this document) |
| `IDE/Workplan.md` | The ordered work list of the IDE |
| `IDE/UBE-IDE/` | The application. This folder does not exist yet. |

A subsystem that is accepted and can be delivered on its own may get its own
folder with `DESIGN.md`, `Workplan.md`, tests and a local `CLAUDE.md`. An idea
that is not accepted does not get an empty folder. Reader-facing material
belongs in `README.md`; internal architecture belongs in `DESIGN.md`.
