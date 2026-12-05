# Class fields, methods and Me

These gates check ordinary fields, `Sub` and `Function` methods and `Me` in a
class module. The record of the feature as a whole is
[`../../CLASS-MEMBERS.md`](../../CLASS-MEMBERS.md). The language rules are in
`lang-doc/` ([language-spec.md](../../../lang-doc/language-spec.md) sections
6, 7, 9 and 12, and the
[managed-memory contract](../../../lang-doc/managed-memory.md));
`lang-doc/UBE-language.md` wins where they disagree. The fixtures add no
language rule and no lifetime rule.

The gates in [`../object-monitors`](../object-monitors/README.md) cover the
identity of an empty class, locks and roots. The gates here add what those do
not cover: tracing of class fields by the collector, calls of instance
methods, keeping the receiver alive, and `Me`.

## What the feature must do

The gates were written against these requirements:

- Each instance has its own fields. Two references to one instance share
  identity and updates. Choosing a member, visibility, name lookup and the
  check of a call against the member's declaration follow the rules that hold
  for every declaration.
- `Me` is the instance of the current call, also in recursion and in calls on
  another instance. `Me` cannot be assigned and cannot be passed directly to a
  `ByRef` parameter that could change it. `Me` is refused in a standard
  module, in a declaration and in an initial value. `(Me)` in brackets follows
  the rule for a temporary.
- A live receiver, a returned reference, a managed field and a temporary made
  by reading a field all survive a collection and a call. A write to a managed
  field uses the collector's write barrier and the exact layout of the class.
  A cycle of objects can be collected once nothing outside refers to it. An
  object's identity is never used as a raw address.
- Reading a member of `Nothing`, a failed argument and a failed method fail in
  a controlled way. A failed value is never stored. A call that succeeds
  leaves an older error in `Err` as it was. The order in which the receiver is
  worked out, the effects already completed and the clean-up follow the rules
  for every expression and error. A resource the program opened itself stays
  the program's to close.
- A field starts with its neutral value. A construction that fails part of the
  way is cleaned up. A member form that is not built yet, such as
  `Class_Initialize`, is reported; it is never silently ignored.

## Run

```powershell
powershell -NoProfile -File compiler/tests/class-members/check.ps1 -CompilerExe <UBE.exe>
```

| Parameter | Meaning |
|---|---|
| `-CompilerExe` | The compiler to test. Required. |
| `-Clang` | Path of `clang.exe`. Default `C:\Program Files\LLVM\bin\clang.exe`. |
| `-Suite` | `All` (default), `Execution`, `GC`, `Allocation` or `Diagnostics`: all groups or one of them. |

The script prints its evidence folder (`%TEMP%\ube class members <id>`) and
writes `report.json` there. O0 and O2 below mean a build without and with
optimization.

`binding-check.ps1 -CompilerExe <UBE.exe>` is a second gate in this folder. It
builds the compiler's own front end with `binding-probe.bas` and checks 19
small class sources for the receiver, visibility and refusal facts the binder
records. This file holds no recorded run of it; `../../CLASS-MEMBERS.md` does.

## What `check.ps1` checks

### Execution (6 runs)

`execution-main.bas` is built and run at O0 and O2 in three forms: unchanged
(must return 0), with one expected value changed (must return 1), and with a
helper failure that escapes (must return 99). The entry procedure has an error
handler and each test stores its result in a `Boolean` first, so that a failed
test call cannot skip an assertion without being seen.

The program checks:

- Two instances have separate fields. Two references to one instance share
  identity and updates.
- A `Type` value with a fixed size is copied, and updated through `ByRef`.
- Managed values (strings and object references) in fields.
- `Me`, written and implied, is the instance of the current call. Recursion and
  calls on another instance keep the right receiver. `(Me)` in brackets passed
  `ByRef` is a temporary, as any bracketed value is.
- The variable that names the receiver is assigned again during a call, and a
  field is passed `ByRef`.
- The receiver is captured before a later argument replaces the variable that
  named it and a collection runs.
- A method call on `Nothing` fails in a controlled way, and its arguments are
  not worked out.
- A receiver that fails stops the statement before the right-hand side has any
  effect.
- A failed value is never stored: after a failed right-hand side the field
  still holds 52 and `Err` holds 17.
- A new failure is recorded in `Err`. A call that succeeds leaves an older
  error in `Err` as it was.
- `Byte`, `Integer`, `LongLong`, `Boolean`, `Single` and `Double` fields start
  with their neutral value, are separate for each instance, and give back
  exactly what was stored (255, -32768, the largest `LongLong`, `True`, 1.5 and
  -2.25).

### GC (4 runs)

`gc-main.bas` is compiled to LLVM text. `gc-observer.ll` is added around the
real object allocation; it only watches. It does not replace the collection
and does not invent identities. Five object identities are captured and stored
as plain integers that are not roots. An object's identity is never used as a
raw address.

Seven observations read the identity list of the real collector:

- A cycle reached through a field of an embedded `Type` survives while it is
  rooted. Afterwards both objects are gone.
- An integer field equal to the identity of another object does not keep that
  object alive.
- A field passed `ByRef` keeps its owner alive across a collection after the
  variable that named the owner is cleared. The owner is released on return.

The source also checks the contents of an embedded `String` and the links
between objects, with the managed fields at the offsets that the scalar fields
before them give. The gate runs at O0 and O2. At each level a control changes
the expected number of observations (7 to 8) and must return 99.

### Allocation (4 runs)

`allocation-main.bas` and `allocation-observer.ll` keep the real object
constructor, managed allocator, retry and collector. The observer makes
allocation fail only during the second and third `New`, after the normal
start-up of the support code. In each of these two windows every allocation
for the target returns null, and at least two attempts per construction must
happen.

The observer requires: a payload that is not empty, a construction result of
false, a fresh `Err` 7, an unchanged output slot, and an unchanged chain of
construction candidates.

The source requires: the old identity and its value 37 survive, both when the
failed statement is simply skipped and when a handler in the caller takes it.
A later `New` makes a different object with neutral fields. A real collection
keeps both live objects, and reclaims both after the source clears its
references. The observed raw identities are never registered as roots.

The control turns round what the observer reports about the old object in the
collector's list. The source must then refuse the result and exit with exactly
4; it must not pass. Every run requires empty standard output and standard
error and an exit status that is present.

### Diagnostics (13 cases)

Each case must stop the build with the expected category at the expected file
and line, write nothing to standard output, and leave an earlier output file
unchanged.

| Case | Refused |
|---|---|
| `private` | A `Private` member read from another module |
| `member-leak` | A method called without an object from another module |
| `static-instance` | `Gate.ReadValue()`: a member reached through the class name |
| `module-me` | `Me` in a standard module |
| `callnew-instance` | `CallNew` of an instance method |
| `write-me` | `Set Me = Nothing` |
| `byref-me` | `Me` passed directly to a `ByRef` parameter |
| `array-field` | An array as a field |
| `field-initializer` | `Public Value As Long = 1` |
| `initialize-hook`, `terminate-hook` | `Class_Initialize` and `Class_Terminate`, which are not built yet |
| `async-field-alias` | A field passed `ByRef` to `CallNew`; reason 8/55 at the place of the field |
| `forwarded-async-field-alias` | The same through a procedure that passes its `ByRef` parameter on to `CallNew`; reason 8/55 |

The gate does not test use from another package.

The recorded runs below had a fourteenth case: a `Property` in a class had to
be refused. It was taken out when `Property` procedures were added (commit
`3bac781`); see [`../property`](../property/README.md). `All` therefore has
27 checks today and had 28 when it was recorded.

## Record

All runs used
`rtk proxy powershell -NoProfile -File compiler/tests/class-members/check.ps1 -CompilerExe <candidate>`,
with `-Suite` where the table names one. The compiler was the second
self-build
`%TEMP%\ube compiler rebuild 97b47838-ae5e-43b6-94dd-45ef39c127d2\generation-2\UBE.exe`,
SHA256 `5510298EAFD95492DD619683B3B562A07408F5764894EDCE0D86D10646B3DA98`.

| Run | Result | Evidence |
|---|---|---|
| Complete gate before the allocation group existed | Passed all 24 checks (six execution, four collector and fourteen diagnostic checks) | `%TEMP%\ube class members bee8058c-6dd6-4f7d-8fd4-2d02e7c2948e` |
| The same after the scalar field checks were added | Passed all 24 checks | `%TEMP%\ube class members e6de1dc4-f834-4bb4-9e09-3a60f5a86310` |
| `-Suite Execution`, after the check that a failed right-hand side keeps the field (52) and `Err` (17) was added | Passed all six runs | `%TEMP%\ube class members fef0316a-d721-4bc7-a6a4-8be993413c27` |
| `-Suite Allocation` | Passed four O0/O2 checks | `%TEMP%\ube class members d49ee4ee-8bac-43b0-9f03-21ea42f1d620` |
| `-Suite All` | Passed all 28 cases | `%TEMP%\ube class members 2896db41-3e1b-4936-a723-d067879c06b5` |

### The removed baseline gate

`baseline-check.ps1` recorded what the compiler refused before class members
existed. It was removed on 2026-12-05, because it expected class fields and
methods to be refused and the compiler now accepts them. Its result:

The 5c66c361 second self-build compiler (SHA256
`3BB5B9E82A39BBEC607F5ED07926FF3B8E30A3B54EA03CD129FAD8E52D492116`) passed four
baseline cases. An empty class emitted LLVM. A numeric field, an ordinary
method, and a method returning `Me` were each refused at `Gate.cls:4:1`, with
`E_LOAD` operation/code/reason `8/3/42`, exit 1, empty standard output,
unchanged output bytes, and no publication stage left behind. Evidence:
`%TEMP%\ube class member baseline f64d17a1-e84c-4046-8a6d-c28a9be3535c`.
These cases only compiled; nothing was run. The `Me` case was refused at its
method header, so it did not test `Me` by itself.
