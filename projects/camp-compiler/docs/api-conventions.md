# Camp Compiler API Conventions

Status: B5.1 core ABI convention

The compiler API is authored once as direct exported declarations in the flat
`Camp` namespace. Generated Camp metadata and C declarations are views of that
one surface; the compiler does not maintain a separate C API.

## Names and dependency types

Camp-owned types keep their natural names. For example, [DocumentId] lowers to
the natural `CampDocumentId` ABI name. Camp-owned types and members are never
exported through an alias or annotated with `@symbol` merely to restate that
natural name.

An exported signature may use a standard-library type only after an explicit
Camp-owned re-export. The core module reserves [Std::Allocator] as
[CampAllocator]; the generated external view emits it when an exported
signature needs the allocator. Other dependency types are wrapped by direct
Camp-owned declarations rather than projected into the compiler ABI.

The pinned alpha bootstrap has BUG-121: using a re-export alias as an internal
source type can generate an undeclared double-prefixed C type. B5.1 therefore
uses [Std::Allocator] internally and retains the explicit re-export for the
first exported compiler signature that needs it. This is a documented bootstrap
workaround, not a second API spelling.

## Values, ownership, and errors

All entity IDs are newtypes over `uint`; their values are scoped to the owner
documented by the API. A persistent identity is a separate logical key or
content hash, not a widened resident ID. [TextSpan] and [SourceLocation] are
ordinary transparent structs because callers copy them freely and their layouts
contain only 32-bit values. `fixed struct` is reserved for a genuinely
address-sensitive non-copyable value, never used as an ownership annotation.

Heap-only compiler owners use `escaped class` when their implementation stage
introduces them. Their constructors do not throw. Normal invalid source,
cancellation, stale state, unavailable capabilities, and resource limits use
[OperationStatus], diagnostics, or result records. A caller-funded escaped
owner retains its allocator and destroys its allocations in that same context;
the public API has no universal retain/release protocol.

## Method and result shapes

`getXxx` and `setXxx` are reserved for cheap field-like properties. Commands,
queries, copying, enumeration, and serialization use ordinary verbs. Large
results use an owning class, caller buffer with required length, iterator,
stream, or artifact sink; they do not use stack-default `prep` returns.

Public declarations receive caller-oriented documentation that identifies any
ownership, borrowing, status, availability, or resource constraint relevant to
their use.
