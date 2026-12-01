# Compiler text catalog

`catalog.json` holds every fixed text the compiler uses: its messages, the
arguments it passes to the LLVM tools, the file names it creates, and the
spellings of primitive roles and support names. It is the only place those
texts are written.

`../src/CompilerText.bas` is generated from the catalog. Do not edit it; edit
the catalog and regenerate.

```powershell
powershell -NoProfile -File bootstrap/tools/compiler-text.ps1 -Write
powershell -NoProfile -File bootstrap/tools/compiler-text.ps1
```

The first command writes the module. The second, without `-Write`, checks that
the module matches the catalog byte for byte.

## Why the text is not in the source

The compiler stores text as counted Byte arrays, and the bootstrap does not
accept `String`. Without the catalog, each text had to be spelled in the source
one character code per line. A `String` literal in a compiled UBE program is a
managed allocation each time it is evaluated, so using `String` here would also
link the collector into the compiler. Making literals static, so that the
compiler source can hold its text in place, is recorded in `../Roadmap.md`.

## Catalog format

The catalog is an ordered JSON array of groups. Each group has a `group` name
and a `texts` array; each text has a `name` and a `text`.

```json
{"group":"Message","texts":[
    {"name":"LoadError","text":"UBE: E_LOAD: cannot load the ordered source project"}
]}
```

- The constant for a text is the group name followed by the text name:
  `CompilerText.MessageLoadError`.
- Names start with an upper-case letter and contain only letters and digits.
- A text is 1 to 1,024 characters of printable ASCII, plus tab, carriage return
  and line feed (written `\t`, `\r`, `\n`).
- The number of a text is its position in the catalog. Compiler code uses the
  constants, never the numbers, so entries may be added, removed or reordered.

## Using a text

```vb
If Not CompilerText.TryAppend(CompilerText.MessageLoadError, Buffer, Used) Then Exit Function
If Not CompilerText.TryCopy(CompilerText.AssetPathTemplates, Path) Then Exit Function
Expected = CompilerText.Character(CompilerText.SupportNameConcat, Position)
```

| Function | Does |
|---|---|
| `Length(Id)` | Returns the byte length, or 0 for an unknown identity. |
| `Character(Id, Position)` | Returns the byte at a zero-based position, or -1 outside the text. |
| `TryAppend(Id, Buffer, Used)` | Writes the text at `Buffer(Used)` and advances `Used`. Changes nothing if it does not fit. |
| `TryCopy(Id, Value)` | Replaces `Value` with an exact-sized copy of the text. |

None of these keeps shared state, so they are safe from any compiler thread.
`Character` and `Length` do not allocate.

## How the text is stored

The generated module packs seven characters into each LongLong constant, with
the first character in the lowest byte. One source line per seven characters
kept the module within the bootstrap's limit of 262,144 tokens per project
when it was written; a line per character did not fit. The limit is 524,288
since 2026-12-01.
