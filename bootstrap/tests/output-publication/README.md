# Output publication

`OutputPublication` (`compiler/src/OutputPublication.bas`) is the module of the
UBE compiler that writes an output file safely. The compiler first writes into
a private *stage* folder beside the output. Only a finished and checked file is
moved to the output name. This gate checks that module.

All paths are byte arrays that start at index zero and hold UTF-8 text. Source
paths use `ProjectLoader.SourcePath` records and the loader's one array of path
bytes. The caller keeps every owner and every request value.

## API

### `TryPrepare`

`TryPrepare(Requested, ManifestPath, PathBytes, Paths, SourceCount, Output, Stage, StageOwned, Token, Failure)`

- It requires `Token = 0` and `StageOwned = False` on entry.
- It resolves the output through its existing physical parent folder. The
  parent folder is opened and its real path is read back, so a junction in the
  path is replaced by the folder it points to.
- It refuses an output that is a folder, and a file name that ends in a dot or
  a space.
- It compares the project file and every source with the output, both by
  canonical path and by the 12-byte file identity.
- It reserves a folder `.ube-<tick>-<attempt>` beside the output, with
  exclusive creation. It tries again only for the collision status 17, at most
  128 times.
- `Output` and `Stage` are scratch storage of the request. They are not set
  together as one step.
- As soon as the folder exists, `StageOwned` is set. The caller must then
  clean up.

### `TryProtectPath`

`TryProtectPath(InputPath, Output, Token, Failure)` resolves the output by
itself. It refuses an output that is the same file as one more input, such as
an asset or a tool, by canonical path or through a hard link.

### `TryStagePath`

`TryStagePath(Stage, Kind, Result, Failure)` returns the path of one known file
in the stage. `Result` is unchanged when the call fails.

| Kind | Constant | Filename |
| --- | --- | --- |
| 1 | InputIR | input.ll |
| 2 | Executable | output.exe |
| 3 | ImportDefinition | kernel32-memory.def |
| 4 | ImportLibrary | kernel32-memory.lib |
| 5 | ImportLog | import.log |
| 6 | CompilerLog | clang.log |

### `TryCommit`

`TryCommit(ManifestPath, PathBytes, Paths, SourceCount, Output, Stage, StageOwned, Kind, Token, Failure)`

- It checks the parent folder of the output and the protected project inputs
  again, and then replaces the destination.
- Only `InputIR` or `Executable` may be committed.
- The caller must close and check the file before the call.
- After the commit the caller still owns the stage folder and must clean it
  up.

### `TryDiscard`

`TryDiscard(Stage, StageOwned, Failure)`

- It deletes only the six known files and the three emission files
  (`emission-0.ll`, `emission-1.ll` and `emission-2.ll`, the paths that
  `TryEmissionPath` gives). Then it removes the empty folder.
- For the deletion of a file, only the status 18 (file is missing) is
  accepted as harmless.
- An unknown file in the folder prevents the removal. Nothing is deleted
  recursively.
- `StageOwned` becomes `False` only when the folder was removed.
- An earlier error is kept; cleanup does not replace it.
- When a close fails, `Token` is kept so that the caller can try again, with
  `FileBytes.TryClosePreservingError`.

### Other public procedures

The module also has `TryEmissionPath`, `TryReserve`, `TryValidateReservation`,
`TryReserveStage` and `TryRelease`. They are not described in this file. The
script `lease-check.ps1` in this folder checks the reservation procedures.

## Recorded result

Command run on 2026-11-13:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/output-publication/check.ps1 -BootstrapExe "C:\Users\Ubehage\AppData\Local\Temp\ube resource metadata f0be9542-2ec5-4a91-91da-50a7e369657c\build\UBE-Bootstrap.exe"
```

The recorded result, as written then:

> Passed23 real-I/O cases at O0/O2, including exact published bytes, source/manifest path
> and hardlink protection, junction physical parents, collision retry/exhaustion, failed
> close ownership, commit-time alias rechecks, replacement failure, unknown-file refusal,
> and delete/removal recovery. Additional protected-input hardlink and nonalias cases passed.
> All118 observed prepare allocation sites and retries preserved prior output and recovered
> with balanced owners. A changed expected physical path failed at exact assertion107.

Evidence: `C:\Users\Ubehage\AppData\Local\Temp\ube publication 6dd9414b-4377-498a-acb9-f0244eaa0e08`.

This run checked how publication works. It did not check the validation of the
PE file or a compiler that builds itself.

No run of `lease-check.ps1` is recorded in this file.
