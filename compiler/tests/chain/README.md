# Gate: chain

Target-Design 5.1-5.3 and 9.3. Started without a project, the seed runs the
bootstrap chain.

**State.** The full chain is step S6 of the design: three generations, the
byte comparisons, the negative control that changes one byte, and the times.
The compiler's passes do not exist yet, so this gate checks only how the
chain fails.

Every failure must end with:

- a message on standard error naming the cause and the log;
- `bootstrap.log` written;
- exit code 2;
- no `bootstrap\bin\UBE.exe` written.

It must never end with a message box. The runs use a folder laid out like a
clone, so the repository's own `bootstrap\bin\` is not touched:

- `compiler\Compiler.UBE` is missing: the chain names it and stops before
  step 1, after printing the root and LLVM it found.
- `Compiler.UBE` is present: step 1 runs the seed as a child process under
  the time limit, and the child reports that the passes are not built. The
  chain reports step 1 failed, with the child's output. The log holds the
  command, the output, the exit code and the time. A `UBE.exe` from an
  earlier run stays as it was.
- The seed is copied where no root is above it: the root search's message
  with the hint of 5.2, and the log beside the seed. With `/root <clone>`
  the chain runs from there.
- A `UBE.exe` and `UBE.pdb` of an earlier run in `generation-1`: step 1 deletes
  them before the builder runs; when one cannot be deleted (held open), the chain
  stops before starting the builder.
- `/root` is given twice, or `/llvm` names a folder without LLVM.

The check "generation 1 is not written" cannot fail today, because no builder
writes anything yet. What it guards against, files of an earlier run passing
for a step's output, is tested by the stale-file cases above.

Publishing (generation 2 copied to `UBE.exe.partial` and `UBE.pdb.partial`, then moved
into place, so that a failed copy leaves an earlier compiler as it was) is reached only
after three generations are built. Its cases come with S6: a `UBE.exe` held open while
publishing must stay as it was, with the message saying nothing was written.

Run: `powershell -File compiler\tests\chain\check.ps1`
