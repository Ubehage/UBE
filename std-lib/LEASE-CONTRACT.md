# Named leases

A *lease* is a reservation of a name, held by one owner at a time and granted
by the operating system. Processes that cooperate use leases to keep out of
each other's way. The compiler uses them so that two compilations do not write
the same output file at the same time.

```vb
Public Intrinsic Function TryAcquire(ByRef KeyUtf8() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryAcquire.UBE_Primitive = "Lease.TryAcquire"

Public Intrinsic Function TryClose(ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryClose.UBE_Primitive = "Lease.TryClose"
```

Both are in the module `LeasePrimitives`.

## Rules

- The key is 1 to 4096 bytes of strict UTF-8 with no zero byte.
- `Token` must be zero before `TryAcquire`.
- `TryAcquire` never waits. It succeeds or fails at once.
- A lease is not recursive. While a key is held, nobody can acquire it again,
  not even the same thread.
- The owner holds the key until `TryClose` succeeds or the owning process
  ends.
- A key that is already held gives `Failure` 19.
- If the operating system refuses access, or an object of another kind has
  the name, the call fails and grants nothing.
- A failed `TryClose` leaves the token valid, so the caller can try again.
- `TryAcquire` can return `False` and still leave a token: this happens when
  it found the key held and then could not close its own handle. The caller
  must close that token although the result was `False`.
- The ordinary file operations reject a lease token.

## Windows

- A lease is a named event object in the `Global\` namespace. Only its
  existence matters: the runtime never waits on it and never signals it.
- No lock file and no lock directory is left on disk.
- The default Windows object permissions apply. A name created on purpose
  beforehand, or permissions that do not fit, can cause a refusal. Leases are
  a protocol between cooperating programs, not a security boundary.
- Leases work between processes on one machine, also across Windows sessions.
  They do not work between machines that use the same network share.
- Not tested: use across sessions and by different users.

### Object name

1. The key is converted to UTF-16 and mapped to upper case with the invariant
   `LCMAP_UPPERCASE`.
2. `CompareStringOrdinal` with `ignoreCase=True` must find the original key
   and the mapped key equal.
3. Two hashes are worked out over the UTF-16 units of the mapped key:

   | Hash | Start value | Each step |
   |---|---:|---|
   | 1 | 2166136261 | `(hash * 257 + unit) mod 4294967291` |
   | 2 | 2246822519 | `(hash * 65537 + unit) mod 4294967279` |

4. The object name is `Global\UBE.Lease.` followed by each hash as eight
   upper-case hexadecimal digits.

Two different keys with the same hashes are treated as the same lease. This
refuses more than needed; it never lets two owners in.

The bootstrap uses the same algorithm. Changing it needs a plan for processes
that still use the old one.

## Keys used for output files

| Key | Protects |
|---|---|
| `ON/` + 24 hex digits of the parent directory's identity + `/` + file name | The destination name |
| `OF/` + 24 hex digits of the file's identity + `/` | An existing file or a staged file |

- The identity is the twelve bytes that `File.TryIdentity` returns: volume
  serial number, high file index, low file index, each with the lowest byte
  first.
- The leases of the name, the old file and the new file are all held until
  cleanup. A replacement therefore cannot release ownership early.
- Windows directories that distinguish case are handled with the compiler's
  rule that paths ignore case. Two destinations that differ only in case can
  be refused.
- A failed cleanup keeps its tokens, so the cleanup can be tried again.

## Records

`../bootstrap/tests/output-publication/lease-check.ps1` checks path aliases
of one physical file, hard links, targets that do not exist, independent
targets, release and new acquisition, and ownership across processes.

A program that writes the file without using this protocol is not stopped by
it.
