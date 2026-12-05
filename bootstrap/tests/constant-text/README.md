# constant-text gate: the storage of text constants in the compiler

Run `rtk proxy powershell -NoProfile -File bootstrap/tests/constant-text/check.ps1 -CompilerExe <UBE.exe>`.

The gate compiles the `ConstantText` module of the UBE-written compiler
(`compiler/src/ConstantText.bas`) at O0 and O2. This module stores the text of
string constants as UTF-8 bytes in one growing array (the "arena"). The gate
checks:

- exact UTF-8 bytes with the case of letters kept, doubled quotes, empty
  text, an embedded zero byte, a byte-order mark and a character outside the
  Basic Multilingual Plane;
- that a malformed encoding, quote or span leaves the earlier output
  unchanged;
- repeated growth of the arena, concatenation and binary ordering;
- that a changed expected byte fails at both optimization levels.

## Recorded result

Passed 19 literal cases plus span/growth/concatenation/order checks, with both
negative controls: `ube constant text 2f9597fd-f504-4f4f-bfaa-f1b079a855cb`.
