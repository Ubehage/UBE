# windows-paths gate: the path helpers of the standard library

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/windows-paths/check.ps1 -BootstrapExe <path-enabled-bootstrap-executable>
```

The gate compiles the `WindowsPaths` module of the standard library with the
buffer, UTF-8, file-error and path-primitive declarations it needs (the
primitives are described in [path-primitives](../path-primitives/README.md)).
It checks the exact native output at O0 and O2.

- `GetFullPathNameW` supplies the expected normalized paths.
- `CompareStringOrdinal` supplies the expected results of comparison without
  regard to Unicode case. The tests do not replace it with a comparison that
  depends on the locale or handles only ASCII.
- Generated executables must have AMD64 PE headers and finish within 60
  seconds.
- Source snapshots, LLVM IR, executables and diagnostics stay in the folder
  the script prints.

## The helpers

All helpers return a `Boolean`. Arrays are zero-based counted `Byte` storage.

- Inputs are strict UTF-8, contain no NUL and have at most 4,096 bytes, the
  limit for file paths.
- A result array holds exactly the bytes of the result.
- A path argument cannot be the same variable as the scalar `Failure` or
  `Boolean` output; the types of the `ByRef` parameters prevent it. An input
  array and `Result` may be the same array.

| Function | Contract |
| --- | --- |
| `TryNormalizePhysical(InputPath, Result, Failure)` | Converts the spellings `\\?\C:\...` and `\\?\UNC\server\share\...` to ordinary absolute drive and UNC paths, changes slash separators to backslashes, and removes separators at the end, except for a drive root. Rejects device namespaces, incomplete roots, invalid path characters and components that are exactly `.` or `..`. |
| `TryParent(Path, Result, Failure)` | Normalizes the spelling and gives the parent. The parent of a drive root or UNC root is the root itself. |
| `TryResolveSource(Root, Relative, Result, Failure)` | Checks the characters allowed in a relative path, joins it to the normalized root, lets the operating system normalize the full path, and requires that the result lies strictly inside the root. `.` and `..` in the relative path are allowed when the result stays inside the root. Checking the file extension of a source is the work of the project loader. |
| `TryIsWithin(Root, Path, Within, Failure)` | Requires a complete folder prefix and a path that goes beyond it. The root itself, and a sibling whose name starts the same way, give `Within` = `False`. Whole prefixes are compared with the Windows ordinal primitive. |
| `TrySamePath(First, Second, Same, Failure)` | Compares complete normalized spellings with the Windows ordinal comparison, case ignored. This compares spellings. It does not find out whether two paths are the same file, for example through a hard link. |

Results:

| Outcome | `Failure` | `Err` |
|---|---|---|
| Success | 0 | unchanged |
| Invalid input or a path the rules do not allow | 1 | 5 |
| Allocation failure | 3 | 7 |
| A primitive of the operating system failed | the pair that primitive reported | |

Every failed operation leaves the previous `Result`, `Within` or `Same`
unchanged. Scratch storage and output belong to the call and its caller.
There is no global compiler state.

`TryNormalizePhysical` normalizes **spelling only**. It has its name because
it is used on final paths returned from an open file handle. Neither
full-path normalization nor these comparisons prove that a file physically
lies inside a folder. The loader must take the final path from the same open
source handle and check it against its physical root before it accepts the
source.

## What the gate checks

- Exact conversion of extended drive and UNC paths; parents and roots of
  drive and UNC paths; relative paths with harmless dot segments; forward
  slashes; paths normalized by the operating system; refusal of a sibling
  with the same prefix and of the root itself; Unicode paths; and spellings
  that are equal without regard to Unicode case but differ in UTF-8 length.
  The folder prefix is taken at separator boundaries, never by cutting a
  case-folded name at a byte count.
- Invalid inputs: absolute or rooted source references, escape through the
  parent, device paths, incomplete UNC roots, forbidden characters, malformed
  UTF-8, NUL and too many bytes.
- Exact byte and `Boolean` checks show that a result is stored as a whole or
  not at all, that an earlier `Err` is unchanged, and that a destination may
  be the same array as an input, on success and on failure.
- For each of the five helpers the native test measures the allocations of a
  valid call. It then makes every observed allocation fail, together with its
  retry. Every refusal must leave the outputs of the caller unchanged and
  report `Err` = 7 and `Failure` = 3. The same input must succeed after every
  fault, and disposing the context must leave zero observed live blocks.
- Changing the first input path while keeping its expected bytes must give
  exactly exit code 100.

No run of this gate is recorded in this file.
