# Target catalog lifecycle and thread safety

Waystone target discovery has three explicit ownership roots:

1. `TargetCatalogBuilder` is mutable and starts with the statically linked
   built-in extension identity registered through the same conceptual path later
   used for external extension data.
2. `TargetCatalog` is an immutable snapshot of one builder generation.
3. `TargetContext` selects one target from a catalog and pins that immutable
   generation for later query, materialization, runtime, and AOT work.

Freezing does not disable further builder mutation. A snapshot deep-copies the
builder's compact records into an immutable backing generation. A later freeze
creates another generation; neither snapshot observes the other's records. A
builder can be deleted immediately after freezing.

Catalog and context facades share their immutable backing through an internal
atomic reference count. Retain/release is not part of the public API. A context
therefore remains valid after its catalog facade is deleted, and the backing is
destroyed only after its last facade is deleted. There is no extension unload
operation.

## Thread-safety contract

Builder construction, registration, observation, freezing, and destruction are
not concurrently safe; callers externally serialize all access to one builder.
Independent builders may be used concurrently.

Every `TargetCatalog` query (`generation`, `hasBuiltInExtension`,
`extensionCount`, `extensionAt`, `targetCount`, `targetAt`, `factCount`,
`factAt`, `typeSpecCount`, `typeSpecAt`, `callSpecCount`, and `callSpecAt`) is
safe to call concurrently.
`createContext` is also safe concurrently because backing retention is atomic
and creation writes only new context storage. Every `TargetContext` query
(`catalogGeneration`, `hasBuiltInExtension`, `extensionCount`, `extensionAt`,
`selectedTargetInfo`, `factCount`, and `factAt`) is safe concurrently.

Deletion of a particular facade must not race a call made through that same
facade. Deleting another catalog facade while a context is in use is safe because
the context owns an independent backing reference.

## Limits and IDs

Target and fact IDs are 32-bit, generation-local, one-based values. Zero is
reserved. B3.3 uses bounded compact arrays with at most 128 records of each kind
and names shorter than 64 characters. The builder checks its configured limit
and 32-bit increment boundary before writing a record. Later aggregation stages
may replace the storage strategy without widening public IDs or changing the
lifecycle.
