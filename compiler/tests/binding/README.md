# Gate: binding (VB6 build)

Target-Design 6.11 and 9.3. P7, Bind, makes each procedure body's bound tree: every name
points to its symbol, every value has a type, every implicit conversion is a `Convert` node
with its rule, every operator names its rule, `a(1)` is resolved to an element or a call,
and the statements keep their own kinds. It reports what VB6 refuses there, for every case
of the recorded probe
[`../../vb6-measurements/probes/binding`](../../vb6-measurements/probes/binding).

Each case is built by the seed with `/dump:bound`. Where VB6 refused the case, the seed's
first diagnostic must stand in the same file and line, with the code that stands for VB6's
message (codes, never words; 6.20). Where VB6 built it, the seed must report nothing, and
each value passed to `Show` in `Main` must have a type of the VarType VB6's program showed (a
`Variant` holds any); a constant must also have VB6's bytes. A case listed in a
`ube-differences.txt` beside the probe would be held to UBE's stated answer instead; there is
none.

Run: `powershell -File compiler\tests\binding\check.ps1` on the VB6 machine (it builds the
seed with VB6). The probe is recorded with
`powershell -File compiler\vb6-measurements\probes\binding\record.ps1`, also on the VB6
machine; it writes `vb6-build.txt`.

## What VB6 does (probe binding, 148 cases)

- **Names.** A name not declared anywhere is "Variable not defined", or "Sub or Function not
  defined" when it is called. A local is visible only after its `Dim`; a local of another
  procedure, a `Private` procedure of another module and a `Private` member reached through
  the module's name are not. A local or a parameter hides a module's name; the module's own
  procedure beats a public one of another module. `Module.Name`, `Enum.Member` and a
  record's fields resolve; a missing member is "Method or data member not found", a
  qualifier on a number "Invalid qualifier".
- **Calls.** A missing argument is "Argument not optional"; one too many "Wrong number of
  arguments or invalid property assignment"; an unknown named argument "Named argument not
  found", one named twice "Named argument already specified", a named one for a
  `ParamArray` "Argument in ParamArray may not be named". An `Optional` argument may be
  left out before a named one. A `Sub` used as a value is "Expected Function or variable";
  a variable after `Call` "Expected Sub, Function, or Property". A `Function` may stand as a
  statement.
- **ByRef.** A variable of another type is "ByRef argument type mismatch", also a field of
  a record and a record of another `Type`. A value in brackets, an expression or a constant
  is passed as a copy, without error; a `Variant` parameter takes any. A record variable in
  brackets is "Variable required - can't assign to this expression"; a record a function
  returns is passed as a copy.
- **Assignment.** To a constant or an enum member: "Assignment to constant not permitted";
  to a function outside it: "Function call on left-hand side of assignment must return
  Variant or Object"; to a whole fixed array: "Can't assign to array"; to a `Property Get`
  without `Let`: "Can't assign to read-only property"; reading a `Property Let` without
  `Get`: "Invalid use of property". A record and a number, or two different records, are
  "Type mismatch"; `Set` on a number or a record is "Object required".
- **Arrays.** An index on a value that is no array is "Expected array"; the wrong count of
  indexes "Wrong number of dimensions".
- **Statements.** An undefined label is "Label not defined", also one of another procedure
  and after `GoSub`, `On GoTo`, `On Error GoTo` and `Resume`. A `For` counter already in use
  by an outer `For` is "For control variable already in use"; a record or `String` counter
  "Type mismatch"; a field or an array element may be a counter; `Next` with another name
  "Invalid Next control variable reference". Each `Exit` outside its block has its own
  message. A record as a condition or as the value of `Select Case` is "Type mismatch"; a
  `String` condition builds (its conversion fails when it runs). `With` on a `Long` is "With
  object must be user-defined type, Object, or Variant"; `.X` outside a `With` "Invalid or
  unqualified reference"; `Me` in a module "Invalid use of Me keyword".
- **Kinds of expressions** (k- cases): `Byte` with a literal is `Integer`; `Single` with
  `Long`, `Currency / Integer`, `Date - Date` and `String + Integer` are `Double`; the minus
  sign on a `Byte` or a `Boolean` and `Boolean + Boolean` are `Integer`; `Mod` and `\` on
  floating-point values are `Long`; `Long ^` is `Double`; an untyped `Const 5` is `Integer`.
- **Run-time, not build-time:** `Return` without `GoSub`, a `String` given to a `Long`, an
  index beyond the bounds, `Integer` overflow into a `Variant`. VB6 builds these; the seed
  does too.

## Where UBE differs

Nothing in this probe. Not built yet in P7, and reported as such ("not built yet", with the
count and the first in the build's refusal), never as an error: objects and classes (`New`,
`TypeOf`, `Set`, default members, `!`, `Me` in a class, `RaiseEvent`, `CallNew`), `AddressOf`,
operators and conversions of native types, and every name of VB6's library that the UBE
library does not have yet (`Len`, `Mid$`, `Hex$` and the rest; the list is
`compiler/src/Vb6LibraryNames.bas`).

## Decisions (2026-12-08)

- **A name of VB6's library is "not built yet", not an error,** until the library has it
  (S3, S4). Otherwise the seed could not run its own source through P7 before then (the S2
  exit, Target-Design 11.3). So that this stopgap cannot stay behind: every build that
  meets such a name says so in its refusal, with the count and the first; this gate fails
  when a name in the list is already declared publicly by the library (a procedure, a
  `Const`, a `Declare`, a public variable, a member of a public `Enum`), so the list only
  shrinks; and the exit of S8 deletes the list and its path in the binder
  (`../../Roadmap.md`). The owner, 2026-12-08, on the risk of it being "buried in the code
  and forgot to cleaned up": "You decide."
- **At the head of a call statement a `.` with a space before it starts the arguments**,
  as a `(` does: `Show .X` in a `With` (P4, ParseExpressions); the probe's `b-with-record`
  needs it.

## Evidence

2026-12-08, on the VB6 machine (`UBE Build W11`), the working tree copied in:
`powershell -File compiler\tests\binding\check.ps1` gave 148 of 148 checks passed, "Cases
that differ: 0", in 25 s. With the check of the list of VB6's library names added (264
names listed, none declared by the library), the same day: 149 of 149. That check was also
run alone against a copy of the library that declares `Hex$` and a public `Enum` with
`vbBinaryCompare`; it failed and named both. The other gates the change reaches passed in the same run; the
commands, the counts and the time of P7 on the compiler's own source are in
[`../../Progress.md`](../../Progress.md) ("P7a verification").
