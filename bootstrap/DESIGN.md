# Bootstrap source pipeline

This document describes how the VB6 bootstrap (the *seed*) takes a project from
its files to a syntax tree. [README.md](README.md) lists the commands and the
input limits. [SEMANTICS.md](SEMANTICS.md) describes name and type checking.
[LOWERING.md](LOWERING.md) describes code generation and the native build.

## Stages

`Main` in `src/BootstrapMain.bas` runs the stages in this order. A command runs
only the stages it needs.

| Stage | Procedure | Module | Result | First needed by |
|---|---|---|---|---|
| Load | `LoadProject` | `src/ProjectLoader.bas`, with file access in `src/HostFiles.bas` | `ProjectContext`: the project settings and the text of every source file, in project order | `--check` |
| Scan and parse | `ParseProject` | `src/SourceLexer.bas`, `src/SourceParser.bas` | `ParsedProject`: tokens and the syntax tree | `--parse` |
| Bind | `BindProject` | `src/SourceSemantics.bas` | `BoundProject`: resolved symbols and checked types | `--analyze` |
| Emit | `EmitProject` | `src/SourceEmitter.bas` and the runtime text modules | LLVM IR text | `--emit-llvm` |
| Build | `BuildNativeProject` | `src/NativeBackend.bas` | The executable | `--build` |

The scanner and parser work on the text that the loader kept. They do not open
the source files again. They do not look for more modules in the current
folder.

Output for a successful command is written only after every module has passed
every stage the command needs.

## Who owns the data

All compilation data belongs to the caller: the project, the tokens, the tree
and the bound project are local variables of `Main`. There is no global source,
token or tree state. Loading and compiling are sequential; the seed does not
compile with several threads.

## Tokens

- A token keeps its original spelling and its position in the source file.
- Offsets, columns and lengths count UTF-16 code units of the decoded VB6
  string. Offsets, lines and columns start at one.
- Source files stay UTF-8 on disk.
- Comments and line continuations do not become tokens that reach the tree.
  The tokens that remain keep their original positions.

## The syntax tree

- The project owns one array of nodes. Each node has links to its parent, its
  first child, its last child and its next sibling.
- Real nodes have indices from one. Zero means "no node".
- Module indices start at zero and follow the project order. The project root
  node has module index -1.
- Each parsed module keeps its token buffer and its root node.
- The span of a node refers to its tokens and to the original source text,
  including the whitespace between the tokens.

The tree holds syntax, not meaning:

- `Err.Raise`, `Err.Clear` and `Err.Number` are ordinary member and call syntax
  in the tree. The binding stage connects them to the error support, in the
  separate `BoundProject`.
- A parsed call does not prove that its target exists or that the arguments
  fit.
- A parsed project does not prove that a valid `Main` exists.

### Arrays and records

- A `Type` declaration becomes a `type` node with `field` children.
- A variable with an array shape has an `array-shape` child before any
  initializer.
- A fixed shape keeps its lower and upper bound expressions. When the lower
  bound is left out, the parser adds a zero. That zero has a source span of
  length zero at the opening parenthesis.
- An array parameter gives only its rank. Its shape has no bound expressions.
- Parentheses after a name stay call syntax in the tree. The binding stage
  decides whether they are a procedure call or an array index.
- A member node keeps its receiver, the expression before the dot.

Type identity and storage layout are decided in the binding stage.
[AGGREGATES.md](AGGREGATES.md) describes them.

### Intrinsic declarations

An `Intrinsic` declaration is a procedure without a body that is bound to an
operation the compiler supplies.

- It keeps its ordinary function or sub node. The node is marked `IsIntrinsic`.
- Its `UBE_Primitive` attribute becomes a child node of kind `primitive`. The
  node's text is the decoded role. Its type-name field is the attribute target.
  It keeps its source span.
- The body must be empty.
- The binding stage checks this information before any native role is given.
- The dump format below is unchanged. The `primitive` child nodes, and the
  `BindingId` fields of the bound dump, show the selected role.

## Failures

- A command reports the first lexical or syntax error and fails. It prints one
  diagnostic for each failed run. It never prints a partial tree as a success.
- The limits on input size, tokens, nodes and nesting are checked before
  memory grows or the parser recurses further. The values are in
  [README.md](README.md). The token limit of the project is passed to the
  scanner of each module before it allocates.
- When VB6 itself raises an error, the stage returns failure with a new
  diagnostic. It never takes the content of VB6's `Err` object as a sign of
  success.
- The [source-parsing gate](tests/source-parsing/README.md) tests input close
  to the limits and the refusal of input beyond them.

## Syntax dump

`--dump-ast` prints the `PROJECT` and `MODULE` lines and then one line for each
node:

```text
NODE id|kind|text|module|line|column|firstChild|nextSibling|parent|type|modifiers|offset|length
```

In the text fields these characters are replaced:

| Character | Written as |
|---|---|
| Backslash | `\\` |
| `\|` (pipe) | `\p` |
| Carriage return | `\r` |
| Line feed | `\n` |

Node numbers and links are valid only inside one dump. A test must check the
relations between nodes and the source spans, not the node numbers. The dump is
a tool for inspection and tests. It is not a stored library format and may
change.
