# Restricted primitives of the library

A primitive is an operation the compiler supplies for an `Intrinsic`
procedure (`lang-doc/language-spec.md`, section 3.3). Eight primitives are
restricted (the scripts call them restricted roles): only the support modules
installed beside the compiler may declare them. This gate checks that a program cannot get them in another way, and that
a program can still build a `String` from bytes through the checked, public
procedures.

| Restricted primitive | Used for |
|---|---|
| `Managed.BeginCollection`, `Managed.EndCollection`, `Managed.SealCollection`, `Managed.Reclaim`, `Managed.Workspace` | The steps of the memory collector and its borrowed work area |
| `Object.MonitorTryEnter`, `Object.MonitorLeave` | Taking and releasing a lock without a typed object |
| `Text.Commit` | Storing bytes as a `String` without checking them |

## Test

```powershell
powershell -NoProfile -File compiler/tests/primitive-authority/check.ps1 -CompilerExe <UBE.exe>
```

`<UBE.exe>` must be a real compiler with its `llvm`, `support` and `library`
folders beside it. The gate prints the temporary folder that holds its
evidence. It checks five things.

1. **The public library builds and works.** Every source file of
   `std-lib/UBECore.UBE` is built together with `Publication.bas`, unoptimized
   and optimized, and the program must return 0. `Publication.bas` builds text
   from bytes with the `TextPrimitives` procedures. A text that is being built
   is called a candidate here. The program checks:
   - Bytes that are not valid UTF-8 are not published (error 13). The
     `String` that was to receive them keeps its value. The same holds when
     the number of characters given does not match the bytes.
   - A candidate that was refused can be corrected and published again.
   - Another thread cannot ask for the sizes of the candidate, read it, write
     it, publish it or abandon it: each of the five calls must return
     `False`. The program checks the error number (5) only after the first
     call, `TryCandidateInfo`.
   - A candidate that was published or abandoned cannot be used again.
   - The bytes may be written in any order, here last to first.
   - A character outside the first 65,536 and a zero byte inside the text are
     kept.
   - `Text.FromUtf8` works as before.
2. **Declaring a restricted primitive is refused.** For each of the eight, a
   module named `ManagedPrimitives` declares it with the exact signature the
   library uses, and once more under another procedure name. Both must be
   refused with a message that contains `8/85` and names `Forged.bas`, the
   file of that module. A file that was already at
   the output path must be unchanged.
3. **A copy of a support module is refused.** `ManagedPrimitives.bas`,
   `ObjectPrimitives.bas` and `TextPublication.bas`, each copied into a
   project of its own, must not build.
4. **A changed installed file is refused.** In a copy of the installation, a
   comment is added to `support/TextPublication.bas`. The build must then
   stop with an error that names `TextPublication.bas`, and a file that was
   already at the output path must be unchanged. The unchanged copy of the
   installation must build.
5. **The test itself detects a wrong value.** One expected text in
   `Publication.bas` is changed from `"A"` to `"B"`. The program must then
   return 16, the number of that check.

## What the gate does not check

- How the compiler decides which declarations get a restricted primitive is
  checked by `runtime/tests/managed-text/managed-roles-check.ps1`,
  unoptimized and optimized. That gate covers false claims that a module is
  a support module, the exact identifiers of the primitives (the scripts
  call a primitive a role), wrong signatures, and that the caller's table of
  roles is unchanged when a declaration is refused. It also changes one role
  identifier on purpose and requires the check to fail at that point.
- Neither gate makes native code safe. A program that calls native code can
  do what native code can do. What a call of native code must observe is
  unchanged.

## What a program may still use

Creating a candidate, writing and reading its bytes (only by the thread that
created it), asking for its sizes, abandoning it, reading the bytes of a
`String`, publishing with checks, ordinary arrays and `Memory.Collect`.

## Record

The recorded run of this gate is in
[`../../RECORDS.md`](../../RECORDS.md) (search for `primitive-authority`),
and the design is in [`../../TEXT-SUPPORT.md`](../../TEXT-SUPPORT.md).
