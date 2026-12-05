# Semantic storage gate

This gate tests `PrimitiveRoles` and `AggregateLayout` of the UBE-written
compiler, built by the seed. The interface, the role table, the layout rules
and the diagnostic numbers are in
[`../../SEMANTIC-STORAGE.md`](../../SEMANTIC-STORAGE.md).

## Running it

Run `rtk proxy powershell -NoProfile -File bootstrap/tests/semantic-storage/check.ps1 -BootstrapExe <executable>`.

`<executable>` is a seed built by VB6; the script builds one itself when it is
left out. The seed builds the real `PrimitiveRoles` and `AggregateLayout` with
the scanner, parser, declaration binder, expression binder and UBECore they
need. The test projects are read from files when the test program runs. The
O0 and O2 programs are built from the same emitted library. Child processes
run hidden with time limits. The temporary folder
`ube semantic storage <guid>` keeps the sources, IR, programs, logs and
numbered assertions.

## What it checks

Roles:

- the exact signature and role number of every role in the script's list;
- wrong result types, wrong passing modes, wrong types and a wrong number of
  parameters;
- a missing attribute and two attributes; an attribute written for another
  procedure;
- unknown roles and role texts with extra spaces;
- procedures with familiar names and no attribute, which must get no role;
- role text and attribute name in other letter case, which must be accepted;
- the same element type for the two arrays of `Array.TryCopy`;
- `Intrinsic Main` in an executable and in a library;
- an `Intrinsic` with statements in its body, which the parser rejects;
- attribute data moved to a place where it does not belong, which is rejected
  with code 9, reason 1. Only the node of a procedure declaration may hold a
  role.

Layout:

- field sizes and offsets of records inside records, sizes of fixed and
  dynamic arrays, borrowed array parameters, the size of a `ByRef` record,
  indexed scalars and records, and fields chosen from an indexed record;
- records with `String` fields inside records, element facts of fixed and
  dynamic arrays, the exact offsets of managed cells, number cells that are
  not managed, and invalid reference indexes;
- the limits exactly: 128 cells in a record, 64 levels of records, 65,536
  cells of module storage (also as a sum over two modules), and arrays of one
  element at the lowest and highest 64-bit bounds;
- `Type` declarations that contain themselves and are never used, sizes over
  the limits and damaged shape data: each must fail, keep the earlier output
  and publish a count of 0;
- an array parameter whose shape node says "no bounds" but still has bound
  nodes, which both checks must reject. The test swaps whole shape subtrees
  and keeps the tree links valid;
- that every fact of `TryLayoutPrepared` equals the fact of `TryLayout`, and
  that damaged expression counts, declaration nodes, type links and lookup
  domains are rejected without replacing the earlier output, followed by a
  successful run;
- diagnostics in the second module with the byte and UTF-16 position inside
  that module.

Real compiler and library sources must pass both checks, and a second request
must give the same facts. As a control, a `File.TryRead` attribute in a real
file is changed to `File.TryWrite`; the unchanged role assertion must then
fail. The production modules compiled alone at O0 and O2 must not refer to the
stack-page helper of the test driver.

## Recorded results

- The managed layout update passed **78 cases and 25,365 assertions at O0/O2**,
  both production stack checks and the changed-role control. Evidence:
  `ube semantic storage 1f33e690-f99a-4df2-8b63-6171164fbdee`, using the seed from
  `ube native intrinsics bafe0549-2503-4339-8ff6-a8aa704cd21d/build`.
- The prepared-layout integration passed the same 78 cases and 25,365 external
  assertions at O0/O2, with additional native checks comparing every prepared
  fact to standalone layout. Evidence: `ube semantic storage
  76ff2298-69fb-4701-b970-538d1fdd0a35`.

## The removed allocation companion

`allocation-check.ps1` and its probes `PrimitiveAllocationProbe.bas` and
`LayoutAllocationProbe.bas` were removed from the repository after the runs
below. It was run twice, with

`rtk proxy powershell -NoProfile -File bootstrap/tests/semantic-storage/allocation-check.ps1 -Pass Primitive -BootstrapExe <executable>`

and the same command with `-Pass Layout`.

It measured the complete allocation sequence on a 303-symbol fixture, then
failed every observed allocation and its retry. Each failure had to preserve
all old output fields, publish zero count and release temporary owners. A
subsequent successful attempt had to preserve sticky Err; final disposal had
to leave zero live blocks. Native depth probes covered 0, 192, 224, 240, 248,
252, 254, 255 and 256.

- Primitive: 10 observed sites, 38 fault/depth checks and two baseline
  measurements passed; `ube semantic allocation ba1b2e59-ee73-4bf9-914b-51bc4b325ddb`.
- Layout: the layout allocation companion passed
  all 29 observed allocation sites and retries, depth boundaries and owner cleanup
  (76 fault/depth checks): `ube semantic allocation
  0ab4a40b-5637-4fea-95dc-6c3c48e010cb`.

The primitive fixture ran `PrimitiveRoles` and what it needs. `AggregateLayout`
was compiled into that test library too, but that fixture did not call it.
