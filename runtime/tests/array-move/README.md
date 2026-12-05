# Moving an array to another variable

These gates check the runtime operation `Array.Move`. With it one array
variable gives its elements to another without copying them, and the source
variable is left empty. Source code reaches the operation through an
`Intrinsic` procedure (`lang-doc/language-spec.md`, section 3.3), which the
text below calls `Move`.

Two terms are used below:

- An **array descriptor** is the small record that holds the bounds of an
  array and the address of its elements.
- An **inline** descriptor belongs to an array declared with a size. Its
  elements are stored in place, so they cannot be given away.

## How to run

```powershell
powershell -NoProfile -File runtime/tests/array-move/check.ps1
powershell -NoProfile -File runtime/tests/array-move/check.ps1 -Concurrent
powershell -NoProfile -File runtime/tests/array-move/source-check.ps1 -CompilerExe <path>
```

`source-check.ps1` also takes `-Clang <path>`; the default is
`C:\Program Files\LLVM\bin\clang.exe`. Run `source-check.ps1` with the seed and
with the UBE-written compiler. A test of the runtime alone does not show that
the operation works from source code.

All three build and run unoptimized (O0) and optimized (O2).

## What each script checks

### `check.ps1`

It links the production runtime to a small native test program. The assertions
cover:

- the identity of the descriptors;
- negative bounds;
- `Err` keeps its value;
- the number of allocations does not change;
- other references to the old elements of the destination stay valid;
- moving an inline descriptor to itself;
- a move from an inline source is refused, and both descriptors are unchanged;
- a move from an owned array to an inline destination;
- an empty source;
- every allocation is released at the end.

Negative control: the test removes the refusal of an inline source. The
program must then exit with 1.

### `check.ps1 -Concurrent`

Two real worker threads each make 20,000 moves. At the same time the main
thread takes 40,000 protected snapshots of the descriptors. The test checks:

- each snapshot holds bounds, elements and owner that belong together;
- other references to old elements stay valid;
- each worker keeps its own `Err`;
- every allocation is released at the end.

Negative control: with a changed expected value the test must fail, after the
workers have been stopped safely.

### `source-check.ps1`

It builds and runs the ordinary UBE program `Probe.bas`. It checks:

- the `Intrinsic` procedure is bound to the operation by its identity
  (`Array.Move`);
- values and bounds;
- the source is empty after the move;
- an inline source is refused;
- a destination declared with a size gets the new elements;
- `Err` keeps its value.

It also checks the limit of call depth. The program reaches a source depth of
256 and completes a `Move` there. An ordinary call at that depth is refused
with error 28. The handler then completes a `Move` in the other direction.

Negative controls: with a changed expected value the program must exit with 5.
With one level of recursion less, the check of the depth limit must fail.

## What these gates do not cover

They check the rules for giving the elements of an array to another variable.
Managed text and precise collection have their own gates.

## Record

- Native, with the expanded precise-root context:
  `2ffd8fe8-5fb8-42e6-b606-8bdef82710de`, all four runs passed (225602-byte runtime).
- Concurrent native: `2c3e1384-9a4b-4cc6-8d57-ca35a039bd58`, O0/O2 and both
  changed-value controls passed.
- Source, with a newly built seed: `591810e2-e0ef-4346-9b90-25cfa5c3fa9a`,
  positive/value/depth controls at O0/O2 and three invalid-signature
  rejections passed using
  `ube native intrinsics f844bb77-293e-4c69-af9f-cdb03f67bbb6/build/UBE-Bootstrap.exe`.
- Source, with the rebuilt UBE compiler:
  `499a2363-43fb-4515-9632-20e347695bb8`, the same assertions passed using
  `ube compiler rebuild 2a484f43-e11e-4490-8436-686fe60cb92a/generation-2/UBE.exe`.
- Preparation of the two outputs in the binder: all 15 measured allocation
  failures and nine source-depth boundaries preserved both prior outputs,
  followed by recovery; `f5891242-b8b5-40c2-ae85-f7f8c2982f9d`. See the
  [binding gate](../../../bootstrap/tests/expression-binding/README.md).
