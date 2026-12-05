# Allocation accounting checks

This gate checks how the runtime counts memory and how it refuses a request
that cannot be met.

## How to run

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/allocation-accounting/check.ps1
```

The script takes no parameters.

## What it checks

The test links the runtime as it is in the repository, unoptimized (O0) and
optimized (O2). It replaces only the calls that ask the operating system for
memory. So a large request can be tested without really allocating the memory.

- A resize that keeps its elements and asks for more than 128 MiB reaches the
  operating system twice. The test makes both attempts fail. The result must
  be error 7, and the original array descriptor and its value must be
  unchanged.
- These faults are refused before the operating system is asked: overflow of
  count times element size, an invalid element size, overflow of the count of
  live bytes, and overflow of the count of live blocks.
- A small resize that keeps its elements, made afterwards, must keep the old
  value and fill the new tail with zero. After cleanup, all byte and block
  charges must be released.
- Negative control: when the expected number of allocation calls is changed
  from two to three, the test must fail at both optimization levels.

The gate does not check frame allocation for source-language code or managed
collection. Those have separate gates.

## Record

On 2026-11-25, all positive and negative controls passed against the
230,936-byte canonical runtime. Evidence:
`%TEMP%/ube allocation accounting 4271bc98-dd4d-4c03-a80b-ebd4658c3a3c`.
