# namespace-operations gate: creating, removing and replacing files and folders

Run `check.ps1 -BootstrapExe <current bootstrap>`. The gate executes 44
assertions at O0 and O2 for these primitives:

| Primitive | Does |
|---|---|
| `Path.TryKind` | Tells whether a path is nothing, a file or a folder. |
| `Directory.TryCreate` | Creates a folder. Fails when it exists. |
| `Directory.TryRemove` | Removes a folder. Only an empty folder is removed. |
| `File.TryDelete` | Deletes a file. |
| `File.TryReplace` | Moves a file over another. |

- `File.TryReplace` uses `MoveFileExW` with flags 9 (replace existing and
  write through). It does not copy between volumes.
- Paths go through the shared strict UTF-8 path decoder and have at most 4096
  bytes.
- No primitive removes folders recursively. No primitive decides how the
  compiler publishes its output.

## Results and error numbers

| Case | Native error | `Failure` | `Err` |
|---|---|---|---|
| Create only: the name exists | 80 or 183 | 17 | 58 |
| Any operation: the path is missing | 2 or 3 | 18 | 53 |
| Any other refusal by the operating system. This includes 80 and 183 when the operation is not a create. | other | 5 | 57 |
| Invalid request | | 1 | 5 |
| Allocation failure | | 3 | 7 |

`Path.TryKind` succeeds with `Kind` 0 only for the native errors 2 and 3. It
gives `Kind` 1 for a file and `Kind` 2 for a folder. On any other error it
returns `False` and leaves `Kind` unchanged.

## What the gate checks

The gate checks the exact bytes of a replaced file, that a missing source
leaves the destination unchanged, refusals for the wrong kind of path, and
clean-up. The [resource-metadata gate](../resource-metadata/README.md) records
injected failures of these primitives: collisions, access refusal, missing
paths, replacement across volumes, aliases, allocation failure, recovery and
leak checks.

## Recorded result

Evidence: 04e4aad6-d24d-4b83-98c8-8f07168b7fef.
