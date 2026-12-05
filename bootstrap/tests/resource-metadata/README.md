# resource-metadata gate: facts about open files and folders

Run `check.ps1` with `-BootstrapExe` pointing to the current bootstrap. The
gate executes its assertions at O0 and O2 for:

- ownership of an open folder;
- the final path read from the same owner;
- the identity of a file, checked with a hard link;
- the length of a file opened for reading and of one opened for writing;
- the spelling of the path of the running executable;
- a 64-bit clock in milliseconds that never goes back.

It compares the standard output of the executable and the bytes of the files
on its own.

## Rules of the primitives

- `File.TryIdentity` writes exactly 12 identity bytes, and only after the
  query succeeded. The bytes have no meaning to the caller except for
  comparison.
- `File.TryLength` rejects folders and processes, and lengths that do not fit
  a `Long`.
- `File.Close` and `FinalPath` accept the file kinds 1 and 2 and the folder
  kind 3. A process, kind 4, has its own close operation.
- A failed close keeps ownership.
- A file opened for writing also asks for `FILE_READ_ATTRIBUTES`, together
  with `GENERIC_WRITE`.
- The resource registry is described in [FILE-IO.md](../../FILE-IO.md).

## Injected failures

The script `fault-check.ps1`, which has been removed, executed 44 injected
cases at both optimization levels: identity and length queries, output
capacity and aliases, owners of another kind, the spelling, conversion and
allocation of the executable path, clock values that use all 64 bits,
failures of the namespace operations (see
[namespace-operations](../namespace-operations/README.md)) and a second try.
Every case checked the result, unchanged outputs, the exact status and `Err`,
the number of native calls, a successful second try, disposal and zero live
blocks. A refused allocation was exercised on both allocation attempts.

## Recorded result

Evidence: source gate f0be9542-2ec5-4a91-91da-50a7e369657c; 88 failure/recovery cases 36b58ce0-3279-4d52-b5f7-41792460d57b under the system temporary directory.
