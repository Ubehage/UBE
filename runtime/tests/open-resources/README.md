# Open resources without a fixed limit

A program keeps a table of what it has open: files, folders and processes.
The table grows when it is full, so the only limit is memory and what the
operating system allows. The table has grown this way since 2026-12-02;
before that it had 64 entries and the 65th open failed with error 7.

## How it works

- The first 64 entries are part of the program's own data. Opening up to 64
  resources allocates nothing extra.
- When every entry is taken, the runtime allocates a block of 64 more and
  links it after the last block. The program holds the pointer to the first
  extra block (the last cell of `%ube.program`).
- A block is linked with one atomic compare-and-exchange, so two threads that
  grow the table at the same time each add a block and neither is lost.
- A block stays until the program ends. Entries in it are reused after a
  close, like the first 64.
- When the program is disposed, the extra blocks are released. A program that
  still has something open is not disposed.
- If the block cannot be allocated, the open fails with failure
  `AllocationFailed` (8), error 7.

## Where it is built

| Place | What |
|---|---|
| `bootstrap/src/SourceEmitter.bas`, `EmitMemoryRuntime` | `ube.resource.more` and `ube.resource.slot`, which finds an entry by index and gives null past the last block |
| `bootstrap/src/NativeFileRuntime.bas`, `FileTargetsAndRegistryIR` and `FileAcquisitionIR` | `ube.resource.grow`, `ube.resource.release`, and the three loops over the table, which end at the last block |
| `bootstrap/src/SourceEmitter.bas` and `compiler/llvm/templates.json` (`ContextType`, `ContextPrefix`) | The cell of `%ube.program` that points to the first extra block, and the release at disposal |
| `compiler/src/NativeContext.bas` | The size of the context, which includes that cell |

`compiler/llvm/windows-runtime.ll` is generated from the first two.

## Not checked

- Two threads growing the table at the same time. No test races it.
- A failed allocation of an extra block. No test forces it. The path is the
  one the 65th open took while the table had a fixed size, and
  `bootstrap/tests/file-io/check.ps1` checked it then.
- Folders and processes past 64. They use the same table; the gate opens
  files only.

## Limits to know

Finding an entry past the first 64 walks the blocks, so a program with many
thousands of resources open at once pays for the walk on every file
operation. Nothing in the repository opens that many.

## Test

```powershell
powershell -NoProfile -File runtime/tests/open-resources/check.ps1 -CompilerExe <UBE.exe>
```

It builds one program, unoptimized and optimized, that opens one file 600
times at once, reads through tokens in the first 64 entries and in later
blocks, closes one past the first 64 and checks that its token is refused and
its place reused, closes all 600, opens 600 again and closes them. The
program returns 42, or the number of its first failing check.

`bootstrap/tests/file-io/check.ps1` (the `CheckRegistryCapacity` case) opens
65 files in a program built by the seed and requires that no allocation is
left after the program is disposed, which covers the release of the block.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `runtime/tests/open-resources/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 4 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them `bootstrap/tests/file-io/check.ps1` | 130 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
