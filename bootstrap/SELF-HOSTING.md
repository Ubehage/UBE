# Self-hosting: the UBE compiler builds itself

*Self-hosting* means that the UBE-written compiler can compile its own source.
The chain is:

1. VB6 builds the seed, `UBE-Bootstrap.exe`.
2. The seed builds the UBE compiler from the sources in `../compiler/` and
   `../std-lib/`.
3. That compiler builds the same sources again (the *first self-build*).
4. The result builds them once more (the *second self-build*).

The two self-builds must be the same: the LLVM IR is identical byte for byte,
and the executables differ only in the four-byte time stamp of the PE COFF
header.

This was first reached on 2026-11-13. The records are in
[RECORDS.md](RECORDS.md) and in the
[self-hosting gate](tests/self-hosting/README.md). Newer self-build results are
in [`../compiler/FLOATING-POINT.md`](../compiler/FLOATING-POINT.md).
Compilation with several threads and source-level debugging are checked by
other gates, not by this one.

## The compiler source package

The seed does not accept project references, and a source path may not leave
the folder tree of its project file. The compiler's sources lie in several
folders. So `tools/self-host-sources.ps1` copies them into one folder first:

- `../compiler/Compiler.UBE` gives the source files and their order.
- Every file is copied byte for byte. No procedure body is changed.
- More source files can be added with `-AdditionalSources`.
- The script writes a new `Compiler.UBE` and a list of hashes,
  `sources.sha256`. Together they identify exactly what is compiled.
- A source package is not a compiler build. `tools/build-compiler.ps1` makes
  the package and then builds it.

`tests/self-hosting/package-check.ps1` checks the packaging.

## Limits

The UBE compiler counts the bytes and lines of the LLVM IR it writes with
checked `LongLong` arithmetic. It has no fixed limit on output size. Its
storage for a project grows as needed. Its limits on representation, layout,
recursion and work remain. The limits of the seed are in
[README.md](README.md) and [LOWERING.md](LOWERING.md).

## Which part does what

In the UBE compiler:

- **`ProjectManifest`** parses the bytes of a project file in ordinary UBE
  code. It keeps the source entries in order and refuses unknown and
  unsupported settings. It does not touch the file system. Path normalization,
  the check that a file really lies inside the project folder, and the search
  for duplicate files belong to project loading.
  See [tests/project-manifest](tests/project-manifest/README.md).
- **Project loading** reads each source file, keeps its original identity and
  calls `ProjectSyntax.TryAppendModule` in project order. An error keeps the
  location in the project file or in the source. A project that was loaded
  only in part cannot reach code generation.
  See [tests/project-loading-ube](tests/project-loading-ube/README.md).
- **Command handling and the choice of backend** are ordinary UBE code.
  Arguments and diagnostics are counted UTF-8 byte arrays, so the compiler
  does not need managed `String` only to be able to run. Quoting and parsing
  of the Windows command line belong to the Windows library. Arguments for a
  child process are never passed through a shell.
  See [tests/command-options](tests/command-options/README.md).
- **Small target primitives** supply the command line bytes, the standard
  streams, path queries, exclusive staging, process control and publication in
  the file system. Each has its own gate under `tests/`. A procedure is not
  treated as a primitive because of its name alone.
- **`NativeLowering`** owns the validation of what it emits and its private
  scratch storage. Its caller owns the output file token, closes or discards
  the stage, and publishes the final file. The runtime and template files
  under `../compiler/llvm/` are fixed, reviewed target support. The bodies of
  the compiler's procedures are always generated from the current source.

State for one compilation request belongs to the caller. There is no
process-wide "current project" or "current diagnostic".

## Keeping an earlier output safe

The UBE compiler repeats what `src/NativeBackend.bas` in the seed does:

1. Resolve the output path through its existing parent folder.
2. Refuse an output that is the same file as any input, also through a hard
   link.
3. Reserve a private stage folder beside the output.
4. Run the backend tool directly, hidden, with a time limit.
5. Check the native file the tool produced.
6. Publish only after all of that succeeded.

In each of these cases the output file that existed before stays unchanged: a
missing tool, a tool that exits with a code other than zero, a time-out, a
missing or malformed result, a failed write, flush or close, and a failed
publication.

Further rules:

- When a resource cannot be released, its owner keeps it, so that the release
  can be tried again.
- Cleanup keeps the first diagnostic. It never deletes a path that it did not
  create.
- When the output has been published and only the cleanup of the temporary
  stage fails, the build has still succeeded. The cleanup failure is a
  warning.

[tests/output-publication](tests/output-publication/README.md) describes the
publication code and its gate.

## What the acceptance checks

1. Each library and target dependency has a gate that runs native programs at
   O0 and O2. It covers valid input, invalid input, and failure followed by
   recovery. It checks that outputs are published whole or not at all, the
   exact status, that `Err` keeps its value across a successful call, and that
   every owned resource is released.
2. The seed builds the real UBE command driver and compiler sources. The
   result is tested with projects of several modules, source diagnostics,
   missing inputs and assets, invalid arguments and guarded publication of the
   backend's output.
3. That executable compiles the same source package into a new compiler, and
   the new compiler does it again. The runnable UBE driver does this work
   itself: no entry point added by a test and no procedure body generated by
   the host may take its place.
4. The LLVM IR of the two self-builds is compared byte for byte. The native
   files are compared after only the documented time-stamp bytes are set to
   zero. Every other difference is reported, not hidden. The seed and the UBE
   compiler may number their IR values differently, so the two are compared by
   the behaviour of the programs they build.
5. The same sets of valid, invalid and recovery cases run through the seed and
   through the UBE compiler. They include checked scalar and error flow,
   records and arrays, aliases, file operations, initialization, bounds,
   malformed source, failed backends with an earlier output kept, and recovery
   afterwards. A changed input must change the observed result.
6. The commands, the exact identities of sources and built files, the results
   and the limits are recorded: see [RECORDS.md](RECORDS.md) and
   [tests/self-hosting](tests/self-hosting/README.md).
