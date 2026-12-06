# Project files

[`language-spec.md`](language-spec.md) section 4 names the files of a UBE
project: `.UBE` (project), `.UBG` (group) and `.UBR` (binary resources).
Source files keep their VB6 extensions and their VB6 heads. This document
holds the details.

Nothing here is built. The details below are what the earlier compiler's
project loader did; that compiler and its tests were removed on 2026-12-06
(Git tag `old-compiler-final`). They are the starting point for the new
compiler, whose project files and library search are designed in
`../project-docs/Target-Design.md` sections 5.9, 5.10, 5.11 and 6.16; where
the design differs, the design wins, and this document says so. A rule marked
"earlier loader" was only that loader's behaviour; the new compiler decides it
afresh, within the design and the rule that programs have no artificial
limits.

## The files

| Extension | Holds | Earlier compiler |
|---|---|---|
| `.bas` | A standard module | Built |
| `.cls` | A class | Built |
| `.frm`, `.ctl` | A form, a user control | Not built. A `Source` line with such a file was refused. |
| `.UBE` | One project | Built |
| `.UBG` | A group of projects | Not built |
| `.UBR` | Binary resources | Not built |

Upper and lower case do not matter in an extension.

The compiler is given a `.UBE` file (`UBE.exe <project.UBE> [options]`,
Target-Design 5.11). Earlier loader: a path that did not end in `.UBE` was
refused, and so was a path over 4,096 bytes.

How a source file starts was recorded in
`compiler/tests/source-headers/README.md` (Git tag `old-compiler-final`). A `.cls` file must start as a
class and a `.bas` file must not (8/2/43).

## The project file (`.UBE`)

```text
UBE-Project 1
Name = "Paint"
Kind = "Exe"
Startup = "Main"
Source = "src/Main.bas"
Source = "src/Canvas.cls"
Optimization = "2"
DebugInformation = "Full"
```

### How it is written

- The file is UTF-8 text. It may start with a byte-order mark. A line ends
  with LF or with CR LF.
- The first line that is not empty and not a comment is `UBE-Project 1`.
- Every other line is `Key = "value"`. Spaces and tabs may stand before the
  key, around the `=` and after the value. Nothing else may follow the value.
- The value stands in double quotes. A quote inside a value is written twice.
  No value the earlier loader accepted could hold a quote.
- An empty line is ignored. So is a line whose first character, after spaces
  and tabs, is `'`.
- Upper and lower case do not matter in `UBE-Project`, in a key, or in the
  words `Exe`, `Library`, `Main`, `s`, `None`, `Line` and `Full`.
- `Source` may be given many times. The order of the `Source` lines is kept.
  Every other key may be given once.

### The keys

| Key | Needed | Value |
|---|---|---|
| `Name` | Always | The name of the project: the letters `A` to `Z`, digits and the underscore, not starting with a digit, at most 128 characters. |
| `Kind` | Always | `Exe` for a program, `Library` for a library. |
| `Startup` | For `Exe` | `Main`. No other value is accepted. A `Library` must not have this key. |
| `Source` | At least one | The path of a source file. See below. |
| `Optimization` | No | `0`, `2` or `s`, as VB6's No Optimization, Optimize for Fast Code and Optimize for Small Code (Target-Design 6.16). Left out, it is `2`. (Earlier loader: `0`, `1`, `2`, `3` or `Size`.) |
| `DebugInformation` | No | `None`, `Line` or `Full`. Left out, it is `Full`. |

`Optimization` and `DebugInformation` never change what the program does.

`Startup` names only the procedure `Main`, never a form
(`language-spec.md` section 3.9). The rules for `Main` are in
[`language-details.md`](language-details.md), section 5.

The keys `Resource`, `Reference`, `LibraryReference` and `StartupForm` were
known to the earlier loader and refused as not supported. See "Not built yet"
below.

### Source paths

- A relative path is relative to the folder of the project file
  (Target-Design 5.10). Whether an absolute path is accepted is not decided;
  the earlier loader refused a path starting with `/` or `\`.
- `/` and `\` both separate folders.
- Earlier loader: a path could not hold a control character or one of `"`
  `*` `:` `<` `>` `?` `|`, and had at most 32,767 UTF-16 units.
- The file name ends in `.bas` or `.cls` (`.frm` and `.ctl` come with forms,
  step S10).
- The file may lie in any folder, including outside the folder of the project
  file (`..\Shared\Common.bas`; `language-spec.md` section 4). A file is
  identified by its full resolved path; messages show the path as written;
  debug records hold the path relative to the project folder
  (`../project-docs/Target-Design.md` section 5.10). The earlier loader
  refused a file outside the project's folder.
- The same file may not be listed twice, also not under two spellings.

### What is refused

The earlier project file reader reported one of these codes, with the line
and the column:

| Code | Meaning |
|---|---|
| 1 | The line `UBE-Project 1` is missing or wrong |
| 2 | A line is not `Key = "value"` |
| 3 | A key that may be given once is given twice |
| 4 | `Name` is not a valid name |
| 5 | A value is not one of the accepted words, or a `Library` has `Startup` |
| 6 | A key that is known but not supported, or a source file whose name does not end in `.bas` or `.cls` |
| 7 | An unknown key |
| 8 | `Name`, `Kind` or `Source` is missing, or an `Exe` has no `Startup` |
| 9 | The file or the number of sources is too large to count |
| 10 | The text is not valid UTF-8, or holds a control character other than tab, or a CR without LF |
| 11 | A source path is not written as the rules above require |
| 12 | Storage could not be had, or another run-time error was caught |

The loader then reported where it failed (opening, reading, the folder check,
a file listed twice, the source itself); those numbers are in
`bootstrap/tests/project-loading-ube/README.md` in the Git tag
`old-compiler-final`. A wrong project never makes the compiler crash.

## Programs and libraries

- `Kind = "Exe"` builds a program. It must have a `Main`.
- `Kind = "Library"` has no `Main`. The standard library is such a project
  (`std-lib/UBECore.UBE`). A `Library` cannot be built into a program.
- Building a library as a file that other programs load is not built. See
  [`foreign-abi.md`](foreign-abi.md).

## The standard library

A project does not list the files of the standard library. The compiler adds
the standard library to every build:

- It reads `std-lib\UBECore.UBE` under the *UBE root*: the nearest folder,
  from the running compiler's folder up at most three levels, that contains
  that file; if none is found there, the search also tries the current folder
  and its parents, and the message names every folder tried; `/root <folder>`
  on the command line overrides it (`../project-docs/Target-Design.md`
  section 5.9). The library's sources are
  in `std-lib\src\portable\` and the operating-system library
  `std-lib\src\win-lib\`. (The earlier compiler read `library/UBECore.UBE`
  beside itself, or the file named after `--stdlib`.)
- That project must be a `Library` with the name `UBECore`.
- Its source is compiled into the program. There is no separate library file
  and no run-time DLL (`language-spec.md` section 4). The owner's words on this
  are entry A8 of `../project-docs/spec-audit/decision-register.md`.
- The names of library procedures are not reserved words.

Not built yet.

## Not built yet

| Subject | State |
|---|---|
| `StartupForm` | Refused by the earlier loader. `language-spec.md` section 3.9: a UBE project cannot name a form as its start. For an older project that starts in a form, the IDE adds the `Main` that shows the form. |
| `Reference`: a project that uses another library project | Refused by the earlier loader. Standard-library code "and other linked source libraries" are part of the program (decision register, A8). The rest is not designed with the owner. |
| `Resource` and `.UBR` files | Refused by the earlier loader. Nothing reads a `.UBR` file. |
| `.UBG` files | Nothing reads them. |
| Reading VB6 project files (`.vbp`, `.vbg`) and VB6 binary files (`.frx`, `.ctx`) | Not built. |

## Unsorted: needs the owner or a check against the compiler

These rules come from the earlier version of this document. Nothing builds
them, and they are not the owner's words. They are kept so that they are not
lost.

`Reference`:

- It is an ordered path, given as often as needed, to the `.UBE` file of
  another `Library` project. Unlike a `Source` path it may use `..`.
- The path is relative to the project file that holds it. An absolute path, a
  path given twice and a missing file are errors. No registry, environment
  variable, network or other search path is used.
- References must not form a circle, must not name the project itself, and
  must not lead to two projects with the same `Name`.
- Only the projects that are named directly give their `Public` names to the
  project. `Friend` never crosses from one project to another.
  `Project.Module.Member` names a member in full.

Project groups (`.UBG`):

```text
UBE-ProjectGroup 1
Name = "Paint Suite"
Project = "Paint.UBE"
Project = "tools/AssetPacker.UBE"
```

- The file is written like a `.UBE` file. `Name` and at least one `Project`
  are needed. Each `Project` names a `.UBE` file.
- A group only lists projects to build. Each project keeps its own settings
  and its own output. Two projects in one group do not use each other because
  of that.
- A circle, a project listed twice, a missing file and a path outside the
  folder are errors.

Binary resources (`.UBR`):

- Binary data is never written inside a `.bas`, `.frm`, `.cls`, `.ctl`, `.UBE`
  or `.UBG` file. It lives in a `.UBR` file, normally beside the source file
  that uses it and with the same name (`PaintWindow.frm` and
  `PaintWindow.UBR`). A project lists each `.UBR` file with `Resource`. The
  text of a form names an entry in the `.UBR` file.
- Layout, all numbers little-endian. A 16-byte header: the eight bytes
  `UBEUBR1\n`, a `UInt32` number of entries, a `UInt32` length of the
  directory. Each directory record: a `UInt16` length of the name, a `UInt16`
  flags field that is zero, a `UInt64` offset and a `UInt64` length of the
  data, 64 upper-case hexadecimal ASCII characters of SHA-256, then the bytes
  of the name.
- A name uses only `A-Z`, `a-z`, `0-9`, `_`, `-` and `.` and has 1 to 255
  bytes. The records are in strict order of their names, byte by byte.
- The data follows the directory in the order of the records, without gaps
  and with nothing after it.
- A file has at most 64 MiB and 1,024 entries.
- A reader checks every length, offset, name, order and hash before it gives
  out data. A cut-off or damaged file, an unknown version, a size that is too
  large and a missing entry give a message, never a crash and never a read
  outside the file.
- When a program is built, the entries it uses are put into the program as
  read-only data. A `.UBR` file that no project lists is not read.
