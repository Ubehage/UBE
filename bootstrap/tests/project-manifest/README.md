# Project manifest parser

This gate checks `compiler/src/ProjectManifest.bas`. That module of the UBE
compiler parses the text of a `.UBE` project file (the *manifest*). It is
ordinary UBE code. It does not touch the file system, parse source modules,
run a backend or publish output.

## API

### `TryParse`

`ProjectManifest.TryParse(Text, Sources, Info, Diagnostic) As Boolean`

`Text` is a `Byte` array that starts at index zero and holds the whole
manifest as UTF-8.

- The input may be as large as storage allows. Counts and coordinates are
  checked `Long` values.
- The text may start with a byte-order mark.
- Lines may end in LF or CRLF.
- Refused: invalid UTF-8, NUL, DEL, other control characters except tab, and a
  CR without LF.

`Sources() As ProjectManifest.ValueSpan` receives one record for each `Source`
entry, in order. A record has `Start`, `Length` and `Line`.

- `Start` is a byte offset into the unchanged input, counted from zero.
- `Length` is the length of the raw text between the quotes.
- `Line` is counted from one.
- The caller must keep the manifest bytes unchanged while it uses the spans.

`Info As ProjectManifest.ManifestInfo` contains:

| Field | Meaning |
|---|---|
| NameStart, NameLength | Raw project-name span in input bytes |
| SourceCount | Exact published Sources length |
| IsExecutable | True for Exe; False for Library |
| Optimization | 0, 1, 2, 3; 4 means Size; default 2 |
| DebugInformation | 0 None, 1 Line, 2 Full; default Full |

Accepted content:

- Only the keys `Name`, `Kind`, `Startup`, `Source`, `Optimization` and
  `DebugInformation`.
- A source path must end in `.bas` or `.cls`.
- `Startup` must be `Main` for an `Exe` project. A `Library` project must not
  have `Startup`.
- Names are ASCII identifiers of at most 128 characters.
- Letter case is folded for ASCII only and does not depend on the settings of
  the computer.

A single-value key given twice, a missing required field, an unknown key, an
unsupported feature and an invalid value each give a diagnostic.

### Source path spelling

The parser checks only the spelling of a source path:

- it is not empty;
- it does not start with `/` or `\`;
- it has none of the characters that Windows forbids in a file name;
- it has at most 32,767 UTF-16 units;
- it ends in `.bas` or `.cls`.

**This is not a check that the file lies inside the project folder.** The
parser does not resolve `.` and `..` segments, symbolic links or aliases. The
loader does the rest: it normalizes the path, checks the final path through
the open file handle, refuses a path that leaves the project folder, refuses a
file that is listed twice, reads and closes each source, and adds its syntax
in source order. See [project-loading-ube](../project-loading-ube/README.md).

### `TryCopyValue`

`TryCopyValue(Text, Start, Length, Result() As Byte) As Boolean` decodes the
text between one pair of quotes into a new `Byte` array that starts at index
zero. A doubled quote becomes one quote. It checks the bounds and the pairing
of quotes. `Result` is unchanged when the call fails.

The `Name` and `Source` values that `TryParse` accepts contain no quote. This
function still implements the general rule for quoted values.

### Status and failure

- Both functions return a new status on each call.
- A successful call leaves `Err` as it was.
- When `TryParse` fails, `Sources` (elements and bounds) and every field of
  `Info` stay as they were. The parser works in private storage and publishes
  only after success.
- `Diagnostic` always describes the current call.

## Diagnostic codes

| Code | Meaning |
|---|---|
| 0 | Success; line and column are zero |
| 1 | Missing or unsupported manifest header |
| 2 | Invalid entry/quoted-value syntax |
| 3 | Duplicate scalar key |
| 4 | Invalid project identifier |
| 5 | Invalid scalar value or Library Startup |
| 6 | Recognized but unsupported key/source extension |
| 7 | Unknown key |
| 8 | Required project field missing |
| 9 | Manifest/source-count limit |
| 10 | Invalid text encoding or forbidden character |
| 11 | Invalid relative source-path spelling |
| 12 | Storage or controlled runtime failure |

Lines and columns of a failure are counted from one. For an encoding error the
column counts UTF-16 units. For an entry syntax error the location is the
start of the key; the whitespace before it is ASCII. For a missing field the
location is the last line that was inspected.

Code 9 is given when the input or the number of sources reaches the largest
`Long` value. There is no smaller limit on the number of sources.

## The gate

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/project-manifest/check.ps1 -BootstrapExe "<qualified VB6 bootstrap executable>"
```

The gate compiles the real `ProjectManifest` module, together with a test
module that observes it, with the given bootstrap. Separate LLVM harnesses
supply the input bytes and the expected values while the program runs. The
native executables must have AMD64 PE headers. The gate links without a
stack-probe helper.

At both O0 and O2 the script checks:

- Manifest vectors: header, byte-order mark, letter case, whitespace, LF and
  CRLF, Unicode paths, the order of source values, every optimization and
  debug setting, `Library` defaults, a `.cls` source, malformed syntax and
  encoding, invalid paths and values, missing and duplicate keys, unsupported
  and unknown keys, and manifests with 128 and with 129 sources (both must
  pass).
- For each vector: the exact metadata, names, first and last path and the line
  of the first source. A refused vector must leave the earlier output
  unchanged. A successful one must leave `Err` unchanged.
- Seven direct checks of `TryCopyValue`, with valid and invalid spans.
- The parser's allocation sites, each failed together with its retry: exact
  allocation counts, earlier outputs unchanged, a successful call afterwards,
  and no live native block after disposal.

Negative control: a changed expected name must give exit code 1.

## Recorded results

Latest command recorded in this file, on 2026-11-13:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/project-manifest/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube system primitives 74f4f9c9-eb02-4e20-a63e-871e3d04c435\build\UBE-Bootstrap.exe"
```

It passed. At that time the script had 52 manifest vectors, including
128/129-source and input-byte limits, seven direct quoted-interior decoding
and invalid-span observations, and three observed parser allocations.
Evidence:
`C:\Users\Ubehage\AppData\Local\Temp\ube manifest 289583d9-883f-4190-87c4-ac7afd17bb85`.

The parser and the script changed after that run: the limit of 128 sources
was removed, `.cls` sources are accepted, and the script now fails seven
allocation sites. A newer run (53 vectors, seven allocation sites) is recorded
in [`compiler/IDE-CONTEXT.md`](../../../compiler/IDE-CONTEXT.md).

The gate does not check loading from disk, whether a path really lies inside
the project folder, a compiler that builds itself, or use from several
threads.
