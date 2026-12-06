# bootstrap\bin

The bootstrap writes everything it makes into this folder. Only this README is
checked in; it exists so that the folder does, because VB6 cannot build into
a folder that is missing.

| File | What it is |
|---|---|
| `UBE-Bootstrap.exe` | the seed: the compiler built by VB6 from `..\UBE-Bootstrap.vbp` (32-bit) |
| `generation-1\UBE.exe` | the compiler built by the seed (with `UBE.pdb`) |
| `generation-2\UBE.exe` | the compiler built by generation 1 (with `UBE.pdb`) |
| `generation-3\UBE.exe` | the compiler built by generation 2 (with `UBE.pdb`) |
| `UBE.exe` | a copy of generation 2: the compiler to use (with `UBE.pdb`) |
| `bootstrap.log` | every command the last run gave, its output and its time |

To fill it:

1. Open `bootstrap\UBE-Bootstrap.vbp` in VB6 (Service Pack 6).
2. Choose **File > Make UBE-Bootstrap.exe...** and pick this folder. (The
   dialog suggests the folder VB6 used last, not this one.) Do not save the
   project when VB6 asks.
3. Run `UBE-Bootstrap.exe` here, by double-click or from a command prompt
   with no arguments.

`UBE.exe` is written only when generations 2 and 3 are identical. A second
run replaces what the first one wrote. See `..\README.md` for more.
