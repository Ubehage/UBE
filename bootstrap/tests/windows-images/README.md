# windows-images gate: checking that a file is a Windows x64 executable

Run `rtk proxy powershell -NoProfile -File bootstrap/tests/windows-images/check.ps1 -BootstrapExe <bootstrap-executable>`.

## The helper

`WindowsImages.TryCheckAMD64Executable(PathUtf8, MaximumBytes, Token, Failure)`
is ordinary UBE code in the Windows part of the standard library. The
compiler uses it to check its native output. It checks:

- the DOS and PE signatures, within bounds;
- the AMD64 machine value;
- the PE32+ magic of the optional header;
- that the executable characteristic is set and the DLL characteristic is
  not.

These are the same checks the VB6 bootstrap makes on its output
(`NativeBackend.bas`). They do not show that every PE field is valid or that
the program runs.

- The caller supplies a maximum length in bytes and an empty resource token.
  A token that is not empty is rejected, and the helper takes no ownership.
- Reads use one buffer of 65,536 bytes and handle partial progress. To reach
  the PE header the helper reads the bytes before it; it needs no seek
  primitive.
- The unsigned DOS offset is decoded as a `LongLong` before the bounds check,
  so a malformed offset with the high bit set cannot wrap.
- Success closes the file.
- A failure keeps the first error. When the close fails too, the token is
  kept so that the caller can try the close again.
- `Failure` 16 means the framing of the image is invalid. Other values are
  those of `FileBytes` and `FilePrimitives`.
- Success leaves an earlier `Err` unchanged.

## What the gate checks

The gate runs 24 cases at O0 and O2:

- exact minimal framing;
- a header that lies beyond two transfer buffers;
- a real executable built with LLVM;
- the size bounds of the caller;
- wrong signatures, machine, magic and characteristics;
- truncated headers and four invalid offsets;
- short, zero and failed reads;
- a close failure with kept ownership, and an earlier image error that is
  still reported after a failed close;
- both measured allocation sites and their failed retries, and a successful
  second try.

Disposal must leave zero observed blocks and file handles. Changing the DOS
signature of the first file must fail against the unchanged expectation with
exactly exit code 1. All artifacts stay in the evidence folder the script
prints.

No run of this gate is recorded in this file.
