# camp-lowering

`camp-lowering` owns the immutable, portable lowering model between resolved
Camp semantics and portable Waystone IR.  It records per-body control flow,
values, locals, operands, cleanup and exception regions, and source/semantic
provenance without introducing Camp-addressable declarations.  The module is
target-agnostic and does not own WIR emission or materialization.

The mutable transaction builder is an internal same-module seam.  It validates
a completed body before publishing an immutable fragment, so a failed lowering
request cannot expose a partial fragment.  `copyCanonicalLoweringSnapshot()` is
a deliberately test-only, little-endian structural serializer; it is not a
product format.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-target`, `camp-semantics`, and `camp-expansion`.

`lowerSemanticScalarBody` lowers one root and its call closure;
`lowerSemanticScalarModule` lowers the module's roots. Both accept
`SemanticScalarLoweringOptions` for expansion, constants, configuration facts,
failure collection, factory tests and compiled-module context. These views are
borrowed for the synchronous call; the resulting fragment owns its records.

Instruction storage contains compact common records and an indexed native-call
table for symbol, provider, call-spec and ABI data. `getInstruction()` returns a
borrowed `LoweringInstructionDescriptor` view, so reading an opcode or operand
does not copy either record. Fragment views remain valid while their immutable
fragment lives. Reacquire a builder view after an instruction, native-payload or
native-argument append; those arenas may grow.

## Source layout

The scalar lowering pass is split by feature across `src/camp_scalar_*.camp`.
All files share the `Camp` namespace; a helper is `internal` only when another
file calls it.

| File | Owns |
| --- | --- |
| `camp_scalar_lowering` | Lowering state, the two public entry points, the demand-driven body queue, failure recovery |
| `camp_scalar_layout` | Aggregate layout preparation, storage kinds, type classification |
| `camp_scalar_wrappers` | Expanded-lifecycle wrappers and shadow creation |
| `camp_scalar_body` | Per-body lowering: parameters, locals, erased returns |
| `camp_scalar_capabilities` | Capability parameters, `within` contexts, size, type-name and vtable capabilities, interface destroy |
| `camp_scalar_statements` | Statements, try/finally exits, switch, conditionals, logical operators |
| `camp_scalar_values` | The expression lowering switch |
| `camp_scalar_construction` | Allocation and construction, inherited constructors, aggregate literals |
| `camp_scalar_storage` | Optionals and inline storage temporaries |
| `camp_scalar_arrays` | Array and string allocation, literals, views, bounds guards |
| `camp_scalar_prepared_calls` | Prepared (`prep`) calls and their captured operands |
| `camp_scalar_ownership` | Owned allocations, deletion by finally, destructor chains |
| `camp_scalar_fields` | Fields, static storage, element strides, increment targets |
| `camp_scalar_carriers` | Carrier conversions, value emission, reference addresses |
| `camp_scalar_arguments` | Call arguments, out/reference slots, result storage, native imports |
| `camp_scalar_companions` | Companion locals and values of expanded types |
| `camp_scalar_interfaces` | Interface carriers, slots, conversion, upcasts and calls |
| `camp_scalar_virtual` | Virtual dispatch stubs, tables and dependency requests |
| `camp_scalar_factory` | Self-reporting wrappers of listed `@factorytest` declarations (`LoweringFactoryTest`): the declaration's own body is the wrapper, the written body is its implementation body, and a call in it is followed by an interruption check |
| `camp_scalar_lambdas` | Captures, capturing lambdas, direct callables, bound methods |
| `camp_scalar_callables` | Callable conversion, receiver and context adapters, callable calls |
| `camp_scalar_erased` | Erased and expanded storage loads, stores and packing |

## Core and aggregate representation

Class virtual tables are read-only globals of static function addresses, completed after the implementation and
ABI-adapter bodies are known. Object construction stores the table address in the object. Root bodies make no
table-initialization call. Each address keeps the implementation's availability, so an unavailable slot remains
zero and requires no function on that target.

Every lowered scalar local, value, and callable result carries an explicit
Camp-owned representation. `void`, `bool`, signed and unsigned fixed-width
integers, native-width integers, and `float`/`double` map to the corresponding
portable scalar kind and width. Pointer carriers retain their semantic type and
carry a native-width representation: lowering chooses no byte width and no layout, and the binder gives each
target its own.

Recursive distributive pointers retain one independent address per expanded
leaf. Optional payloads may use a private inline object locally, while calls
flatten their scalar leaves and reconstruct that object on entry or return.
Ordinary expandable arguments passed to erased references use whole-object
snapshots; output snapshots copy back after the call. Existing erased objects
keep their direct write timing. These storage choices preserve the semantic
source type and do not create adjacent-address assumptions for ordinary locals.

A known receiverless function converted to a delegate uses a private context
adapter. The adapter receives the leading context slot, including a null context,
and forwards the declaration's physical parameters and result-storage slots.
This gives invocation and the exposed `.call` / `.context` pair the same ABI.

Target-owned type specifications are resolved only through `ResolvedTarget`.
Lowering never recognizes a third-party type-spec or call-spec spelling itself.
It retains the selected type representation key and semantic-selected call or
conversion plan key in Camp-owned records, so later WIR materialization can
consume those facts without duplicating target rules.

The current WIR bridge is deliberately narrower than this representation:

| Semantic operation | Lowering sequence |
| --- | --- |
| parameter/local | `PARAMETER` / local slot, then `LOAD` or `STORE` |
| scalar literal | `CONSTANT` |
| copy/pass/return | `LOAD`, direct-call value operands, `RETURN` |
| scalar arithmetic/comparison | `BINARY` or `COMPARE` with semantic operation selector |
| unary, cast, conditional | `UNARY`, `CONVERT`, `SELECT` with ordered value operands |
| address and dereference | `ADDRESS_OF [LOCAL|VALUE]`, pointer-form `LOAD [VALUE]` |
| direct/accessor call | `CALL_DIRECT [resolved SYMBOL, receiver/value arguments...]` |
| raw function-pointer call | `CALL_INDIRECT [callee VALUE, arguments...]` |
| named raw function value | `FUNCTION_ADDRESS [resolved SYMBOL]` |
| field/element access | `FIELD_LOAD` / `FIELD_STORE` or `ELEMENT_LOAD` / `ELEMENT_STORE` through resolved field or accessor data |
| built-in array range | `ARRAY_SLICE [elements, start, count, stride]`, with `count` retained as the resulting view's length carrier |
| array allocation | `ARRAY_ALLOCATION [extent, listed items...]`, then overflow and capacity guards, a `ZERO_OBJECT` fill unless the brace list is `{ ? }` or lists every element, and the listed `ELEMENT_STORE`s in source order |
| array view `{ .elements, .length }` | `ARRAY_VIEW [elements, length]` |
| construction | `ALLOCATE`, then `CONSTRUCT [resolved lifecycle SYMBOL, storage, arguments...]` |
| destruction | `DESTROY [resolved lifecycle SYMBOL, storage]`, then `FREE` |
| omitted prep result | captured operands, sizing `CALL_DIRECT`, `ALLOCATE`, then write `CALL_DIRECT` through the same resolved symbol |
| structured control | `BRANCH`, `BRANCH_CONDITIONAL`, `RETURN` |

`long` and `ulong` arithmetic is emitted on every target: the build does not know the target, and a
target without `HAS_INT64` refuses to bind a function that uses it, naming the function and its location
(Waystone `INT64_ARITHMETIC_UNAVAILABLE`).

Aggregate storage descriptors carry the aggregate's identity when applicable and its `FIXED`, `ESCAPED`
and ownership facts. Size and alignment are not part of the descriptor: they are symbolic (`sizeof`/layout
conditions of the Waystone image) and the target binds them at start-up. They are
implementation records only: authored and B7.1-expanded lifecycle declarations
remain the only Camp-addressable identities. Local lowering records allocation
ownership, emits `FREE` after an explicit `delete`, and releases remaining
automatic owned storage before a normal return. This makes no implicit copy for
fixed storage and retains the complete provenance needed by `camp.wir-map`.

Array storage is zero-filled by default (Proposal 028). A `new`, `stackalloc` or
`within` allocation checks that its extent does not overflow and that it holds
every listed item, failing through the ordinary bounds contract before any item
expression runs. Fixed locals zero first and then store the listed items; the
`{ ? }` marker removes the fill and leaves the bytes unspecified. A zero byte
count is raised to one so a zero-length allocation still has an address.
Global and static-field fixed arrays take a brace list of constant items as a
static initializer; string and non-null pointer leaves are not folded yet
(CHECKLIST 01-2-13).

Static fields of a project compiled apart (B9.6 slice D): `scalarStaticFieldGlobal` makes the field's global an import of
the provider (`LoweringGlobalDescriptor.getModuleImport`, no initial value), and in a library build the first root
body also gives every `public` or `export` static field of the module a global (`scalarCreateLinkableGlobals`), so
the provider exports storage that its own code never touches. A callable spelled like a static member is skipped.

Target conversion plans are retained on their `CONVERT` instruction. A plan
marked representation-preserving may be copied by a target bridge; a plan that
needs runtime conversion remains unsupported until that bridge exists.

Ordinary extern calls lower as `CALL_EXTERN`. Their resolved native spelling and
call-spec name remain lowering data, not Camp lookup aliases.
`@import("logical-name")` is retained only as an interpreter-provider selector.
