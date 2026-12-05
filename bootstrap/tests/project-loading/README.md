# Project loading gate

This gate checks the `--check` command of the bootstrap: loading a `.UBE`
project file and the headers of its source files.

Run from the repository root:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/project-loading/check.ps1
```

The script builds `bootstrap/UBE-Bootstrap.vbp` with the installed VB6
compiler, using `/make`, `/out` and `/outdir`. VB6 reads its registry entries,
so it may have to run outside a restricted sandbox. The script changes no
registry setting. To test an executable that is already built, name it with
`-BootstrapExe`:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/project-loading/check.ps1 -BootstrapExe 'C:\path\UBE-Bootstrap.exe'
```

The gate does not need LLVM.

All builds, test files, output and logs go to a new temporary folder whose
name contains spaces. The script prints the folder and keeps it, after success
and after failure. Child processes run hidden. The script keeps the process
handle before it waits, and each process gets 30 seconds. Test files are
written as UTF-8; the cases with malformed bytes are written as bytes.

## What the gate checks

### Successful loads

A successful `--check <project.UBE>` must exit with 0, write nothing to the
error stream, and print exactly these lines in this order:

```text
PROJECT <project name>
MODULE <first module>
MODULE <next module>
CHECK OK
```

The cases cover:

- three modules in the order of the project file;
- relative paths in subfolders;
- a call from an unrelated current folder;
- spaces in paths;
- a UTF-8 byte-order mark, and Unicode text in source comments;
- file names that contain U+9000 and the surrogate pair of U+1F680;
- setting keys in any letter case;
- `Optimization` and `DebugInformation` left out;
- a `Library` project without `Startup`;
- the sample `bootstrap/examples/multi-module/Demo.UBE`, which must load
  `Program` and then `Arithmetic`;
- the same load twice, with the same output;
- a valid run after a separate run that was refused.

Each run is a new process. The gate does not test a second load inside one
process.

### Refused loads

A refused load must exit with 1, name the expected diagnostic category, and
not print `CHECK OK`. For malformed quoted values and invalid source headers
the diagnostic must also give the file name and the line number, counted from
one. The cases cover:

- source paths that are missing, leave the project folder, are absolute, or
  are given twice;
- two modules with the same name, and a single-value key given twice;
- unknown keys;
- malformed quoted values and malformed UTF-8;
- a source file without a header or without a module name;
- a wrong source kind, file extension or version;
- unknown and malformed reserved attributes in the source header;
- an empty project file and an empty source file;
- missing required fields;
- an invalid project kind, and `Startup` in a `Library` project;
- a NUL character in source text;
- an NTFS junction that leads out of the project folder;
- the unsupported keys for references, resources and a start-up form.

The temporary junctions are kept with the evidence. They point only to another
test folder that the script made.

A wrong command line must exit with 2 and report `E_USAGE`.

### Limits

Refused: a project file above 64 KiB, one source above 1 MiB, all sources
together above 8 MiB, more than 128 sources, and a module name longer than 128
characters. A source of exactly 1 MiB and a project of exactly 128 modules
must pass.

Settings that are left out are accepted. `--check` does not print their
default values, so the gate does not check them.

## What the gate does not check

The gate checks only the outcomes listed above. It does not check the parsing
of statements, name and type checking, the choice of the entry procedure,
error handling, code generation or Unicode identifiers. A successful
`--check` does not mean that the project can be built.

One test source has attribute-like text after its body starts. It shows that
the loader does not interpret the body. That source is not meant to be a valid
UBE program.

## Recorded result

Passed on 2026-11-10 with VB6 6.00.9782:

- `project-loading/check.ps1`: rebuilt unmodified production sources and passed
  all 54 CLI cases; `ube project loading dbd30a59-26f6-43b5-a9d9-e3b4c6143261`.

The evidence folder is under `C:\Users\Ubehage\AppData\Local\Temp`.
