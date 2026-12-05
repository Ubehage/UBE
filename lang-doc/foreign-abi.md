# Calling external libraries

A UBE program calls a procedure of an external library with `Declare`, as in
Visual Basic 6. [`language-spec.md`](language-spec.md), section 6, lists what
belongs to it: `Declare` in any module, `ByVal` at the call site, `AddressOf`,
`As Any` and `Err.LastDllError`.

UBE adds no rules of its own to `Declare`. What the compiler builds today, the
exact way each argument type is passed, the limits, and the places where it
still differs from Visual Basic 6 are recorded in
`../compiler/tests/declare/README.md`.

## Not built yet

`Err.LastDllError`, `AddressOf`, `VarPtr` and `StrPtr`.

## Offering procedures to other programs

Not part of UBE. `Export` is on the list of things that are not part of UBE
(`language-spec.md`, section 6). A UBE program cannot offer its procedures to
programs written in other languages.

## Callbacks from external code

`AddressOf` gives external code the address of a UBE procedure, so that the
external code can call it. The rules below were written before `AddressOf`
was built. No source and no test stands behind them yet.

- The external code may call on a thread that UBE did not start. For the time
  of the call that thread gets its own `Err`, and the runtime treats it as a
  UBE thread (see [`threading.md`](threading.md) and
  [`managed-memory.md`](managed-memory.md)).
- An error does not travel through the external code. A callback procedure
  that fails does not make the external caller fail in the UBE sense.
- Once the program has started to end, a new callback is refused.
- `AddressOf` gives an address only. Nothing is registered and nothing is
  removed automatically. The program must tell the external code to stop
  calling before the program ends and before the external library is
  unloaded.
