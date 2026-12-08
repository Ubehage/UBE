# Gate: constants (VB6 build)

Target-Design 6.5-6.7, 6.10 and 9.3. P6, Declare, gives every declaration its type and
works out every `Const`, `Enum` member and `Optional` default as VB6 does, for every case of
the recorded probe
[`../../vb6-measurements/probes/constants`](../../vb6-measurements/probes/constants),
except where `ube-differences.txt` beside the probe states UBE's answer and the reason.

Each case is built by the seed with `/dump:symbols`. Where VB6 refused the case, the seed's
first diagnostic must stand in the same file and line, with the code that stands for VB6's
message (codes, never words; 6.20). Where VB6 built it, the seed must report nothing, and
where VB6's program showed `K`, the dump's `K` must agree: a value with VB6's VarType and the
same bytes; a declaration without a value with a type of that VarType (a `Variant` holds
any); for `Show UBound(K)` the upper bound of `K`'s type.

Run: `powershell -File compiler\tests\constants\check.ps1` on the VB6 machine (it builds the
seed with VB6). The probe itself is recorded with
`powershell -File compiler\vb6-measurements\probes\constants\record.ps1`, also on the VB6
machine; it writes `vb6-build.txt`.

## What VB6 does (probe constants, 203 cases, recorded 2026-12-08)

- **Order.** A constant's value may name constants and enum members, plainly or qualified
  (`E.A`, `Two.J`). A constant of the same module declared further down is "Constant
  expression required"; a local constant declared further down is "Variable not defined".
  Two modules whose constants need each other are "Circular dependencies between modules",
  reported in the module that closes the circle. A variable or a function in a constant is
  "Constant expression required".
- **Kinds.** An untyped `Const` takes its value's kind and ignores `DefType`; `-32768` is a
  `Long` (the minus sign is an operator on 32768). `As Object` and `Nothing` are "Invalid
  data type for constant"; a `Type`'s name "Expected: type name". A type suffix together
  with `As` is "Expected: =" in a `Const` and "Expected: end of statement" in a `Dim`.
- **Enum members.** Without a value a member is the one before plus 1, from 0; after
  2147483647 it is -2147483648, without an error. A value with a fraction is rounded half to
  even.
- **Optional defaults** are converted to the parameter's type. `Optional K As Object = 1`
  builds. A record parameter may be neither `Optional` ("Invalid optional parameter type")
  nor `ByVal` ("User-defined type may not be passed ByVal").
- **Type names.** A public procedure may not take or return a private `Enum` (VB6's long
  message), but may a private `Type`. An unknown name is "User-defined type not defined", a
  module "A module is not a valid type"; `As New Long` is "Expected: identifier"; `As Any`
  outside a `Declare` "Expected: New or type name".
- **Fixed-length strings and arrays.** `String * 0` and `String * 70000` are "Invalid length
  for fixed-length string"; `String * "3"` is "Expected: identifier". A bound that is no
  constant is "Constant expression required", an upper bound below the lower "Range has no
  values"; a bound of 2.5 or "3" is rounded or converted.
- **Records.** A record that holds itself, even through an array, is "Circular dependencies
  between modules". A field of a `Type` declared further down is "Forward reference to
  user-defined type".
- **DefType** after a declaration is "Deftype statements must precede declarations".

## Where UBE differs (ube-differences.txt, 14 cases)

- Constant arithmetic is not held to the kind of its numbers (language-spec 3.10, 3.11):
  `30000 + 30000` is the `Long` 60000, `2147483647 + 1` the `LongLong` 2147483648, two
  `Byte` constants of 200 add to the `Integer` 400, and `7 \ 3000000000#` is 0.
- `String * 70000` is allowed (language-spec 4: no artificial limits).
- A record that holds itself in place is refused with UBE's own message, `UBE2010`, until
  `Link` exists (language-spec 3.1, Target-Design 6.7); through a dynamic array it is
  allowed.

## Decisions (2026-12-08)

- The keyword types (`String`, `Variant`, `Object`, arrays, `Currency`, `Date`, `Link`;
  Target-Design 2.4) are bound to the library by the keyword, never by looking up the name.
  While the library has no block for them, their size, and that of a record holding one,
  is unknown; P6 reports nothing for it, and whatever needs the size later reports it.
- The layout is the x64 C layout (7.6): a field at a multiple of its alignment, the size
  rounded up to the largest alignment; `String * n` is 2n bytes aligned to 2; `Option Size`,
  `Bits` and `Align` set a native type's layout (3.16).
- The library's type `Whole` was brought forward from its own step so that every program's
  declarations resolve (the owner, 2026-12-08: "for all future locks like this you may add
  otherwise later features when you need them"); its operations stay in that step.

## Verification

**P6**, on the VB6 machine `UBE Build W11` (Windows 11 Pro 24H2, VB6 6.0 SP6), 2026-12-08:
the working tree on `15992c0` written to a tree object through a temporary index, `git
archive` of it unpacked in the guest, then `powershell -File compiler\tests\run-gates.ps1
-Output C:\Users\Ubehage\gates4` (every gate, because `gate-support.ps1` changed): all
fourteen PASS. This gate **203 of 203 cases** (189 as VB6, 14 stated differences);
pass-dumps 11 of 11 (the case **symbols** with P6's types, layouts and values, and the new
case **layout**); diagnostics 49 of 49 (`UBE3004`, `UBE3005`); internal-errors 100 of 100
(the phase `declare`); chain 58 of 58; command-line 94 of 94; constant-folding 17 of 17;
declarations 2 of 2; project-lists-agree 70 of 70; scanner-and-if 2 of 2; seed-builds 155
of 155; whole-agrees 36 of 36; operator-rules 128 of 128; soft-float 42 of 42.

Found on the way and fixed: every program failed on the library's `Whole`, which the
library did not declare yet, and the compiler's own source on the UBE host's
`RegionalText` and `ToolRun`; those three types were brought forward (the owner's rule
above), into `std-lib\src\portable\Whole.bas` and `compiler\host\`. A `Convert` got no
type. The gate's own reading of a `Date` value lost its bits.

**The seed on its own source** (`UBE-Bootstrap.exe compiler\Compiler.UBE`, 33 files and the
library's 3, no diagnostics, stopping at the passes not built yet): 390 to 407 ms for
P0-P6 after a first run of 667 ms. The seed of `15992c0` on the same files, built and run in
the same session (P0-P5): 340 to 356 ms. P6 costs about 50 ms for about 4,100 symbols, in
line with P5's 36 ms. `/dump:symbols` of the compiler gives 4,107 lines, of the library
1,186, both without a diagnostic.
