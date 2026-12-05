# UBE project loading

This gate checks the project loader of the UBE compiler
(`compiler/src/ProjectLoader.bas`) together with `ProjectManifest`,
`WindowsPaths` and `FileBytes`. The loader reads the project file and every
source file, in order, and keeps the bytes and the parsed syntax.

The gate does not check the binding of procedure bodies, code generation, LLVM,
the publication of executables or self-hosting.

## `ProjectLoader.TryLoad`

```vb
ProjectLoader.TryLoad(ManifestPath, PackageName, PathBytes, Paths, _
    Bytes, Tokens, Nodes, Modules, Counts, Info, Diagnostic, Token)
```

All arguments are `ByRef`:

| Argument | Meaning |
|---|---|
| `ManifestPath` | The path of the project file: a `Byte` array from index zero that holds UTF-8. It is not changed. |
| `PackageName`, `PathBytes` | `Byte` arrays owned by the caller. |
| `Paths` | An array of `ProjectLoader.SourcePath` records: `Start`, `Length` and `ManifestLine`. Each record names one complete canonical path in `PathBytes`. Its index is the index of the matching `ProjectSyntax.ParsedModule`. |
| `Bytes`, `Tokens`, `Nodes`, `Modules`, `Counts` | The storage types of `ProjectSyntax`. Source bytes, tokens and nodes are in the order of the project file. |
| `Info` | `ProjectManifest.ManifestInfo`. |
| `Diagnostic` | `ProjectLoader.LoadDiagnostic`. |
| `Token` | The `Long` that owns the open file. It must be zero on entry. |

The result is a new `Boolean` status for this call. It does not depend on what
`Err` held before. The arguments must be separate storage owned by the caller.
The caller must not change them from another thread during the call, and no
two of them may be the same storage.

The module has other public procedures (`TryLoadWithContext`,
`TryLoadManifest`, `TryAppendSupport`, `TryAppendLibrarySources`,
`TryAppendStandardLibrary`, `TryCopyPathSpan`). They are not described in this
file.

### What a call changes

- When `Token` is not zero on entry, the call is refused before it changes
  `Counts`, `Info` or any array. The caller still owns the token.
- For an accepted call, `Counts` is set to all zero and `Info.SourceCount` to
  zero before any scratch storage is changed. While the counts are invalid,
  the arrays and the other fields of `Info` are not a usable result.
- The loader works with private counts. It writes `Counts` and the complete
  `Info` only after every source has been read, closed and parsed.
- After any failure the public counts stay invalid. The request is made
  invalid on purpose; the many arrays are not published as one atomic step.

### File ownership after a failure

- When a close fails, `Token` stays non-zero so that the caller can clean up.
  The loader does not try the close again by itself.
- When an earlier failure is followed by a failed cleanup close, the
  diagnostic and `Err` of the earlier failure are kept.
- After a failure the caller must retry any close that is still owed before
  it starts another request.

## Loading sequence

The project file:

1. The path must end in `.UBE`.
2. The loader opens the file and gets its canonical path through the same
   open handle.
3. It removes the extended Windows path prefix and finds the folder that
   really contains the file.
4. It reads the bytes and closes the file.
5. `ProjectManifest` checks the settings and the ordered source entries.

Each `Source` entry:

1. `WindowsPaths` joins and normalizes the full path and checks, on the text
   of the path, that it stays inside the project folder.
2. The loader opens the file and gets the final physical path through the same
   token that will supply the bytes.
3. It checks that the physical path is inside the project folder, and compares
   it with the canonical paths already loaded. The comparison is the Windows
   ordinal comparison that ignores letter case.
4. Only then it reads the source.
5. It closes the file. Then `ProjectSyntax.TryAppendModule` scans and parses
   the original bytes.

Guarantees:

- The canonical path of a source is stored before the source is read or
  parsed, so a diagnostic can name it.
- Only one file is open at a time, however many modules there are.
- The current folder of the process is never changed.
- A source that a junction leads outside the project folder is refused before
  any of its bytes are read.
- Two spellings that resolve to one canonical path are duplicates.
- Two hard-link names of one file are not compared by file identity. This
  matches the path-based rule of the bootstrap.

Limits: the storage for source entries, module tables and canonical paths
grows as needed, with checked `Long` counts and a controlled failure when
allocation fails. There are no fixed limits on modules, sources, tokens or
nodes. A path may have at most 4,096 bytes. The evidence for growth and
rollback is in
[Single/Double support](../../../compiler/FLOATING-POINT.md). Project
references, resources and the other unsupported manifest features are refused.

## Diagnostics

`LoadDiagnostic` has the fields `Stage`, `Code`, `Reason`, `ModuleIndex`,
`Line`, `Column`, `PathStart`, `PathLength`, `SourceStage`, `ByteOffset` and
`Utf16Offset`.

| Stage | Meaning of Code |
|---|---|
| 0 | Success; ModuleIndex is -1 |
| 1 | Invalid incoming owner or manifest path (Code 1) |
| 2 | Manifest open/canonical path/parent failure |
| 3 | Manifest byte read or close failure |
| 4 | ProjectManifest diagnostic code |
| 5 | Source lexical path resolution/containment |
| 6 | Source open/physical path/containment or duplicate canonical path |
| 7 | Source byte read or close failure |
| 8 | ProjectSyntax diagnostic; SourceStage distinguishes scan/parse/retention |
| 9 | Request storage failure (Code 8) |

Codes:

- A stage that calls the operating system or the library keeps the failure
  code of the operation it called.
- Code 11 with Reason 1: a path was refused because it leaves the project
  folder.
- Code 3 with Reason 2: a canonical path was given twice.
- Code 12: an unexpected language error, caught in a controlled way, in the
  stage that was running.

Locations:

- `ModuleIndex` is counted from zero for source operations and is -1 for
  operations on the project file.
- Before the canonical path of a source is stored, `Line` is the line of its
  `Source` entry in the project file, and `PathLength` is zero.
- After it is stored, `PathStart` and `PathLength` name the canonical path in
  `PathBytes`, also when the request fails later.
- At stage 7, `Line` is still the line of the `Source` entry.
- At stage 8, `Line`, `Column`, `ByteOffset` and `Utf16Offset` come directly
  from the scanner or parser.
- The diagnostic can be read even while the request counts are invalid.

## The gate

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/project-loading-ube/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube path primitives 0d868d63-27a3-45a4-9e74-2f8aa888b7cd\build\UBE-Bootstrap.exe"
```

This command first passed on 2026-11-13, at O0 and O2. The gate checks:

- Fifteen runtime cases: ordered original bytes/canonical paths, actual compiler
  and library modules, missing source, malformed manifest/source, duplicate
  module identity, duplicate canonical path, lexical escape, junction escape,
  junction alias duplicate, incoming owner refusal, failed close with retained
  ownership, manifest/source read failure, and primary read failure combined
  with failed close.
- Exact counts of bytes read show that a refused physical escape is never
  read.
- Exact source diagnostics include the failing module and canonical path.
- The `Err` of a first read failure is kept when cleanup fails too; the caller
  can close the kept token afterwards. Every case ends with zero handles and
  zero native blocks.
- All 155 observed successful allocation sites are failed, including the
  allocator's retry, at both optimization levels. Every failure leaves counts
  invalid, releases resources, and permits exact same-context recovery.
- A changed expected-source-byte control. A failed assertion exits with
  `assertion * 100 + case`, so this control expects 701 (assertion 7,
  case 1).
- Nine *support append* cases at O0/O2. They cover equal public/private module
  names, absent manifest/source, malformed support tail, same-domain duplicate,
  executable-manifest refusal, and strict installed-source validation: the
  actual source closure, wrong source count, and changed source bytes. The
  closure is the list in `runtime/managed-support-sources.txt`. It had nine
  sources in the recorded run `54eadedd`; today it has 20.
  The strict checks happen before the same owned byte buffer is parsed. Every
  failed append preserves the original bytes/tokens/nodes/modules and counts,
  then recovers with correct domain and canonical diagnostic path. All owners
  balance.

The gate links without a stack-probe helper and runs real native code. The
loader keeps the loading of the project file and of the sources in separate
helper procedures; one single procedure exceeded the limit for temporary
frames.

## Recorded results

Newest run recorded in this file:
`ube project source 54eadedd-e949-4248-a7ff-f5c97937c6a5`. It passed nine
append cases at O0/O2. The original loader cases and all 155 allocation
fault/retry sites also passed.

The first set of cases passed on 2026-11-13. Its final rerun left its
evidence in
`C:\Users\Ubehage\AppData\Local\Temp\ube project source 2383c9d4-ae19-4cbc-8dee-deedcff1987c`.
It used `check.ps1 -BootstrapExe` with the seed
`C:\Users\Ubehage\AppData\Local\Temp\ube llvm writing e261ff6b-d0f4-42c6-a1cd-dc387eeb1d17\build\UBE-Bootstrap.exe`.
The run of 2026-11-20 that added the first six append cases is recorded in
[`runtime/support-linkage.md`](../../../runtime/support-linkage.md).
