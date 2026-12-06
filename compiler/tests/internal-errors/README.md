# Gate: internal errors (VB6 build)

Target-Design 5.8 and 9.3. A run-time error inside the compiler must end
with:

- the message "internal compiler error", the error's number and
  description, and the phase;
- exit code 3;
- no output written.

It must never end with a VB6 message box or a crash.

The gate builds a *test build* of the seed:
`VB6.EXE /make ... /d TestBuild=1`, into a temporary folder. That build
accepts:

- `/testfault:<phase>`: raises error 5 at the start of the phase;
- `/testfault:<phase>:outofmemory`: asks VB6 for a 40 GB array, which a
  32-bit process can never hold. This is a real VB6 error 7, and it must be
  reported as "the compiler ran out of memory". Provoking it costs nothing,
  because the allocation fails at once.
- `/testfault:<phase>:outofstack`: calls a procedure that calls itself without
  end, a real VB6 error 28, which must be reported as "the compiler ran out of
  stack". This case has not run yet: whether the VB6-built seed turns the stack
  overflow into a catchable error 28 is measured by its first run.

`<phase>` is `optioncheck`, `rootsearch` or `llvmsearch`.

The check "nothing was written" cannot fail today: no code path of the compiler
writes output yet. It becomes a real check when the passes write files.

The gate also checks:

- a fault in the bootstrap chain ends the same way, and neither a compiler
  nor a generation is written;
- the production seed refuses `/testfault` as an unknown option.

The UBE build of this gate comes with S5.

Run: `powershell -File compiler\tests\internal-errors\check.ps1`
