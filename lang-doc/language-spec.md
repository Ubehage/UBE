# UBE core language specification

> **Replaced on 2026-11-30.** The language is defined by [UBE-language.md](UBE-language.md).
> This file was written earlier and was found unreliable in the
> [specification audit](../project-docs/Specification-Audit.md). It mixes Visual Basic 6 rules with many rules that are not the owner's, and with compiler internals. Nothing in it is authoritative.
> It is kept until what is still useful in it has been moved elsewhere.

**Target version:** 1.0  
**Status:** frozen UBE 1.0 core language contract; implementation pending  
**Grammar:** [`grammar/ube.ebnf`](grammar/ube.ebnf)

This specification and the focused contracts below form the normative UBE 1.0
language definition. Current unresolved architecture choices
and recommendations are tracked in
[Architecture-Decisions.md](../project-docs/Architecture-Decisions.md).
That register contains unapproved proposals, not additional normative rules,
and does not silently alter this core contract or recover missing historical
decision records.

- [`conversion-table.md`](conversion-table.md) defines implicit conversion and
  failure behavior;
- [`error-handling.md`](error-handling.md) defines the failed-call,
  statement-continuation and cleanup rules adopted on 2026-11-10; it supersedes
  earlier neutral-result continuation wording in semantic documents;
- [`managed-memory.md`](managed-memory.md) defines managed values, collection,
  finalization, and low-memory behavior;
- [`threading.md`](threading.md) defines shared access, synchronization,
  cancellation, and shutdown; and
- [`foreign-abi.md`](foreign-abi.md) defines the generated boundary used by
  exported UBE libraries.

[`language-definition.md`](language-definition.md) is the normative
expanded semantic definition and supplies detailed lifecycle and behavioral
rules not repeated here. If wording there conflicts with this specification or
one of the focused normative contracts, this specification and the focused
contract take precedence.

## 1. Scope and compatibility

Owner clarification, 2026-11-10: for minor behavioral details not otherwise
defined, follow classic VB6 behavior unless it compromises an already defined
UBE behavior or architecture. Explicit UBE contracts and owner decisions take
precedence; this fallback does not restore incompatible VB6 runtime quirks or
override documented unsupported implementation boundaries.

UBE 1.0 accepts the core textual syntax of classic VB6: declarations, procedures,
properties, events, expressions, structured control flow, labels and legacy
file/error statements. It also recognizes the textual headers and designer
blocks found in `.bas`, `.cls`, `.frm`, and `.ctl` files. Native UBE project,
project-group, and binary-resource formats are specified separately in
[`project-files.md`](project-files.md).

“Syntax-compatible” means that a valid classic VB6 core construct has a UBE
parse with the same token grouping. It does **not** promise bug-for-bug runtime
behavior, binary compatibility with ActiveX/COM, identical numeric overflow,
or acceptance of every undocumented IDE serialization artifact. Designer
metadata is preserved for tools but has no core-language execution semantics.
This includes nameless `BEGIN ... END` class metadata,
`BeginProperty ... EndProperty` designer groups, and contiguous member
`Attribute` lines emitted beneath procedure/property headers.
The explicit `UBE_Primitive` binding attribute on an intrinsic declaration is
compiler metadata, not designer metadata; its narrowly defined meaning is in
section 6.2. Ordinary procedure/property and imported designer attributes retain
their existing inert meaning.

New native source files begin with `UBE SOURCE 1` and their source kind, then
declare `Attribute UBE_Name`. Legacy `VERSION` and `Attribute VB_Name` headers
are compatibility input. Saving imported code as native UBE replaces its
legacy identity header. The bootstrap profile may accept bare modules only for
the documented compiler-bootstrap subset.

Built-in functions are not grammar productions. For example, `Mid$(s, 2)` is a
normal call whose callee happens to be supplied by the standard library. The
statement form `Mid$(s, 2) = value` is syntax and therefore is in the grammar.

## 2. Source and lexical rules

Source text is Unicode. Language definition 1.0 uses the character properties
of Unicode 18.0. A conforming implementation shall accept UTF-8 (with or without
BOM) and may accept legacy Windows code pages when explicitly selected. Line
endings are LF or CRLF. Unicode normalization is not performed.

Keywords and bare identifiers compare case-insensitively using Unicode simple
case folding. Original spelling is retained for diagnostics and metadata.
A bracketed identifier can contain any character except a newline or an
unescaped `]`; `]]` represents one `]`. A bare identifier may not equal a
reserved keyword. Contextual words are treated as keywords only where required
by a grammar production.

UBE 1.0 adds the hard keywords `CallNew`, `SyncLock`, `AndAlso`, `OrElse`,
`IsNot`, `Interface`, `Export`, `WithEvents`, and `Me`. The words in the native
`UBE SOURCE` header and its source-kind position are contextual to that header.
`UBE_Name` is a
reserved attribute name, not a general keyword. Bracketed identifiers remain
available when importing a legacy declaration that conflicts with a keyword.

After `.` or `!`, any reserved-word token may be consumed as a member name.
Thus familiar forms such as `Debug.Print`, `Thing.Name`, and `.Type` do not
require brackets. This contextual rule never makes the same word legal as an
unbracketed declaration name.

The scanner supplies these terminal tokens to the grammar:

| Token | Definition |
|---|---|
| `HSPACE` | One space or horizontal tab. |
| `NEWLINE` | LF or CRLF. |
| `EOF` | End of input. A scanner inserts one final `NEWLINE` if absent. |
| `LETTER` | Unicode character in category Letter. |
| `LINE_CHAR` | Any character other than CR or LF, respecting quoted strings. |
| `COMMENT_TEXT` | All characters through, but excluding, the newline. |
| `STRING_TEXT` | Zero or more non-newline characters; `""` encodes one quote. |
| `DATE_TEXT` | Nonempty non-newline text validated as a date/time literal. |
| `REAL_TEXT` | Decimal digits containing a decimal point and/or exponent. |
| `BRACKET_IDENTIFIER_TEXT` | Nonempty bracket content, with `]]` escape. |
| `KEYWORD` | Any reserved-word token when consumed as a member name after `.` or `!`. |
| `ASM_PAYLOAD_LINE` | One complete physical line, including its newline, inside an assembly block, except its standalone closing delimiter. Blank lines are included. The payload is not tokenized as UBE. |

An apostrophe begins a comment outside a string/date literal. `Rem` begins a
comment only where a statement may start and when followed by horizontal
space or a newline. A physical line continues when its last non-comment tokens
are whitespace and `_`; the continuation and following indentation disappear
before parsing. A colon separates statements except inside literals or
parentheses. The grammar's `spacing` production includes continuations so a
continued token sequence behaves as one logical line.

Integer and real suffixes are part of their literal token when adjacent. The
scanner uses longest-match tokenization. Thus `1&` is a Long integer literal
and `1&&` is a LongLong integer literal, while `1 & x` is concatenation.
`^` is always exponentiation: `2^3` and `2^-2` are arithmetic expressions.
Inside a string literal, `"&&"` contains two ordinary ampersand characters.
A leading `+` or `-` is an operator, not part
of an integer or real literal token; a sign following the exponent marker
within a real literal remains part of that literal. Unary and exponent-operand
signs follow the grouping rules in section 8. This lexical distinction does
not change the checked range rules for a directly negated integer constant.
Date literal contents are interpreted using the
invariant UBE date syntax by default; a compatibility mode may enable the VB6
locale-dependent interpretation.

Owner-confirmed on 2026-11-20: real literal suffixes are the classic `!`
(Single), `#` (Double), and `@` (Currency). A suffix alone can establish a
real literal, as in `1!` or `1#`; a decimal point or exponent is not required
in that case. The formerly listed but undefined `F`, `R`, and `D` suffixes
are not part of UBE. An unsuffixed decimal real literal has type Double.

Invariant date/time literals use a proleptic Gregorian calendar and exactly one
of these forms between their `#` delimiters:

```text
YYYY-MM-DD
HH:MM
HH:MM:SS
HH:MM:SS.fraction
YYYY-MM-DDTHH:MM[:SS[.fraction]]
YYYY-MM-DD HH:MM[:SS[.fraction]]
```

The year range is `0001` through `9999`. Hours use the 24-hour clock. A
fraction contains one through nine decimal digits. Leap seconds and time-zone
suffixes are not accepted. Locale-dependent forms such as `#10/13/2026#`
require an explicitly selected VB6 compatibility mode.

Assembly-block boundaries are recognized before UBE comment stripping,
continuation joining or conditional-directive processing. Payload lines are
opaque to those transformations; their `#`, colon, quote, apostrophe and
underscore characters retain their target-assembly meaning. Outer conditional
compilation can select or discard a whole assembly block, but apparent UBE
directives within its payload do not alter conditional nesting. Block-boundary
recognition also applies in inactive branches so payload text cannot be
mistaken for outer directives.

Conditional compilation runs after physical-line continuation and comment
recognition but before the core EBNF is parsed. It supports case-insensitive
`#Const name = constant`, nested `#If condition Then`, `#ElseIf condition Then`,
`#Else`, and `#End If`. Directives occupy complete logical lines and do not
produce declarations or statements. `#Const` names are file-local, become
visible only after their declaration, and cannot be redefined. Project-supplied
symbols are visible from the start of every file and cannot be shadowed.

Conditions use literals, conditional constants, parentheses, comparison, and
the scalar arithmetic and Boolean operators; they cannot call code, access
members, allocate, or depend on target runtime state. Only the selected branch
is sent to the core parser. An inactive branch need only remain lexically valid
enough to balance nested conditional directives; other syntax and unknown
names within it are ignored. Removed lines are replaced by blank logical lines
so source locations remain stable. The directive phrase grammar is normative
in [`grammar/conditional-compilation.ebnf`](grammar/conditional-compilation.ebnf).

`IS_IN_IDE` is a global, read-only Boolean constant supplied by the compiler to
ordinary expressions and conditional compilation. It describes the target
program's execution context: False for normal standalone execution, True when
hosted by the UBE IDE. Starting the compiler from an editor, selecting an
optimization level, or enabling debug information does not determine this value.
The selected value belongs to one compilation and must not leak to another.
Source cannot assign to or shadow the supplied constant; ordinary argument rules
still permit an explicitly grouped expression to supply a ByRef temporary.
The program must not silently retain True outside its intended IDE context.
This adds no reserved word or new expression syntax. Current implementation
admission and the guarded hosted-launch contract are recorded in
[`bootstrap-profile.md`](bootstrap-profile.md) and
[`../compiler/IDE-CONTEXT.md`](../compiler/IDE-CONTEXT.md).

## 3. Grammar conventions and disambiguation

The EBNF is normative for phrase structure. These rules settle intentional
VB-family ambiguities:

1. The scanner recognizes reserved words before `bare-identifier`.
2. At module scope, a procedure header wins over a statement interpretation.
3. At procedure scope, `name = expression` is assignment. A call without the
   `Call` keyword uses the no-parentheses argument form. With `Call`, or in an
   expression, arguments use parentheses.
4. Empty argument slots are retained (`F a,,c`) for VB6 compatibility.
5. A leading-dot expression is legal only inside a `With` body and binds to the
   innermost active `With`.
6. `End If`, `End Select`, `End With`, and procedure/type terminators are parsed
   before the standalone process-terminating `End` statement.
7. `Else` associates with the closest unmatched single-line `If`; a newline
   after `Then` selects block form.
8. Semantic validation rejects non-assignable forms accepted structurally by
   `lvalue`, nonconstant `constant-expression`s, misplaced declarations, and
   incompatible procedure terminators.
9. The core EBNF parses the selected output of conditional compilation, not
   inactive branch text.

## 4. Types

UBE retains the VB type names and adds explicit machine-sized types needed by a
64-bit compiler.

| Type | UBE core meaning |
|---|---|
| `Boolean` | Logical value; representation is not exposed. |
| `Byte` | Unsigned 8-bit integer. |
| `Integer` | Signed 16-bit integer (VB-compatible). |
| `Long` | Signed 32-bit integer (VB-compatible). |
| `LongLong` | Signed 64-bit integer. |
| `IntPtr`, `UIntPtr` | Signed/unsigned target pointer-sized integer. |
| `Single`, `Double` | Finite IEEE-754 binary32/binary64 values, including signed zero and subnormals. |
| `Currency` | Signed 64-bit fixed point with scale 10,000. |
| `Decimal` | Decimal value with a 96-bit coefficient and scale 0 through 28 in 128-bit storage. |
| `Date` | Timezone-neutral proleptic-Gregorian date/time from year 0001 through 9999, with nanosecond resolution. |
| `String` | Unicode string. `String * n` is fixed-length. |
| `Object` | Reference to any class instance. |
| `Variant` | Tagged value capable of holding any core value. |
| `Any` | Foreign-function-only untyped parameter. |

Owner-confirmed on 2026-11-28: identifiers have no type suffixes, on declarations
or uses. Variables, constants, fields, parameters, function results and property
get results declare their type with `As`; for example, `Dim Count As LongLong`.
Legacy forms such as `Count&`, `Count^` or `Text$` do not assert or select a type.
This overrides the earlier identifier-type-character compatibility rule.

Numeric literal suffixes remain distinct from identifier syntax. Integer literal
suffixes are `%` (Integer), `&` (Long), and `&&` (LongLong), including decimal,
hexadecimal and octal forms. `^` is no longer a literal suffix. UBE does not
accept the unrelated VB.NET suffixes for unsigned fixed-width types that UBE
does not define.

Owner-confirmed integer-literal rule (2026-11-01): an unsuffixed decimal integer
literal uses a statically known destination datatype where that numeric context
is available. The context applies to literals within an arithmetic expression,
not just a literal assigned directly. Thus
`Dim x As LongLong = 2147483647 + 1` uses LongLong literals and succeeds; it must
not overflow through an unnecessary intermediate Long calculation. An explicit
literal suffix remains authoritative. If an unsuffixed literal does not fit a
narrower destination context, select a wider integer type that holds it rather
than rejecting the literal merely for exceeding the destination. Thus
`Dim x As Integer = 40000 - 10000` calculates 30000 in a suitable wider type and
then converts that result to Integer. Without a destination context, an
unsuffixed integer value uses Long when it fits, otherwise LongLong; a value
outside every supported integer type's range is a compile-time error. Final
destination conversion retains the checked conversion rules. The bounded first
semantic contract enumerates the included integer contexts and independent
boundary cases; it does not settle deferred noninteger operator domains or
hexadecimal/octal bit-pattern interpretation by inheriting bootstrap behavior.

`String * n` is legal only for `String`; `n` is a nonnegative compile-time
decimal integer counting Unicode scalar values. Zero is a valid length. UBE
does not impose VB6's historical 65,535-character ceiling, but rejects a size
that the selected target cannot represent. The length is part of the type,
including for exact `ByRef` matching. Assignment truncates or right-pads with
spaces to exactly that length.

Arrays may have arbitrary rank. Bounds and indexes are `LongLong`, and lower
bounds may be negative. Omitted bounds in a declaration create a dynamic
array. `Option Base` affects only omitted lower bounds; explicit bounds always
win. Array assignment requires identical element type and rank and creates an
independent value copy with the source bounds. `ReDim Preserve` retains every
element whose complete index tuple remains in the new bounds. Failed bound,
index, or allocation operations fail and record `Err` under section 9 and
must leave an existing array unchanged. Implementations shall diagnose
overflow instead of depending on host or LLVM undefined behavior.

A Function or Property Get may return an array by writing `As ElementType()`
after its parameter list. The rank is one plus the number of commas in that
result specifier: `()` is rank one and `(,)` is rank two. Rank participates in
the declared result type. Returning and assigning
the array uses the ordinary independent array-value copy; object elements retain
their object identities as part of that copy.

A custom `Type` is a value type. It may contain a field of its own type. Such a
recursive field begins as an empty implicit edge and materializes automatically
as deeply as code reads or writes it. `New`, `Nothing`, and `Is` do not apply to
that edge. Assignment to the same declared custom type makes a deep semantic
value copy of value fields; object fields retain the same object identities.
Unrelated custom types never convert merely because their layouts match.
Two values of the same custom datatype support `=` and `<>` when every field
is equality-comparable. Comparison is recursive semantic field equality;
padding bytes and hidden recursive-storage addresses are never compared, and
comparison does not materialize an empty recursive edge. Ordering is invalid.

An `Enum` has underlying type `LongLong` unless its declaration says `As Long`.
No other underlying type is legal. Enum values otherwise participate in
assignment, conversion, comparison, arithmetic, and bitwise operations as the
underlying integer type.

An ordinary field-only `Type` contains at least one field. A field has an explicit type,
optional array shape, no initializer, and no `As New`, visibility, Static,
WithEvents, hook, or executable behavior. Fields initialize in declaration
order to their type's neutral value. Enum members are unique constants; an
explicit member value may use only constants and earlier visible Enum members,
and an omitted value is zero for the first member or the checked preceding
value plus one thereafter. Duplicate numeric Enum values are legal.

### 4.1 Opaque native values

The owner-authorized addition adopted on 2026-10-30 permits a distinct native
value type with a declared representation, using the existing `As` convention:

```vb
Type Octet As Byte
End Type
```

This form has no ordinary fields or executable members. Its payload cannot be
accessed through field syntax or aliased as its storage type. Its declared name
is nominal: neither the representation nor a different native declaration
implicitly converts to it. Neutral initialization and independent value copying
are synthesized from the representation. Same-declaration `=` and `<>` compare
representation values; ordering, arithmetic and formatting require explicitly
named ordinary procedures. Implicit text formatting and Boolean condition
conversion are rejected. It adds no operator-overloading rules, lifetime callbacks or raw
address facility.

The representation must have compiler-supported layout, neutral/copy semantics
and root information. The qualified initial representations are Byte, Integer
and Long; unsupported, managed, nested-native and recursive representations
diagnose until their additional contracts are defined and proved. This does
not imply support for representing String, Decimal, Date or Variant.

The initial native ABI is a one-component value aggregate containing the
representation. ByVal arguments/results pass that aggregate; exact-type ByRef
aliases caller storage. Byte representation has size/alignment 1/1, Integer
2/2 and Long 4/4 on the qualified initial target. No heap box or runtime
type-name dispatch implements the value. This internal ABI does not specify
foreign export representation. See section 6.2 for explicit pack/unpack binding.

## 5. Procedures, names, and modules

`ByRef` is the compatibility default when neither parameter passing modifier is
present. `ParamArray` must be the final parameter and is always an array.
`Optional` parameters require a constant default except a trailing
`ParamArray`. A function or property result is assigned through its procedure
name, as in VB6.

Required parameters precede optional parameters. After the first `Optional`,
every later ordinary parameter is also optional; one trailing `ParamArray` is
the only exception. Each optional parameter has a compile-time constant default
convertible to its declared type. An optional object-compatible reference may
default only to `Nothing`; an optional `Variant` may also default to `Empty` or
`Null`. Omitting an optional `ByRef` parameter creates a fresh writable
temporary initialized from the default, and writes to it are discarded.

`ParamArray` cannot be combined with `Optional`, `ByVal`, or `ByRef`. It is the
last parameter, has one-dimensional array syntax, and is explicitly declared
`As Variant`, for example `ParamArray Values() As Variant`. Remaining
positional arguments are copied into a fresh Variant array in source order; no
arguments produces a valid zero-element array. An array passed as one argument
is one Variant payload and is not automatically expanded.

An argument may be positional, omitted, or named with
`ParameterName := expression`. Positional arguments must precede named
arguments. Named arguments may appear in any order, bind case-insensitively,
and cannot target `ParamArray`. Unknown or duplicate names, a required omitted
parameter, and excess arguments without `ParamArray` are compile-time errors.
`()` supplies no arguments; it is not one omitted slot.

Supplied arguments are evaluated exactly once from left to right in source
order, including receiver/index expressions used to locate `ByRef` storage.
Naming changes association, not evaluation order. All argument values,
conversions, and aliases are prepared before the callee begins. This order also
applies to `RaiseEvent` and `CallNew`. CallNew prepares the ordinary ByVal
copies and ByRef aliases, keeping their storage valid, before making the worker
observable.

A direct `ByRef` actual aliases writable caller storage and must have exactly
the parameter's declared type. It cannot rely on numeric conversion, Variant
boxing/extraction, enum conversion, reference upcasting, or a different fixed
String length. Constants, results, read-only properties, hooked variables, and
arbitrary expressions are not direct `ByRef` storage. The alias lasts only for
the dynamic call and cannot escape as a first-class reference.

Owner decision, 2026-11-10: a prepared alias to an array element remains attached
to the original element storage if the array is subsequently resized, erased
or replaced, including during evaluation of later call arguments. The original
storage remains alive until the dynamic call ends; accesses through that alias
do not retarget to a replacement array. Thus writes through an old alias do not
modify a newly allocated replacement, even when the same index still exists.
An alias to the whole array continues to refer to its variable/descriptor and
observes replacement values. A prepared indexed assignment destination likewise
retains its selected storage through RHS evaluation until commit or abandonment.
Compiler-owned storage retention is released on success and failure paths;
this does not perform user-owned resource cleanup or permit references to escape.

For VB compatibility, an extra pair of parentheses around an individual
argument to a `ByRef` parameter forces value evaluation. UBE evaluates and
converts the expression once into a fresh temporary of the parameter type,
passes that temporary ByRef, and discards any callee write on return. This does
not bypass type, access, lifetime, or foreign-ABI checks.

Expression calls use parentheses. A statement with `Call` uses parentheses
when it supplies arguments; `Call Name` and `Call Name()` are both legal for a
zero-parameter target. A statement without `Call` uses the classic
unparenthesized argument form. Either statement form may invoke a Function and
discard its result; Subs cannot be used as ordinary call value expressions.
`CallNew` uses explicit `Call` target and argument syntax for either a Sub or
Function and yields the thread identifier, discarding a Function's own result.

UBE is always explicitly and statically typed. Every variable, constant,
parameter, property, and function result must declare its type with an `As`
clause. Identifier type characters are not accepted. There is no implicit
`Variant` declaration mode; code that wants a `Variant` must say so explicitly.
Use of an undeclared name is always a compile-time error.

`Option Explicit` and `Option Explicit On` may be accepted as redundant
VB-import compatibility declarations. They do not change semantics.
`Option Explicit Off` is a compile-time error in every build mode; strict
typing is not a compiler option and no compatibility mode may disable it.
The `DefBool`, `DefByte`, `DefCur`, `DefDate`, `DefDbl`, `DefInt`, `DefLng`,
`DefObj`, `DefSng`, `DefStr`, and `DefVar` families are likewise rejected with
a targeted migration diagnostic. An importer may use them only to materialize
explicit `As` clauses; the compiler never silently applies or ignores them.
Duplicate declarations after case folding are errors. `Friend` means visible
within the current compilation package; `Global` is accepted as the legacy
synonym for public module scope.

UBE 1.0 has no user-defined procedure overloading. Parameters, locals, local
constants, and Static locals share one procedure declaration region. Fields,
module variables, module constants, procedures, events, and logical properties
share their containing member region. The approved Get/Let/Set accessors are
one property rather than overloads; identical interface requirements may be
satisfied by one member. Other same-name declarations in one region are
errors regardless of signature. Type characters and brackets do not create a
different name. Labels occupy a separate procedure-local region.

Unqualified procedure-body lookup stops at the first matching level:

1. parameters, locals, local constants, and Static locals;
2. the current Function or Property Get result in assignment context;
3. members of the current module, class, form, or control;
4. accessible Public or Friend declarations from standard modules in the
   current compilation package; and
5. declarations from all direct explicit project references as one lookup
   level.

More than one match at the selected level is an ambiguity error; source-file
and reference order never break the tie. Separate modules may therefore expose
same-named public members, but an unqualified use must be unique. `Module.Member`
qualifies a standard-module member. A resolved expression's member is selected
from its static class, interface, form, control, or custom-datatype type;
`Object` and `Variant` do not enable implicit runtime-name lookup. An
interface-typed expression exposes only that interface. Leading-dot lookup
uses the innermost `With`. Bang access works only for a type with an explicitly
defined named-item/default-member facility.

An ordinary Sub or Function has one signature, so a wrong argument list is a
diagnostic against that declaration rather than a search for another
same-named procedure. Read, value-assignment, and `Set` contexts select Get,
Let, and Set accessors respectively; this is property accessor selection, not
general overloading.

At most one visibility modifier is legal. Omitted visibility follows classic
VB defaults: implemented procedures/properties are Public; Events are Public
in classes, forms, and controls; standard-module external declarations, Types,
Enums, and Interfaces are Public; module/instance `Dim` fields and module-level
Consts are Private; and a Type or Enum inside an instance module is Private.
Interface members are inherently Public and write no visibility modifier.
Lifecycle procedures and `WithEvents` handlers retain their required Private
visibility rather than inheriting the ordinary procedure default.

`Global` is the legacy synonym for Public only on a standard-module variable.
`Dim` is a declaration introducer: inside a procedure it creates an automatic
local, and at module/instance scope it creates a Private field. It cannot be
combined with a visibility word. `Friend` means package-visible and never
crosses a project reference. `Option Private Module` hides that standard
module's otherwise Public declarations from other packages and is incompatible
with `Public Export`.

`Static` on a local retains its storage between invocations. Owner clarification,
2026-11-28: in an instance member, each receiver object owns its own storage for
that declaration; recursion and all threads using that same receiver share it.
Different objects have different Static locals, and destroying/recreating an
object does not restore the former object's values. In a standard-module
procedure, the module instance owns the storage for its program lifetime.
`Static` on an
implemented Sub, Function, or property accessor gives every ordinary local in
that body the same static-local behavior; it does not make an instance member
shared, remove `Me`, or change parameters/results/temporaries into shared
storage. Every accessor of a logical property agrees on Static. Static is
invalid on lifecycle/event handlers, Intrinsic, Export, external declarations,
interfaces, events, types, enums, constants, and module-level fields.

Initialization first occurs when execution reaches the declaration. A read,
write or ByRef alias that reaches its storage before initialization has succeeded
also establishes initialization before exposing or modifying that storage.
Owner-confirmed on 2026-11-28: a
failed attempt leaves initialization retryable; a later independent use tries
again. Successful initialization occurs once for that owning storage instance.
Assigning Nothing or another value after success does not rerun the initializer.

Only one thread performs a given attempt. Other entrants join that attempt and
wait without observing its unfinished value. Each attempt has a distinct identity
and a retained completion outcome. Success publishes the complete value before
releasing waiters; that publication establishes happens-before visibility. A
failed initializer abandons its unpublished candidate and leaves destination
storage neutral. The access of each participant then fails on its own thread,
with that attempt's error recorded in that thread's Err. A failure remains failure when Err.Number is zero.
Completed external side effects are not rolled back and may be repeated by retry.
Required attempt/outcome and waiter-retention storage is reserved before starting
initializer code or admitting a waiter. On resource failure the access fails in a controlled way
without starting that initializer or publishing a partially admitted wait.

All participants in a failed attempt observe that failure; they do not retry
inside the same failed access. A subsequent independent access may start another
attempt even while an older waiter has not yet consumed its outcome. The old
outcome remains available until all its participants have consumed or cancelled
it. A later success cannot turn an old failed wait into success. No neutral or
partially initialized value is substituted for an initializer result. Default
statement skipping and enabled handlers remain the ordinary failure continuation;
a later statement accessing the still-uninitialized variable is a new use.

An attempt owner's recursive access to that same unfinished Static fails with a
controlled "initialization reentry" error instead of waiting for itself or exposing
partial state. If user code handles that failure and the initializer ultimately
returns normally, the attempt may still succeed. Runtime bookkeeping locks must
not be held while invoking initializer code. The owning object and candidate
managed values remain precisely retained throughout initialization and waiting.

Owner-confirmed cancellation rule, 2026-11-28: a stop request wakes a thread
waiting for another thread's Static initialization and that access promptly fails with a new
"initialization wait cancelled" error. It abandons only that wait,
not the other thread's initializer or its other waiters. The waiting thread's
ordinary failed-statement/handler rules apply; it is not forcibly terminated.
Cancellation racing with completion has one ordered outcome: whichever transition
claims the wait first wins. It cannot deliver both success and failure. The stop
flag remains sticky. If already set before a blocking wait is admitted, the wait
reports this cancellation failure without blocking. This exception to successful
`False` cancellation results is also recorded in threading.md.

Initialization reentry and cancelled implicit waits have distinct diagnostic error
categories. Their stable Err.Number assignments must be allocated in the complete
Err contract before these operations are admitted; lowering must not invent
temporary numeric codes. These definitions do not claim Static implementation or
qualification in the current compiler.

Declaration modifiers use the canonical order encoded by the grammar. Inline
and ForceInline are mutually exclusive and apply only to implemented Subs or
Functions. Intrinsic is a standard-module Sub or Function with no UBE body and
cannot combine with Static, Inline, ForceInline, Default, or Export. Export is
exactly `Public Export [Inline] Sub|Function` in a Library standard module; it
cannot use Static or ForceInline. Default applies only, and consistently, to
the approved indexed property of a class or interface. Repeated, misordered,
or semantically ineffective modifiers are compile-time errors.

An Event declaration is valid only in a class, form, control, or Interface.
Standard modules have no instance/subscription identity and cannot declare or
raise their own Events.

Source-kind legality is fixed as follows: standard modules may contain fields,
constants, Types, Enums, package-level Interfaces, implemented procedures,
WithEvents fields, external Declares, Intrinsics, and Exports, but not Events
or Implements. Classes, forms, and controls may contain fields, constants,
Types, Enums, implemented procedures, Events, WithEvents fields, and
Implements, but not nested Interfaces, external Declares, Intrinsics, or
Exports. Interface bodies contain signatures only. Type bodies contain fields
only. Procedure bodies contain local variables and constants but no nested
type or procedure declarations. Instance members are per-instance; UBE 1.0 has
no Shared class-member surface.

The grammar accepts module attributes because they occur in exported VB6
source. Unknown legacy attributes must be retained by tooling. Attributes
beginning `VB_` are reserved for compatibility metadata. Attributes beginning
`UBE_` are reserved by UBE; an unknown reserved UBE attribute is diagnosed.

Every module may define private, parameterless `Module_Initialize` and
`Module_Terminate` procedures. All modules, including the module containing
`Main`, initialize before `Main` executes. The normal schedule follows
deterministic project order; an initializer that needs another module that has
not begun initializing first completes that module's initialization before the
access. Circular references during initialization are allowed. An access from
another module must not read a module's value before its initialization has
completed. If modules wait for one another to complete initialization, the
program may remain waiting until stopped; the cycle itself is not a runtime
error. The compiler warns about circular initialization or termination
references it can detect without rejecting the program, and makes those
warnings available to the IDE. Warning details and analysis limits are to be
specified.
Successfully
initialized modules terminate in reverse completion order during orderly
shutdown. These hooks cannot be called directly. Initialization failure
prevents `Main` and terminates the already initialized modules in reverse
completion order.

UBE classes do not inherit implementation from other classes. An `Interface`
contains Sub, Function, Property, and Event signatures without bodies. A class
uses `Implements` and must provide every required member with a compatible
signature. Compatible object and interface assignments preserve identity.

A module, class, form, or control field declared `WithEvents` is a strong
object reference with statically bound event handlers. Its declared type must
be a class, interface, form, or control type that declares events; arrays,
locals, procedure parameters, custom datatypes, and the unspecialized `Object`
type cannot be declared `WithEvents` in UBE 1.0. One declaration names one
field.

For a field named `Source` and an event named `Changed`, an ordinary procedure
named `Source_Changed` is its handler when it is a `Private Sub` whose
parameters exactly match the event declaration. A handler is optional. A
same-named procedure with an incompatible kind or signature is a compile-time
error rather than an ignored handler.

`Set Source = value` disconnects the field's handlers from its old object and
connects them to the new object before the assignment statement completes.
`Set Source = Nothing` disconnects them. Reassignment never unloads or destroys
the old object merely because this field released it. Following classic VB,
`WithEvents` cannot combine with `As New` or a declaration initializer; source
performs an explicit `Set` at the desired initialization point.

UBE 1.0 has no local `WithEvents` declaration and no dynamic `AddHandler` or
`RemoveHandler` statement. Those facilities are reserved for a later language
version.

Property accessors of the same name in one type form one logical property.
`Property Get` reads it and declares the property result type. `Property Let`
writes a value type; `Property Set` writes an object, class, interface, form,
or control reference. A `Variant` property may provide both Let and Set because
its assignment syntax distinguishes value payloads from object payloads.

A property may be read-only (Get only) or write-only (Let and/or Set only).
Every accessor in one property group has the same visibility, `Static` status,
`Default` status, and ordered index-parameter contract. Matching index
parameters have the same names, types, passing modes, optionality, and default
values. A setter appends one required final `ByVal` value parameter; that
parameter is neither optional nor `ParamArray`. Its type is the Get result type
when a Get exists and otherwise defines the write-only property's type.

Let is legal for non-object value types and `Variant`. Set is legal for
object-compatible types and `Variant`. Supplying both Let and Set is legal only
for `Variant`. Duplicate accessors of one kind and incompatible accessor groups
are compile-time errors.

A class or interface may declare at most one `Default` property. Every accessor
in that property group carries `Default`, and the property has at least one
index parameter. A default property permits collection-style indexed shorthand
such as `Customers(5)`. It never supplies a hidden no-argument conversion or
changes reference assignment: `Set A = B` always assigns the identity denoted
by `B` and never invokes a default property.

Reading a property invokes Get. Plain assignment invokes Let; `Set` assignment
invokes Set. The assignment form must agree with the property's value/reference
contract. An unavailable direction is a compile-time error when statically
known and otherwise a controlled runtime error at a foreign/dynamic boundary.

## 6. Procedure implementation contracts

### 6.1 Program entry point

Every executable UBE project has exactly one source-level entry point named
`Main`, declared at module scope in one of these forms:

```vb
Sub Main()
End Sub

Function Main() As Long
    Main = 0
End Function
```

`Main` takes no parameters. The `Sub` form returns a successful process exit
code of zero. The `Function` form returns a signed 32-bit `Long` process exit
code. A project with no matching `Main`, more than one matching `Main`, or a
`Main` with any other signature is invalid when built as an executable. Name
matching follows the ordinary case-insensitive identifier rules.

Libraries do not declare an entry point. Constructors, forms, events, and
arbitrary procedures cannot replace `Main` as the executable entry point.

A project may designate a startup form. This is a build configuration feature,
not a second entry-point form: the compiler arranges for the selected form to
be created and loaded after dependency and module initialization but before
source-level `Main` begins. After `Main` returns, the ordinary thread/event-
source liveness rule decides whether the process idles or shuts down. Startup
forms follow the same cancellable unload, active-procedure drain, event-source
liveness, and orderly shutdown rules as other forms.

### 6.2 Inlining and compiler implementation

UBE distinguishes ordinary calls, requested optimization, mandatory source
expansion, and compiler implementation:

```vb
Public Inline Function Min(ByVal A As Long, ByVal B As Long) As Long
    If A < B Then Min = A Else Min = B
End Function

Public ForceInline Function RotateLeft(ByVal Value As LongLong, _
                                       ByVal Count As Long) As LongLong
    ' Ordinary UBE implementation.
End Function

Public Intrinsic Function StringLength(ByRef Value As String) As LongLong
End Function
```

`Inline` is an optimization request. The compiler may emit an ordinary call.
`ForceInline` is a language contract: every call must be replaced with the
function body, and compilation fails if expansion is impossible. Inlining must
preserve ordinary call semantics: arguments are evaluated once, local names
are hygienic, and `ByRef` identity is retained. Recursive `ForceInline` call
cycles are invalid.

An `Intrinsic` declaration has a header and matching `End` line but no UBE
body. It names an operation supplied by the compiler or target backend. An
intrinsic is identified by its fully qualified declaration and signature, not
by textual name alone. Missing implementations and unsupported targets are
compile-time errors. Intrinsics cannot also be `Inline` or `ForceInline`.

Primitive admission also preserves language value and lifetime invariants.
Checked low-level operations may be declared by ordinary source with their exact
documented signatures. A role requiring compiler support authority additionally
requires validated installed support provenance; a matching name, copied source,
signature, or attribute does not grant that authority. This does not introduce
an unsafe source mode or change the separate foreign-call boundary.

In particular, arbitrary bytes may be held in an unpublished text candidate,
but publishing a String must validate UTF-8 and its declared scalar count before
changing the destination. Failure preserves the destination and the candidate
for repair or abandonment. Collector lifecycle operations that rely on a
complete precise trace, and raw monitor operations that require an independently
maintained precise object root, belong to validated compiler support. Public
collection and structured `SyncLock` retain their ordinary language contracts.

The intrinsic set is part of the versioned compiler/program-support interface and must
remain small and documented. Operations expressible in UBE—including string
algorithms, conversions, collection logic, and most datatype operations—belong
in the separately compiled standard-library source. Intrinsics are reserved
for irreducible facilities such as primitive memory operations, target
instructions, allocation hooks, and LLVM-facing operations.

For an opaque native value, explicit primitive metadata supplies the two
representation operations; it never selects an operation from a type or
procedure spelling:

```vb
Intrinsic Function PackOctet(ByVal Storage As Byte) As Octet
Attribute PackOctet.UBE_Primitive = "Value.Pack"
End Function

Intrinsic Function UnpackOctet(ByVal Value As Octet) As Byte
Attribute UnpackOctet.UBE_Primitive = "Value.Unpack"
End Function
```

The attribute target must identify its enclosing declaration and its value must
be one string literal. For Pack/Unpack, the binding must be in the native type's
declaring module; native declarations and their binding headers/terminators cannot span
source modules. Attribute/target
names and the qualified role identifiers in the string follow the language's
case-insensitive identifier matching. A declaration has at most one binding;
each native type has at most one Pack and one Unpack declaration per compilation.
Pack is a Function with exactly one ByVal representation parameter and the
native result type. Unpack has exactly one ByVal native parameter and the exact
representation result type. No executable UBE body is permitted. Unknown roles,
bad signatures/targets, duplicate/conflicting bindings and unsupported
representations are compile-time errors; they cannot fall back to arbitrary
external symbols. Other retained metadata gains no primitive meaning.

A native type may be neutral-initialized/copied/compared without declaring
either conversion operation. Infallible pack/unpack preserve Err. Checked
primitive conversions at their parameter/result boundaries keep the existing
constant-diagnostic and runtime failure/Err rules. A library's explicit
Try operation may return a fresh Boolean status without consulting stale Err;
its documented ordinary result is distinct from language conversion failure.
Fallible managed-storage hooks are a separate approved addition below; they do
not extend the scalar-only Value.Pack/Value.Unpack representation contract or
introduce a general foreign failure-status ABI.

The owner-approved bootstrap storage roles use the same intrinsic attribute
syntax and exact declaration-target validation. The names below are role
identifiers, not procedure names. In this signature table `T` denotes one
concrete supported array element type, identical at both copy parameters; it
does not add generic source syntax.

| Role | Required Function signature |
|---|---|
| `Array.Length` | `(ByRef Values() As T) As Long` |
| `Array.TryResize` | `(ByRef Values() As T, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean` |
| `Memory.Collect` | `() As Long` |
| `Array.TryCopy` | `(ByRef Destination() As T, ByRef Source() As T) As Boolean` |
| `Memory.CopyBytes` | `(ByRef Source() As Byte, ByVal SourceStart As Long, ByRef Destination() As Byte, ByVal DestinationStart As Long, ByVal Count As Long) As Boolean` |

For example, an intrinsic named `ByteStorageLength` can bind
`Attribute ByteStorageLength.UBE_Primitive = "Array.Length"`; spelling the
procedure differently preserves that binding. An intrinsic declaration,
attribute and matching terminator must stay within one source module. Unknown
roles, duplicate/conflicting attributes, mismatched targets and incorrect
result/parameter types or passing modes diagnose before code generation.

Length returns the physical element count, including zero for a default array.
TryResize requests a zero-based element count; Preserve copies the intersecting
index range and new elements are neutral. For an already zero-based source,
this retains its existing prefix. TryCopy creates an independent value copy.
Both return fresh Boolean status, prepare the replacement before publication
and preserve the old destination on failure. Ordinary allocation failure
requests collection and one retry, then returns False with Err 7. Success
preserves incoming Err; status is not inferred from Err. These explicitly
status-returning bootstrap primitives are record-only interfaces: False is a
usable Boolean result, not a failed call. Their callers must inspect it and
complete owned-resource cleanup before raising a language error when required.

CopyBytes uses zero-based offsets from each array's first stored payload byte,
independently of its language lower bound. It validates the complete spans
before writing, handles overlap as movement of the original input, and
allocates nothing. Zero count permits an offset at the array's end, including
neutral empty arrays. Invalid argument/count/element storage returns False with
Err 5; invalid starts/spans return False with Err 9; failure preserves the
destination. Successful copying preserves Err. Memory.Collect requests full
synchronous collection and returns the cleanup-work status described by the
managed-memory contract. CopyBytes likewise uses its explicitly documented
record-only Boolean status; neither its name nor a nonzero Err implicitly
changes that status into a language-level control transfer.

These are bounded bootstrap bindings: they use one-dimensional arrays and
signed Long index/count arguments. They do not redefine the complete language's
array index/rank contract. Ordinary Byte arrays and finite array-containing
records have independent assignment, ByVal and result semantics with precise
roots and safe managed publication. These bounded bindings do not by themselves qualify builtin String,
objects or managed opaque representations. A failed operation does not imply
an abort or rollback of later user statements; the ordinary section 9 error
rules continue to apply. The historical `MANAGED-STORAGE-EVIDENCE.md` file is
not retained in this checkout; this paragraph is not executable proof of that
earlier implementation. Current admitted storage boundaries are recorded in
[bootstrap-profile.md](bootstrap-profile.md), with current qualification and
its limits in [compiler/Progress.md](../compiler/Progress.md).

The source-input bootstrap extension uses the same validated attribute mechanism
for these host operations. Procedure spelling is arbitrary; the exact concrete
signature and passing modes are required:

| Role | Required Function signature |
|---|---|
| `File.TryOpen` | `(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Token As Long, ByRef Length As Long, ByRef Failure As Long) As Boolean` |
| `File.TryCreateNew` | `(ByRef PathUtf8() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean` |
| `File.TryRead` | `(ByVal Token As Long, ByRef Destination() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef ReadCount As Long, ByRef Failure As Long) As Boolean` |
| `File.TryClose` | `(ByRef Token As Long, ByRef Failure As Long) As Boolean` |
| `File.TryWrite` | `(ByVal Token As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef WrittenCount As Long, ByRef Failure As Long) As Boolean` |
| `File.TryFlush` | `(ByVal Token As Long, ByRef Failure As Long) As Boolean` |
| `Process.TryArgument` | `(ByVal Index As Long, ByRef Result() As Byte, ByRef Failure As Long) As Boolean` |
| `Error.Set` | `(ByVal Number As Long) As Boolean` |

These bounded roles transport counted UTF-8 paths/arguments and uninterpreted
file bytes, rather than source text in builtin String. Tokens are validated
external-resource identities, not addresses; copying a token does not duplicate
its resource. Explicit close and fresh failure status are required. A failed
close retains ownership unless release actually completed. Error.Set records a
positive recoverable error and returns False; a nonpositive number records Err 5.
It is not a language-level Raise/control-transfer operation. Success preserves
Err. Exact limits, failure codes, alias restrictions and the temporary Windows
adapter removal condition are in
[`../std-lib/FILE-BYTES-CONTRACT.md`](../std-lib/FILE-BYTES-CONTRACT.md).

Owner clarification, 2026-11-10: File.TryCreateNew creates a writable regular
file exclusively from a counted UTF-8 path, failing if the path already exists.
It follows the same explicit token ownership and failure rules as TryOpen.
The bootstrap may pack/unpack its private Byte cells through bounded temporary
storage for OS byte I/O; copying costs must be recorded and tested rather than
claimed to be zero. This does not change language-level Byte values.

The counted output dependency selected for the first native executable adds
write/flush bindings over admitted writable file tokens. Their borrowed-byte,
partial-progress, failure and explicit-close rules are in
[`../std-lib/FILE-OUTPUT-CONTRACT.md`](../std-lib/FILE-OUTPUT-CONTRACT.md).
They do not authorize an unguarded native-build path or claim that the bounded
fresh compiler can compile these library declarations as user programs.

### 6.3 Scalar declaration initializers

An ordinary scalar variable declaration establishes neutral storage before
evaluating its initializer. `Dim x As Integer = expression` has the same
declaration and assignment behavior as `Dim x As Integer` followed by
`x = expression` in the same scope. Its unsuffixed literal types, arithmetic,
destination conversion, evaluation order and error handling are the ordinary
assignment rules. The variable exists during initializer evaluation and is not
removed by a recoverable runtime failure. Compile-time-invalid programs still
receive their specified diagnostics; a failure to establish storage is a
separate controlled resource failure. This addition does not redefine object
construction, Static initialization or constant declarations.

Ordinary scalar module variables initialize in their written declaration order
as their module initializes. The normal schedule initializes referenced
libraries before executable modules and modules within a package in
source-manifest order. If initialization reads or writes another module's
variable or calls one of its procedures before that module has begun
initializing, that module completes initialization, including its defined
`Module_Initialize` hook, before the access proceeds; it is not initialized
again when the normal schedule reaches it. Circular references are permitted as
described above; an access from another module cannot read an unfinished module.
These initializations occur before `Main`. Each scalar
declaration establishes its neutral storage before evaluating its initializer,
as above. This rule does not define the timing of object construction, Static
initialization, constant declarations or lifecycle-hook execution.

## 7. Variable access hooks

A stored module, class, or local variable may attach named procedures to reads
and writes while retaining ordinary variable-use syntax:

```vb
Private Temperature As Double
    On Get TemperatureRead
    On Set TemperatureWritten
End Variable

Private Function TemperatureRead(ByRef Storage As Double) As Double
    TemperatureRead = Storage
End Function

Private Sub TemperatureWritten(ByRef Storage As Double, ByVal Value As Double)
    If Value < -273.15 Then Error 5
    Storage = Value
End Sub
```

The declaration owns real backing storage. `On Get` and `On Set` may each occur
at most once. A hook name is resolved in the declaration's lexical scope. Hook
signatures are exactly:

```vb
Function GetHook(ByRef Storage As T) As T
Sub SetHook(ByRef Storage As T, ByVal Value As T)
```

The parameter names are not significant. The first argument is a privileged
reference to that declaration's backing storage. Access through this argument
bypasses the variable's hooks; all ordinary references to the variable,
including references inside its hooks, remain hooked. This makes bypass local
and explicit and prevents accidental compiler-wide suppression of hooks.

The following lowering is observable language behavior:

- Reading `X` invokes its get hook and uses the returned value. Without a get
  hook, it reads the backing storage.
- Assigning `X = Value` evaluates `Value` once, then invokes its set hook.
  Without a set hook, it writes the backing storage.
- A compound read/modify/write operation performs one hooked read followed by
  one hooked write.
- Initialization writes backing storage directly before hooks become active.
- Taking a hooked variable's address or passing it to an ordinary `ByRef`
  parameter is a compile-time error, because either operation could bypass its
  hooks. Its privileged storage parameter may be forwarded `ByRef` by a hook.
- Array-element hooks and first-class accessor references are reserved for a
  later language version. A hook on an array variable observes access to the
  array value, not individual element access.

Hooks are side-effecting unless future effect annotations prove otherwise. An
optimizer must preserve their number and order relative to other observable
operations. A hook that accesses its variable through the ordinary name can
re-enter itself; this is legal and follows normal recursion rules.

## 8. Expressions

Precedence, from lowest to highest, is:

`Imp`, `Eqv`, `Xor`, `Or`, `And`, `Not`, comparisons, `&`, `+ -`, `Mod`, `\`,
`* /`, unary `+ -`, and `^`. Binary operators, including exponentiation, are
left-associative. Comparisons do not chain.

Owner-confirmed on 2026-11-28: arithmetic precedence and associativity follow
classic VB6. Thus `8 * 5 Mod 3` means `(8 * 5) Mod 3`, and `2 ^ 3 ^ 2` means
`(2 ^ 3) ^ 2`. Unary negation follows exponentiation: `-2 ^ 2` means
`-(2 ^ 2)`. A signed exponent remains legal: `2 ^ -2` means `2 ^ (-2)`.
This supersedes the earlier multiplication/integer-division/Mod ordering and
right-associative exponentiation. Current implementation differences are
recorded in [bootstrap-profile.md](bootstrap-profile.md); this decision does
not claim that the compiler has been updated.

Conditional compilation follows the same relative precedence and associativity
for the operators admitted by its directive grammar. This does not add operators
to that grammar's supported set.

`And` and `Or` preserve VB6 eager evaluation. `AndAlso` and `OrElse` require
Boolean operands and skip the right operand when the left operand determines
the result. A skipped operand has no effects. `IsNot` and `Is Not` are
equivalent negated object-identity comparisons. Parenthesizing a `ByRef`
argument may force value
evaluation in compatibility mode; normal UBE code should use explicit `ByVal`
signatures rather than rely on that quirk.

`With expression` evaluates its receiver exactly once and retains that value
until `End With`; a retained object is a temporary strong managed root. A
leading dot binds to the innermost active block. Reassigning the variable from
which the receiver came does not retarget the block. A custom-datatype lvalue
is updated in place; a non-lvalue value expression uses a temporary. A
`Nothing` receiver produces the ordinary controlled member-access failure.

`Me` is a read-only reference to the current class, form, or control instance.
It is legal only while executing such an instance member, cannot be assigned or
passed as writable direct `ByRef` storage, and is unavailable in modules,
interfaces, declarations, and initializers.

`TypeOf expression Is TypeName` tests whether a non-`Nothing` object-compatible
reference implements or derives from the named class, interface, form, or
control type. It evaluates the expression once and returns `False` for
`Nothing`; scalar and custom-datatype operands are compile-time errors.

Required constant expressions may contain literals, previously declared
constants, enum members, parentheses, conversions whose result is statically
known, and the ordinary scalar operators. They cannot read variables, allocate,
call procedures or properties, access object members, raise events, or depend
on runtime or locale state. Dependencies must be acyclic. Evaluation uses the
same exact types, checked arithmetic, and failure rules as runtime execution;
an operation that would set `Err` is a compile-time error.

Literal-only integer arithmetic is evaluated during compilation and reduced to
a typed constant even in an ordinary variable initializer or assignment, at
every optimization level. For example, `40000 - 10000` reduces to 30000 before
conversion to an Integer destination, in both declaration-initializer and
separate-assignment forms. Folding preserves the selected arithmetic types,
grouping, evaluation/error rules and original diagnostic/debug locations; it
does not silently widen explicit suffixes or reassociate runtime expressions.
Provable overflow, division by zero and impossible destination conversions are
compile-time errors in these ordinary expressions too. Runtime-dependent
failures record the thread-local Err under section 9; no value is
substituted into the remaining expression, which is abandoned.

### 8.1 Compatibility built-ins and value conversion

Strict typing does not require familiar Basic built-ins to reject harmless
scalar inputs. Standard-library functions specifically documented as
compatibility built-ins, including string functions such as `Mid$` and `Len`,
accept broadly typed input values and apply their documented conversion at the
call boundary. A string argument is used directly; a numeric, Boolean, date,
or other scalar argument is converted to its invariant string representation
when the operation consumes text. Thus a literal string and an integer are
both valid inputs to a text-consuming compatibility built-in.

This behavior is an explicit part of each built-in's signature and is not a
general implicit-conversion rule. It does not weaken declaration typing,
assignment checks, user-procedure calls, or other signature selection.

Owner-confirmed text-input rule (2026-11-10): a pointer value is formatted as
its invariant numeric text, never dereferenced. A pointer value of 12345
therefore supplies the characters "12345", not characters read from address
12345. Pointer-sized integer formatting retains its signed or unsigned value.

Objects and other non-text inputs accepted through a handle use the invariant
numeric text of their unique opaque handle. Linked program support supplies
the identity token; the string function does not inspect object memory, call
a default property, or substitute an object description. An object's handle
denotes its identity rather than its current storage address. Aliases to the
same live object consequently supply the same handle text.

For example, if PictureBox's handle is 12345, `Mid$(PictureBox, 3, 1)` operates
on "12345" and returns "3". It is not rejected merely because its input is an
object. `Nothing` uses the null handle, whose numeric text is "0". Passing an
object to an API without a broad-input or object-accepting contract remains a
compile-time type error.

Arrays are not accepted as the text input of these broad-input string
functions. A statically known array argument is a compile-time error, not an
implicit string conversion or a request to format an array handle. This does
not prohibit array parameters explicitly required by other APIs such as Join.
A runtime-dependent Variant is passed normally. The receiving string function
examines its contained type; an array payload is invalid and the function
raises an error, exits and returns nothing under the error-handling contract.

Enum arguments are accepted and converted to the invariant numeric text of
their selected underlying value, following the existing Enum conversion rule;
the declared member name is not substituted for that value.

Other custom datatypes, including field-only records and opaque native value
types, cannot be passed as the text input of these functions. A statically
known custom-datatype argument is a compile-time error, even when all its
fields are Strings. No automatic field concatenation, structural conversion
or custom-value handle is provided. The caller may explicitly pass an
individual field whose type is accepted. For example, if MyDataType contains
Text1 As String and Text2 As String, Left$(Data, 3) is invalid for Data As
MyDataType, while Left$(Data.Text1, 3) is valid. A runtime-dependent Variant
containing a forbidden custom datatype is rejected by the receiving function
through Err.Raise, so the call fails, just like an array payload.

An internal helper may centralize this input classification. The suggested
mechanism is Variant tags and compiler/runtime type metadata; inspection of
arbitrary memory to guess a type is not an established contract. The
owner-approved address-text fallback formats only an explicitly supplied
pointer/address value as invariant numeric text. It never obtains a value's
internal storage address or dereferences the supplied address. An unknown
payload does not become an address merely because its type is unknown, and
known array/custom-value rejection cannot be bypassed through this fallback.

The standard-library specification must define canonical scalar-to-string and
handle behavior for every broadly typed built-in so results do not depend on
locale, address layout, or undocumented host conversions.

## 9. Runtime errors and explicit trapping

UBE failures while a program runs never display an automatic message box or
other modal user interface. Recoverable language failure records the current
thread's Err and gives no value at all, not even a neutral
one. Default behavior is On Error Resume Next: abandon the failed statement
and continue with the next statement. An enabled label handler receives control
instead. No unfinished assignment commits and no remaining expression operand
executes after failure. Completed side effects are not rolled back.

Err.Raise immediately exits the raising procedure and returns nothing to its
caller, which handles the failed call under its own error mode. Required
cleanup of user-owned resources must occur before Err.Raise; code after it
does not execute. Compiler-owned lifetimes still end safely. The full approved
contract and the distinction from record-only APIs are in
[`error-handling.md`](error-handling.md).

Successful operations preserve all previously recorded error information.
`Err` holds the last error until `Err.Clear` or a valid `Resume` statement
clears it, or a new error replaces it. A new error replaces the complete error
information; fields not supplied by that error take their neutral or defined
default values and never inherit information from the previous error. Changing
`On Error` mode or returning from a procedure does not itself clear `Err`.
Error state is isolated between threads.
Runtime code must not terminate a process, show UI, or expose undefined
behavior merely because no handler is active. Resource exhaustion or another
condition from which execution cannot safely continue follows a separately
documented controlled-failure path and must never become memory corruption or
an uncontrolled crash.

When another procedure call cannot safely be entered because there is not
enough stack space, and the runtime can safely report the failure, the call
records Err 28 (out of stack space). The callee does not run; the call fails
and gives no result. Argument evaluation and any active
error handling follow the ordinary language rules. If the runtime cannot
safely report and recover from the condition, the separately documented
controlled-failure path applies.

UBE retains explicit VB-style trapping:

- `On Error GoTo label` activates a procedure-local handler.
- `On Error Resume Next` selects default failed-statement skipping, retaining
  the recorded error without substituting a result into the failed expression.
- `On Error GoTo 0` disables the label handler and restores default continuation.
- A failed call received while a label handler is already executing does not
  re-enter that handler. It skips the failed statement and continues within
  the running handler, without an automatic dialog or automatic propagation
  out of the procedure. The new error is still recorded in Err.
- `Resume`, `Resume Next`, and `Resume label` continue from an active handler
  using their familiar control-flow meanings and clear the recorded `Err`
  information as execution resumes. This differs from `On Error Resume Next`,
  which retains the newly recorded error while continuing.

Handler mode, target, active state and saved resume location belong to each
individual procedure invocation. Every invocation, including a recursive call,
starts in default failed-statement continuation. A callee neither inherits nor
changes its caller's handler state. On return, its handler state ceases to
exist; no `On Error GoTo 0` is needed before returning. A failed call is handled
by the caller's own invocation state. These local handler lifetimes are separate
from the thread's persistent `Err` record.

Handlers do not require native exceptions or stack unwinding. The compiler
lowers each potentially failing operation to a
result valid only on success plus an internal error status and branches according to the
active `On Error` mode. This keeps requested trapping explicit and permits a
low-overhead implementation.

`On Error GoTo -1` is not UBE syntax. `Resume 0`, if present, denotes the
numeric label `0`; it has no hidden handler-reset meaning.

## 9.1 Legacy control-flow and file statements

`Select Case` evaluates its selector once and tests clauses in source order;
the first matching part executes. Comma-separated clauses are alternatives,
`a To b` is inclusive, `Is op value` compares against the selector, and
`Case Else` matches only when no earlier part did. Each clause expression is
evaluated only if reached.

A runtime error while evaluating an If/ElseIf condition records the error in
Err and treats the condition as False under default continuation. Remaining
operands in that condition are not evaluated. The next ElseIf is tested, or
Else runs if no condition is True. This applies to block and single-line If.
Failure in a Do/Loop condition instead skips the entire loop, including
post-test and Until forms; it does not supply a Boolean value.
An enabled error handler still receives control. A failed ordinary statement
inside the body retains ordinary statement-skipping behavior. The detailed
continuation and retry contract is in [error-handling.md](error-handling.md).

Under the 2026-11-27 delegated implementation choice, failure in a While
condition, For initial value/bound/step, For Each enumeration source, or
SyncLock target/acquisition likewise skips that complete construct by default.
An enabled handler still receives control; remaining header operands and the
body are not evaluated and completed effects are retained. A lock that was not
acquired is not released. Detailed explicit Resume targets beyond If/Do remain
separate decisions in the error-handling contract.

A `Do` loop has either one precondition after `Do`, one postcondition after
`Loop`, or no condition; it never has both. `While` continues while true and
`Until` continues while false. `On expression GoTo` and `On expression GoSub`
round the expression to `Long` using normal checked conversion, select the
one-based label position, and continue with the following statement when the
result is outside the list. `GoSub` additionally records the ordinary
procedure-local return point.

`Exit Loop` leaves the outermost lexically enclosing loop in the current
procedure invocation and continues immediately after that loop. It applies to
mixed nesting of counted `For`, `For Each`, `Do` (all condition forms), and
`While` loops. It does not execute further loop-body statements, loop increments
or loop-condition tests on the exit path. With only one enclosing loop, it
leaves that loop. Outside any loop it is a compile-time error.

The target never crosses a procedure boundary or searches the call stack:
loops in callers and other recursive invocations are unaffected. Non-loop
blocks that enclose the target loop remain active; continuation is not
necessarily at the procedure's outermost statement level. Normal automatic
lifetime and lock cleanup applies to scopes actually exited. This is ordinary
control flow, not a failure, and it does not implicitly close user-owned resources.
Existing `Exit For`, `Exit Do` and `Exit While` continue to leave the nearest
enclosing loop of their named kind; procedure-exit forms are unchanged.

Classic `Open`, `Close`, `Input #`, `Line Input #`, `Get`, `Put`,
`Seek`, `Lock`, `Unlock`, `Write #`, `Width #`, and named file-operation
statements retain their VB statement shapes. Their file numbers, access modes,
record positions, formatting, encoding, locking, and failure results are
defined by the separately linked portable file library. The language does not
silently track or close these resources at scope exit; the program owns
explicit cleanup, with the operating system reclaiming remaining process
resources only when the program ends.

## 10. UBE low-level extensions

The assembly extension supports both a quoted single-line payload and an
unquoted block payload. Bytecode retains its quoted single-line form:

```vb
Asm "target-specific assembly payload"

Asm
    nop
    nop
End Asm

Bytecode "backend-specific bytecode payload"
```

The single-line string is lexically ordinary, including doubled-quote escaping.
In block form, Asm and End Asm each occupy their own physical line, optionally
indented and optionally followed by a UBE comment. They cannot share a line
with another statement or a label, or use a line continuation. End Asm matches
case-insensitively with horizontal whitespace between its words. The first
such standalone delimiter ends the block; its trailing comment is not payload.
Quoted text or assembly comments containing those words do not end the block.
The exact standalone delimiter line is reserved and cannot also be payload.

Every intervening physical line is passed as assembly text, preserving source
locations, indentation and line boundaries. UBE does not strip apostrophe
comments, interpret colon labels or join underscore continuations within the
payload; comment syntax there belongs to the target assembler. Blocks do not
nest as UBE constructs. Empty blocks are permitted by the source envelope;
target-specific validation still applies. EOF before End Asm produces an
unterminated-block diagnostic at the opening Asm, never a crash or a fallback
to parsing the payload as UBE.

Both forms are procedure statements and require an explicitly enabled unsafe
context. Block syntax does not itself establish a particular assembler dialect,
register binding, clobber declaration or UBE-variable interpolation mechanism.
The nop example illustrates the envelope for a target accepting that instruction;
it is not a claim of implemented assembly support.

Their
payload languages, constraints, interpolation rules, calling convention, and
LLVM lowering are separate specifications. A compiler must reject an unknown
target or payload format; it must never reinterpret malformed payload as UBE.

## 11. Static restrictions

The parser may build a tree for structurally valid text that later fails these
mandatory checks:

- `Exit` must name an enclosing construct of the appropriate kind.
- `Next` variables, procedure terminators, and property kinds must match their
  open constructs.
- Labels are procedure-local and unique after case folding.
- `GoSub`/`Return`, standalone `End`, and unstructured file I/O are accepted
  compatibility features and should produce opt-in modernization diagnostics,
  not parse errors. `On Error` is a supported explicit error-trapping feature.
- Declarations without an explicit type and `Option Explicit Off` are errors
  in every mode.
- `AddressOf QualifiedName` is the classic low-level callback bridge. It must
  resolve statically to an ABI-safe Sub or Function in a standard module and
  may appear only as an actual argument for a compatible pointer-sized
  parameter of an external `Declare`. It cannot target an instance member,
  property, event, external declaration, intrinsic, or captured local state.
  It is not a storable or callable UBE value and creates no closure or GC root.
- `Any` is restricted to external declarations.
- `Inline`, `ForceInline`, and `Intrinsic` are mutually exclusive; `Default`
  remains restricted to valid property declarations.
- Hook handlers must have the exact signature required by their variable type.
- Inline assembly and bytecode require an explicitly enabled unsafe context in
  the compiler configuration.

## 12. Objects, managed lifetime, and resources

The `UBE_Name` of a form or control module is both its source-module name and
its declared type name. In an instance module, `Me` denotes the current class,
form, or control identity; it is a reference, not a copy. A form name in a type
context denotes the form type. In a value context, a bare form-module name
denotes that form's compiler-maintained project default-instance slot. Controls
do not receive a project default instance merely because their type exists.
The first bare value reference creates the default form identity on demand and
uses classic VB-compatible first-load behavior for the requested operation.
This implicit creation is available only before that default identity has ever
completed an accepted unload.

`New FormType` creates a distinct identity and runs its parameterless
`Class_Initialize`, but does not create a platform window, make the form
visible, or register an event source. `Load FormValue` loads that identity
synchronously. First successful load creates framework/UI state and
designer-created controls, invokes parameterless `Form_Load`, and registers the
loaded form as an active callback event source. Loading an already loaded
identity succeeds without repeating those steps. Loading does not imply
showing; `Show` is a framework-library operation.

A control identity is created by its containing designer or by an explicit
framework operation. `New ControlType` creates an unattached identity only when
that control type permits independent creation; it does not supply a visual
parent or native UI resources. `Load` requires a valid containing framework
context and otherwise records a controlled error. Classic dynamic control-array
`Load` is outside UBE 1.0 until separately specified.

Construction or loading failure records `Err`, exposes no partially loaded
identity, and releases everything acquired by the failed attempt. `Load` and
`Unload` require a statically known form/control reference; ordinary classes,
generic `Object`, and unrelated values are rejected. `Load Nothing` records a
controlled error. `Unload Nothing` remains a no-op.

`Set` is mandatory whenever an assignment destination is an object, class,
interface, form, or control reference, including a reference entering or
leaving a `Variant`. Reference assignment preserves identity; it never clones
an object. `Set A = Nothing` removes only `A`'s reference and does not affect
other aliases.

`Dim A As New T` constructs `T` immediately when execution enters the
declaration's scope. Construction is parameterless. Clearing `A` later does
not cause automatic reconstruction. Classes use parameterless
`Class_Initialize`; parameterized setup is an ordinary method.

Variable storage ends deterministically with its scope. Managed values that
are no longer reachable become eligible for automatic collection, which need
not happen immediately. `CollectGarbage()` requests a synchronous collection
and returns `True` if cleanup work was performed, otherwise `False`. An unreachable
class receives `Class_Terminate` at most once before reclamation. Resurrection
from termination is an error.

Files, sockets, native handles, database connections, and other resources
opened by user code are not automatically tracked by garbage collection. Code
must close or release them explicitly on success, error, and cancellation
paths. Orderly process termination closes remaining operating-system resources,
but is not a substitute for timely cleanup.

`Unload` applies to forms and controls, not ordinary class instances. A form
first invokes `Form_Unload(ByRef Cancel As Integer)`. A nonzero `Cancel` leaves
it loaded. Once accepted, new calls and callbacks are rejected, its window and
native handles are released, existing procedures drain, and all aliases become
`Nothing` when unloading completes. Control unloading follows the corresponding
control lifecycle without inventing class-wide `Unload` behavior.

Accepted unload clears a matching default-instance slot and every ordinary or
`WithEvents` alias to that identity. Cancellation changes none of those
references, subscriptions, resources, or liveness registrations. An identity
whose unload completed cannot be revived. Accepted unload also records the
user's decision in the default slot: later bare form references do not recreate
it and fail in the controlled manner. `Load FormName` explicitly creates and
loads a fresh default identity for a new lifetime.

## 13. Threads, events, and program lifetime

`CallNew Qualified.Procedure(arguments)` uses the same target and argument
syntax as explicit `Call` for a Sub or Function, including optional parentheses
for a zero-argument target, and returns a positive `LongLong` program thread identifier on
success. When creation fails, the statement fails and `Err` is recorded; no
zero identifier is supplied to the surrounding expression. Identifiers are not native
handles, are not reused during a process, and may be ignored. A Function's own
return value is discarded. Arguments are evaluated once from left to right
before the worker begins and follow ordinary `ByVal` and `ByRef` semantics.
ByVal value data is copied and object identities are shared; ByRef retains the
referenced storage identity. Referenced storage and argument temporaries must
remain valid for the worker's use.

All program state normally visible to code remains visible from every UBE
thread. Unsynchronized competing access has unspecified relative order but
must not tear scalar or reference values, create invalid managed references,
or invoke undefined behavior. `SyncLock object ... End SyncLock`, sequentially
consistent atomics, thread events, semaphores, and message queues provide the
ordering defined in [`threading.md`](threading.md).

Stopping is cooperative. `ThreadRequestStop` records a sticky request and
wakes approved waits; `ThreadStopRequested()` lets the worker observe it and
return through normal cleanup. `ThreadWait` returns `True` for successful worker
completion and `False` for timeout or cancellation, preserving the caller's Err.
When the worker's entry procedure itself fails, that worker ends through ordinary
completion and compiler-owned cleanup; it does not remotely execute another
thread's handler or terminate the process. Explicit user resources still need
explicit cleanup before raising.

The completion keeps whether the worker succeeded or failed separately from the
captured error number. Normal return with stale Err is successful; a failure
with error number zero is still a failure. A wait observing failed completion
records that captured number in its own thread's Err and fails, with no result.
Each waiter, including repeated waits, follows its own statement/handler rules.
Observing either completion outcome makes the worker's preceding actions
visible. UBE does not forcibly terminate a thread.

Events dispatch synchronously unless an individual API explicitly documents a
different model. An event handler may cause the same event to be raised again;
recursive dispatch follows ordinary recursion rules and must end in controlled
failure rather than an uncontrolled stack crash if limits are exhausted.
Calls involving UI-owned objects are transparently dispatched to their owning
thread while preserving the source call's synchronous result and error
behavior.

Each successful `WithEvents` connection is one subscription. Connections are
ordered by the completion of the `Set` operations that established them. An
event invocation uses the subscriptions present when that invocation begins:
a connection removed before its turn is skipped, while one added during
dispatch first participates in the next invocation. Concurrent connection,
disconnection, dispatch, and unload are memory-safe and follow the same
subscription-snapshot rule. Successful form/control unloading clears affected
`WithEvents` aliases to `Nothing` and disconnects them under the approved
unload lifecycle.

After `Main` returns, a program remains alive while any UBE thread or active
callback-event source exists. Loaded forms, active timers, listeners, and
similar registered sources count; a merely allocated object that declares
events does not. Orderly shutdown begins after both counts reach zero and uses
the ordering in [`threading.md`](threading.md).

## 14. Conversion, arithmetic, and comparison

The complete implicit relationship matrix is normative in
[`conversion-table.md`](conversion-table.md). A permitted known conversion is
performed during compilation where possible. A provably invalid or
out-of-range constant is a compile-time error. A permitted runtime-dependent
conversion failure gives no value and records the current thread's `Err`.
The failed statement is skipped or its enabled handler receives control;
an unfinished assignment does not overwrite its destination. Successful
operations do not clear an earlier error.

Fractional-to-integer conversion rounds to nearest with ties to even. Default
numeric, Boolean, and date text is invariant. `True` has numeric value -1 and
`False` value 0. Canonical Date text is
`YYYY-MM-DDTHH:MM:SS[.fraction]`; locale-sensitive parsing and formatting are
explicit library operations.

Finite Single/Double values format with the fewest significant decimal digits
that convert back to exactly the same value in the original floating type.
Negative zero formats as `-0`, and positive zero as `0`. This owner-approved
round-trip rule avoids a display-oriented precision limit. Nonfinite values
and text spellings such as `NaN`, `Infinity`, and `-Infinity` are rejected.
Canonical spelling chooses the shorter of fixed notation and normalized
scientific notation, preferring fixed notation on equal length. Fixed fractions
include a leading zero. Scientific notation uses uppercase `E`, no redundant
positive exponent sign or leading exponent zeros, and one digit before the
decimal point. Among candidates with the minimum number of significant
decimal digits, choose the nearest to the exact value, breaking an exact tie
with an even last digit; then apply the fixed/scientific spelling rule.

Integer, `Currency`, and `Decimal` arithmetic is checked. Known overflow or
division by zero is a compile-time error; runtime-dependent failure records
`Err` and gives no arithmetic result. Owner-confirmed on
2026-11-20: `Single` and `Double` use IEEE-754 finite encodings and
round-to-nearest/ties-to-even, including signed zero and subnormals, but do
not admit infinities or NaN. Floating division by zero, overflow to a
nonfinite result, and invalid numeric domains fail. Known invalid constants
are compile-time errors; runtime-dependent cases fail, record Err and
preserve unfinished destinations. This replaces the earlier special-value
rule for all floating operations and conversions, including powers.

Operands are evaluated exactly once from left to right. Integer arithmetic
promotes `Byte` to `Integer`, then chooses the first of `Integer`, `Long`, and
`LongLong` that covers both operand types. Enums participate as their
underlying integer type and arithmetic results are not enum values. Decimal,
Currency, and floating combinations use the first applicable result family:
`Double`; `Single` (except that mixing it with Decimal, Currency, LongLong, or
a pointer-sized integer produces Double); `Decimal`; then `Currency`.

`IntPtr` and `UIntPtr` arithmetic is permitted between two operands of the
same pointer-sized type and with a fixed integer whose complete range fits it
on the selected target. Other signed/unsigned pointer mixtures require an
explicit conversion. They never silently promote to Decimal and never grant
memory access.

`+`, `-`, and `*` use the common numeric type. `/` produces Decimal when a
nonfloating operand is Decimal or Currency and otherwise Double. Before `\`
and `Mod`, nonintegral operands round to the nearest integer, ties to even;
division truncates toward zero and the nonzero remainder has the dividend's
sign. For any signed integer type, its minimum value `Mod -1` returns zero
successfully and preserves the existing `Err`; the corresponding integer
division overflows. `^` converts both operands to Double and is left-associative.
Zero raised to a negative exponent and a negative base raised to a nonintegral
exponent are invalid domains and fail under the preceding rules. `&` is the
only string-concatenation operator; `+` is numeric only.

Owner-confirmed for Single/Double on 2026-11-20 and extended to Currency/Decimal
on 2026-11-28: when either operand of `\` or `Mod` is `Single`, `Double`,
`Currency`, or `Decimal`, both operands convert to `LongLong` and the result
type is `LongLong`. This operator-specific rule takes precedence over common
numeric result-family selection; it does not admit an otherwise forbidden
operand-type combination. Each original operand rounds to the nearest integer,
ties to even, before its signed 64-bit range check. No narrower integer or
floating intermediary may change that conversion or restrict its range.

Evaluation and conversion retain the ordinary left-to-right, evaluate-once and
first-failure rules. A nonfinite or out-of-range operand fails before division;
a divisor that rounds to zero is division by zero. After conversion, division
truncates toward zero and a nonzero remainder has the dividend's sign.
LongLong's minimum value divided by -1 overflows, while that value `Mod -1`
succeeds with zero and preserves existing Err. Known-invalid constant
conversions or arithmetic are compile-time errors, including in ordinary
initializers and assignments; runtime-dependent failures record a new error in
Err, give no result and commit no unfinished assignment. Successful
operations preserve prior Err. This defines the Currency/Decimal contract;
their implementation admission remains separately tracked in
[bootstrap-profile.md](bootstrap-profile.md).

Boolean `Not`, `And`, `Or`, `Xor`, `Eqv`, and `Imp` are eager logical
operations. On integral values they are bitwise operations in the common
integer type. `AndAlso` and `OrElse` require Boolean values and short-circuit.
String comparison is lexicographic under `Option Compare`; `Like` uses the
classic `?`, `*`, `#`, bracket-list, negated-list, and range patterns.

Decimal has a sign, a 96-bit coefficient, and a decimal scale from 0 through
28. Results preserve exact digits when possible and otherwise reduce scale by
round-to-nearest, ties-to-even; it has no NaN or infinity. Date is not a numeric
serial value and supports comparison but no core arithmetic. Its fields use the
proleptic Gregorian calendar, years 0001 through 9999, hours 00 through 23,
minutes and seconds 00 through 59, and nanoseconds 0 through 999999999.

`Option Compare Binary` is the default and compares Unicode scalar values.
`Option Compare Text` uses the versioned, locale-independent Unicode folding
defined for UBE. `Option Compare Database` is unsupported and diagnosed.

A `Variant` begins as `Empty` and preserves the exact type assigned to it.
`Null` propagates through Variant arithmetic and comparison. Conversion of
`Null` to a fixed type fails and records `Err`; `IsNull()` is the
reliable test. `Is` and `IsNot` apply only to object-compatible references.

## 15. Libraries, exports, and portability

UBE programs are native executables or libraries. They do not require a
separate UBE runtime, virtual machine, or installed execution environment.
Garbage collection, threading, error state, and platform adapters are program
support compiled and linked into each output; unused support may be omitted.
Ordinary public functions remain separately compiled UBE library source rather
than hard-coded compiler implementations.

`Public Export` is legal only on a module-level Sub or Function in a project
whose kind is `Library`. It creates a foreign entry point governed by
[`foreign-abi.md`](foreign-abi.md). Public UBE visibility alone does not export
a foreign symbol. Exported custom values and object references transfer the
documented value ownership or external lease to the receiving program until it
releases them. Self-unloading exported objects invalidate all leases safely.

The language and portable library do not assume Windows paths, handles,
message queues, object formats, or calling conventions. Windows is the first
development host and target, not part of the language semantics. Target-
specific facilities require explicit platform APIs. A portability claim
requires verification on the named target rather than inference from LLVM
support alone.

## 16. Reserved evolution space

VB6-compatible programs should avoid declaring unbracketed names that are UBE
keywords. New hard keywords will be added only in a major language version;
minor versions should use contextual keywords. Bracketed identifiers remain an
escape hatch for source migration.
