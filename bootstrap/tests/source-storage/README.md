# Source storage gate

This gate tests that files as large as a source file can be read, written and
held in `Byte` arrays by programs the seed builds.

## Running it

Run from the repository root:

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/source-storage/check.ps1 -BootstrapExe "path/to/UBE-Bootstrap.exe"
```

Without `-BootstrapExe` the script builds the VB6 bootstrap. The gate uses the
installed Clang and lld, runs each child process hidden with a time limit,
checks that the programs are AMD64 PE files, and keeps its evidence in the
temporary folder `ube source storage <guid>`.

## What it checks

There are 16 checks, run at O0 and O2. The production source and its
allocation and copy code are used unchanged. Only named target wrappers are
replaced by test observers.

- Files of 4,097, 65,536, 65,537 and 1,048,576 bytes with a known pattern are
  read and written back through the ordinary `FileBytes` procedures. The
  output is compared by SHA-256 computed outside the program. The number of
  native calls and of confirmed bytes is checked.
- Real short reads and writes, capped at 32,767 bytes, show that a transfer
  continues across chunks.
- A direct request for 65,537 bytes is rejected before any transfer by the
  operating system. A complete request for 65,536 bytes leaves a guard value
  after the data untouched. A copy of a large array stays independent when the
  original is changed.
- A file of 1,048,577 bytes is rejected before any of its content is read and
  before the earlier bytes are replaced, also when the caller asks for a
  larger maximum.
- Allocation failures injected into the operating-system calls leave the
  earlier record and `Byte` arrays unchanged. A retry succeeds, also for a
  `Byte` array of more than 1,048,576 elements.

Every case requires that the context is disposed successfully and that no
allocation and no file handle is left open.

Facts the gate relies on:

- The number of elements of a dynamic array is a checked `Long`. How much can
  be stored depends on the memory of the system.
- Native packing works in chunks of 65,536 bytes.
- Each open file owns a scratch buffer. Its header and its rounding to whole
  pages are counted in the allocation accounting.

Not tested here: larger files, managed fields in records and running several
threads at once.

## Recorded result

The final 16-check run passed with the rebuilt bootstrap. Evidence: `ube source storage 2d484b1d-fb3e-41ca-9eb0-e6c0cb074333` under the Windows temporary directory.
