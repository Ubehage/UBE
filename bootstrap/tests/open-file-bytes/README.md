# open-file-bytes gate: reading from a file that is already open

## The helper

`FileBytes.TryReadOpenBytes(Token, Length, Result, Failure)` is ordinary UBE
source in `std-lib/src/portable/FileBytes.bas`. It reads exactly `Length`
bytes from the current position of the open file `Token` and then tests that
the file ends there.

- `Length` must be between zero and 1,048,576 bytes. The caller normally
  takes it from a fresh `TryOpen`, and does any check of where the file is
  first.
- The helper never opens, closes or rewinds the file and never passes
  ownership of `Token` on.
- Bytes that were read, and the test for the end of the file, move the file
  position. This also happens when a later allocation for the result fails.
  To read the whole file again the caller must open it again.
- `Result` changes only after every read, the end-of-file test and the copy
  to the output have succeeded.
- Success leaves an earlier `Err` unchanged.
- On failure the helper returns `False`, sets the file failure code and
  leaves the previous `Result` unchanged.

The private `TryReadBuffer` holds the read loop (requests of at most 65,536
bytes) and the end-of-file rule. `TryReadAllBytes` uses it too: it closes the
file before it copies its private buffer into `Result`, and it keeps its
rules for the first error and for ownership after a failed close. Sharing the
loop avoids a second allocation and copy.

## Running the gate

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/open-file-bytes/check.ps1 -BootstrapExe "<bootstrap executable>"
```

The gate runs UBE code at O0 and O2 with the observers for real I/O and
allocation. It checks nine cases: exact progress, short progress, zero
progress, a native read that fails after the scratch buffer has changed, a
file that ends too early, growth found by the end-of-file test, empty input,
a negative length and a length that is too large.

Every case checks the exact number of native read calls and bytes and of
allocation calls, that a failed destination is unchanged, that the token is
still usable after the helper, the close by the caller, and zero remaining
owners and allocations. Both allocation sites of the reader are made to fail
together with their retry; the test checks that the outputs are unchanged and
that the same context works again afterwards. A control with a changed
expected byte returns exactly exit code 99.

## Recorded result

On 2026-11-13 the gate passed using:
`C:\Users\Ubehage\AppData\Local\Temp\ube system primitives 74f4f9c9-eb02-4e20-a63e-871e3d04c435\build\UBE-Bootstrap.exe`.

Evidence directories under C:\Users\Ubehage\AppData\Local\Temp:

- open-file-bytes: `ube open file a47377a8-6df4-4d27-ab78-5f1dddea2af3`
- unchanged file-io/check.ps1: all 56 groups passed;
  `ube file io 34d64f2b-84cb-4b2b-b2d2-997c894b8ba9`
- unchanged source-storage/check.ps1: all 16 checks passed, including one-MiB
  input, chunk boundaries and quota failure;
  `ube source storage 7bac15d7-7be9-472e-be33-c14fd86a1b36`
