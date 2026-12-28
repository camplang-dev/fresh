# Camp metadata schemas

Camp packages store two independently versioned producer schemas in Waystone's
language-neutral `METADATA_TABLES` section. `camp.api` describes normalized Camp
source and API semantics without depending on executable WIR IDs.
`camp.wir-map` associates those stable semantics with generic WIR entities and
source/debug roles. Waystone verifies and preserves the physical tables without
interpreting either Camp schema.

Ordinary Camp artifact consumption trusts producer-written content identities.
It checks container and table extents, supported versions, interface availability
and row layouts required for typed access. Full WIR, metadata-reference and Camp
schema validation is requested by `--verify`, package intake and compiler tests.
An invocation retains successful checks with its immutable image, rather than
repeating them for each metadata query. The Waystone metadata reader used by
other applications still verifies by default and permits an explicit opt-out.

The numeric set IDs are `0x43415049` (`camp.api`) and `0x434D4150`
(`camp.wir-map`). `camp.api` version 1.1 adds explicit generated-declaration
reconstruction contracts. Table IDs `0x1001` through `0x1019` belong to
`camp.api`; `0x2001` through `0x2003` belong to
`camp.wir-map`. Row IDs are physical one-based WIR metadata references only and
must not be persisted as Camp declaration identity.

## Camp API version 4

Version 4.0 adds `callable_default` (0x1018). Each row refers to the
`qualifier_source` row for one written callable-newtype use, gives a zero-based
parameter ordinal and carries the evaluated default as source text. Rows are
ordered by use and ordinal, with at most one default per position. Source captures
remain written expressions; foldable constants use the same projection as ordinary
function parameter defaults. `callable_convention` (0x1019) records the written
convention, declaration and callable type even when there are no parameters. The
callable type's structural identity is unchanged.
Readers also accept versions 2 and 3; the WIR container and `camp.wir-map`
versions are unchanged.

Version 4.0 also adds `attribute_argument` (0x1017), an ordered forest of argument
rows owned by ATTRIBUTE rows. A row records its attribute reference, an optional
parent argument, zero-based sibling ordinal, positional/named/symbol kind, name,
optional TYPE and DECLARATION references, value kind, value text, evaluated bits,
and folded or residual flags. A parent must precede its children, belong to the
same attribute, and represent a list. Sibling ordinals are contiguous. String
values contain decoded UTF-8; numeric and boolean values have canonical text and
bits. Target-dependent values retain a residual expression, as inline constants
do. A symbol argument refers to the resolved declaration. A list uses the ITEMS
value kind, with its elements as children. Empty names distinguish unnamed
arguments. Version 2 and 3 interfaces remain readable; the WIR container and
`camp.wir-map` versions are unchanged.

## Camp API version 3

Version 3.0 records the effective constness of scoped results and explicit
`constof` relationships. It includes the existing callable lifetime,
structured alias condition, and owning-create allocator features. Readers
accept legacy `camp.api` version 2 under its minor-version rules. The
`camp.wir-map` schema and WIR container keep their versions.

The `qualifier_contract` table (0x1014) has rows in increasing TYPE row order.
Each row records a TYPE reference, a mode (`MUTABLE` = 0, `CONST` = 1,
`OR` = 2), and a zero-based start and count in `qualifier_anchor` (0x1015).
An anchor row refers to its qualifier row and contains an ordinary one-based
parameter position or the all-ones receiver token. OR rows have nonempty,
strictly increasing anchor lists. The other modes have no anchors. An
unqualified type level is writable. The contract table carries dependent
constness, so a version 3 qualified TYPE row writes zero in `element_count`.

The `qualifier_source` table (0x1016) keeps the declaration, affected TYPE,
source span, written spelling, and inference flag for a particular use. Source
spans distinguish occurrences that share the same canonical TYPE. These
records do not participate in type equality. A use of a callable or iterator
type also keeps the parameter names it gives its parameters in such a row (see
Callable parameter names). The interface fingerprint hashes the source projection,
so a changed parameter name changes it. The
metadata for a body-local postponed callable keeps its ordinary callable
shape. Its saved-input clauses are checked when binding the body.

Camp source projections write the explicit dependent qualifier at the
affected type level. The active binder provides the parameter names for the
positional anchors. Legacy unqualified scoped API types keep their original
writable contract. The interface fingerprint includes the Camp schema
revision and the resolved source projection.

### Callable parameter names

The parameters of a callable type (`fn`, `delegate`, `once`, `async`) and the slots of an `iter(T, thrown E)` type
have names, and a call through the callable may pass an argument by name. The names are presentation of one use
of a type: two uses of one canonical TYPE may name their parameters differently, so they take no part in type
identity or in the lifetime anchors, which stay positional. A use of a callable or iterator type whose TYPE row is
`FUNCTION`, `DELEGATE`, `ONCE`, `ASYNC` or `ITERATOR` has one `qualifier_source` row in the declaration that
contains it: `declaration`, `type` and the source span are the row's usual columns, `inferred` is false, and
`spelling` lists the parameter names by component position, separated by commas, with nothing for a position that
has no name (a capability slot). The source projection writes them after each parameter type and as the anchors of
a written lifetime, so `fn scoped(from) int*(int* from)` and `iter(int value, thrown Fault error)` read as written.

A parameter written without a name has the positional name `arg` and its zero-based position: a `fn` counts its
written parameters from `arg0`, and a `delegate`, `once` or `async` callable counts its hidden context first, so
its written parameters begin at `arg1`. An `iter` type is context-bearing: its yielded slot is `arg1` and its
thrown slot `arg2`. A `thrown` slot of a declaration without a name is `error`, but a callable or iterator
type names it by position. A projection of an image without these rows keeps the positional names.
The interface fingerprint hashes the projection, so a changed name changes it. The rows are additive: a reader that does not use them ignores them.

## Earlier versions

Version 1.2 adds `CALLABLE_IN_PARAMETER` (3) and `CALLABLE_OUT_PARAMETER` (4)
to `type_component.role`, retaining ordinary callable parameters at 2. These
roles are valid only on callable types and require a producer schema of at
least 1.2. The physical table layout is unchanged. Compatible future minor
versions remain readable when their known contracts validate.

Version 1.4 gives meaning to the value columns. A `value` row of kind
`ENUM_VALUE`, `INLINE_CONSTANT` or `STATIC_FIELD` carries the value of its
declaration, folded at build time wherever it can be evaluated (semantics 14,
Lowering): every enum member has a row with its value, implicit members
included, and an inline constant's expression is evaluated, so `3 * 4` is `12`.
`source_value` holds the canonical text of the value, `evaluated_bits` its bits
sign-extended or zero-extended to 64 bits by the type, and `flags` says which
form the text takes: `FOLDED` (1), a literal, or `RESIDUAL` (2), an expression
that depends on the target, on configuration or on run time and keeps its
foldable parts folded. A `FIELD` row, or a row without either flag, has no
constant value and an empty `source_value`. Integers are decimal with a leading
`-` when negative, a boolean is `true` or `false`, a character is a character
literal (or its decimal value when it is not printable ASCII), a floating value
is the shortest decimal that reads back exactly, with an `f` suffix for `float`
and its IEEE-754 bits in `evaluated_bits`, a null is `null`, and a string
constant (`inline string`, `astring`, `wstring` or `const char*`) is its literal
as written, quotes and escapes included, `FOLDED` with zero bits. A `RESIDUAL`
row, such as `sizeof(nuint) * 8`, carries the expression and zero bits. A `parameter` row's `default_value` uses the same text when the default is a constant
expression of a primitive type (`LIMIT` is `40`, `1 + 2` is `3`, an integer written for a `double` is
`3.0`); an enum member, a string, `null`, `default` and a source capture keep the text as written. `STATIC_FIELD` rows are
written for static fields and for the variables of a namespace, which were
previously written as `FIELD`. The physical table layout is unchanged, and a
reader of 1.3 ignores the added meaning.

Version 1.5 appends two columns to the `module` row, `natural_minimum_bytes` and
`natural_maximum_bytes`: the natural-width range, in bytes, that the producing
compilation assumed for `nint` and `nuint` (4 to 8 by default, `--natural-min`
and `--natural-max` to change it). A source interface records the range of its
compilation; the interface-only metadata of a package records zero in both,
which means no range was recorded. A reader of 1.4 or earlier never reads the
columns, and the reader of 1.5 accepts a `module` table without them (seven
columns, stride 40) and reports the range as not recorded. A consumer that
compares ranges treats a recorded range as the claim that the interface is
valid for every natural width within it.

Version 1.6 appends two columns to the `module` row, `interface_fingerprint` and `build_fingerprint`
(`STRING32` each, offsets 48 and 52, row stride 56, eleven columns). Each holds the SHA-256 value as 64 lowercase
hexadecimal characters, or an empty string when none is recorded. A project's build records the interface
fingerprint: the hash of the module name, the major version of this format and the canonical Camp source
projection of its `public` and `export` declarations (module loading contract, section 8). The canonical
projection leaves out documentation, bodies, internal declarations and source locations, orders the members of a
type by declaration key (fields keep the order that places them), and names a field no consumer may name by its
place, `_1`, `_2`, so renaming it, adding a method or moving a declaration to another file changes nothing. The
build fingerprint (section 9) is recorded by the build that reuses `.wir` files. A reader of 1.5 or earlier never
reads the columns, and the reader of 1.6 accepts a 1.5 `module` table (nine columns, stride 48) and reports both
fingerprints as not recorded.

Version 1.7 appends the relationship kind `ASCRIBED_TYPE` (below): the callable newtype that a function, method or
static member written with a `: Newtype` marker is ascribed to. A reader of 1.6 or earlier rejects the new kind.
It also appends the callable flag `ESCAPED_RESULT` (262144), set when the result is written `escaped`, so a consumer
that binds the projection takes the result as an escaped value (an allocator's `malloc` result needs it).
It appends the relationship kind `LIFETIME` (below): a `scoped` or `unscoped` lifetime written on a result or a
parameter, which a consumer's lifetime checking reads, so the projection writes it back. And it appends the type flag
`LATE_LENGTH` (4), set on a fixed array whose length a target settles. Such an array has `element_count` 0, like a
real zero-length array that ends a struct; the flag tells them apart, and a flagged array keeps the text of its
length in `type_spec`.
It appends the type flag `ASYNC_ERROR` (8), set on an async callable type written with a `thrown` slot: the type is stored
in its expanded form, where the completion `once void(R, E)` of `async void(thrown E)` and of `async E()` is the same, so
the projection needs the flag to write the type back as it was written.
It appends the parameter flag `RETAINED` (2048), set on the `within` parameter a class constructor writes as
`within this.name`: the object keeps the allocator in a field it generates. The parameter's `name` is the field's
name (`allocator` in `within this.allocator`), so the projection writes `within this.name` back and a consumer
checks the constructor and destructor against what the provider wrote. A reader of 1.6 or earlier never reads
the flag and sees a plain `within` parameter.

Version 1.8 appends one column to the `module` row, `requirement` (`STRING32`, offset 56, row stride 60, twelve
columns): the module requirement in canonical form (BUG-638 rule 9), the written `--requires` conditions and every
requirement implicit mode computed, simplified together. It is empty when the module requires nothing. The Camp
source projection prints it as a file-level `requires (EXPR);` before the first declaration, and the JSON view writes it
as the `require` member of the `module` object. A reader of 1.8 accepts a 1.7 `module` table (eleven columns, stride 56)
and reports no requirement; a reader of 1.7 or earlier never reads the column.

The reader's path for schema 1.0 to 1.4 (a `module` table of seven columns and stride 40, which the reader
validates against the shorter shape) has no test. The writer emits only the current table shape, so a 1.4
module table cannot be produced from the compiler; a test would have to assemble the whole metadata section
from bytes. That test has not been written.

Erased annotations remain in the canonical type closure and WIR mappings.
Viewer queries derive public boundary components; inaccessible annotations do
not become private declaration identities in those components. Pointer depth,
pointee constness, array lengths and reference modes remain part of the
contract. A viewer without visibility of V sees a hidden `void<V>` result as a
void result plus a trailing `void*` result-storage argument supplied after the
visible arguments, a hidden `void<V>` parameter as `void*` or `const void*`, and
a hidden integer carrier `C<V>` as its plain integer `C`. Visible annotations
stay `C<V>` and `void<V>`. Optionals hold a single layer; there is no erased
optional.
Package callable queries use the same projection as metadata queries.

## Compatibility

A major version change is required to remove a table or column, reuse a numeric
ID, change a column's physical type/reference target/nullability, reinterpret an
existing enum value or flag, weaken interface completeness, or change normalized
semantic meaning. A minor version may add a table, nullable/defaulted column,
enum value, flag, or index. Readers ignore compatible additions they do not use
and preserve the complete metadata section when performing a semantic
round-trip. Unknown required major versions are rejected before declaration
import.

An addition can still change what a consumer must do with a declaration. From
minor version 12 the generated `create` of a public class takes the allocator of
the allocation context, as `destroy` does, and the binding projection records
it as `@owningCreateAllocator`. A consumer cannot learn the shape of `create`
from an image of an older minor, so the Camp source projection of a class from
such an image fails with `SCHEMA_VERSION_UNSUPPORTED`: rebuild the module.

The `camp.api` set is required, preservable, documentation-bearing, and marked
as a complete dependency interface. `camp.wir-map` is preservable and may be
empty in a metadata-only native interface companion. A runtime-stripped image
must omit the complete-interface flag and is not a Camp dependency.

## Generic callable erasure

Camp generic callables have one WIR implementation for each declared callable
or compiler-defined implementation role. A representation constraint selects
that role's declared carrier; a void-represented parameter (the default when no
representation is written) receives runtime facts only through its declared
capability operands. Concrete
type arguments remain source/API facts for generic rows, constraints,
diagnostics, and structured `GENERIC_INSTANCE` type applications, but they do
not create callable rows, WIR bodies, or implementation-selection metadata.

Accordingly, this schema intentionally has no ordinary call-site-instantiation
or callable-implementation-sharing table. `camp.wir-map` associates the
generic declaration or implementation role directly with its single WIR body.

A void-represented `T` parameter is never an ordinary by-value input, even when
`sizeof(T)` or a `vtableof` witness is declared; it is transported only by an
explicit storage form (`in`, `out`, pointer, or view). `sizeof(T)` is a checked
copy obligation and supplies bytes/stride where an operation needs them.
Capability parameter rows use stable generated names:
`sizeof_T`, `typenameof_T`, and `vtableof_T_Interface`, constructed with the
same type-name contribution convention used by overload symbols.

Representation-constrained generic calls retain their source argument identity
but lower through the declaration's carrier. Equal-or-smaller compatible
primitive, enum-underlying, and value-newtype representations reuse that one
body; pointer representations are confined to the native-size carriers.

Every `REF32` below is a typed reference to the named table. A nullable
reference uses the physical null bitmap and zero storage. `STRING32` values are
normalized UTF-8. Flags and enum-valued `U32` columns use the stable values from
the corresponding Camp schema enum; unknown values introduced by a compatible
minor version are retained and ignored unless required for the requested view.
Within each table, column IDs are one-based in the exact order listed below.
Index IDs are likewise one-based within their table.

## Stable declaration identity

`CampDeclarationKey` is the pair `(key_module, key_declaration)`. Each component
is a nonzero FNV-1a 64-bit hash using offset `14695981039346656037`, prime
`1099511628211`, UTF-8 text bytes, a single `0xFF` separator byte, and
little-endian four-byte enum values.

The module component hashes `"camp.module"`, a separator, and the canonical
module identity. The declaration component begins with `"camp.declaration"`
and appends, from outermost to innermost, a separator, the declaration-kind
value, a separator, and the source name for every component in the owner chain,
except that the last component of an authored constructor is `create` and that
of an authored destructor is `destroy`, in place of the owner's name the source
spells (a type may declare both, and the compiler rejects a method of either
name beside them). An overload then appends a separator and its normalized
callable selector. If the declaration or any owner is file-private, it appends
a separator and the normalized logical source path. A declaration with the
`GENERATED` flag finally appends a separator and the text `camp.generated`, so
an authored declaration and a generated one (such as the `create` and `destroy`
helpers of a constructor and destructor) never share a key. A computed zero
component is stored as one. The rows in `camp.api` keep the owner's name as the
declaration name of a constructor or destructor.

Module versions, source positions, physical row IDs, emission order, and WIR
entity IDs do not participate. Moving a public declaration between files or
re-emitting it therefore preserves its key. Moving a file-private declaration
changes its key because the logical file is part of that declaration's scope.

## Version-1 numeric vocabulary

The following values are part of the schema contract. Names within one cell are
listed in ascending numeric order beginning at zero unless an explicit value is
shown.

| Use | Stable values |
|---|---|
| Declaration kind | `NONE`, `NAMESPACE`, `IMPORT`, `ALIAS`, `STRUCT`, `CLASS`, `INTERFACE`, `ENUM`, `NEWTYPE`, `PARAMS_TYPE`, `MEMBER`, `OVERLOAD`, `ENUM_VALUE`, `GENERIC_PARAMETER`, `EXPORT_PROJECTION` |
| Visibility | `FILE_PRIVATE`, `INTERNAL`, `PUBLIC`, `EXPORT` |
| Type kind | `NONE`, `ERROR`, `VOID`, `PRIMITIVE`, `POINTER`, `ARRAY`, `FIXED_ARRAY`, `FUNCTION`, `RAW_FUNCTION_POINTER`, `DELEGATE`, `ONCE`, `ASYNC`, `ITERATOR`, `OPTIONAL`, `PARAMS`, `MATERIALIZED`, `THROWN`, `STRUCT`, `CLASS`, `INTERFACE`, `ENUM`, `GENERIC_PARAMETER`, `GENERIC_INSTANCE`, `ALIAS`, `QUALIFIED` |
| Primitive kind | `NONE`, `SBYTE`, `BYTE`, `SHORT`, `USHORT`, `INT`, `UINT`, `LONG`, `ULONG`, `NINT`, `NUINT`, `FLOAT`, `DOUBLE`, `BOOL`, `CHAR`, `WCHAR`, `UCHAR`, `ACHAR`, `UNTYPED` |
| Callable kind | `NONE`, `FUNCTION`, `METHOD`, `CONSTRUCTOR`, `DESTRUCTOR` |
| Parameter kind | `VALUE`, `THIS`, `WITHIN`, `SIZEOF`, `TYPENAMEOF`, `VTABLEOF` |
| Source capture | `NONE`, `CALLER_SOURCE_LINE`, `CALLER_SOURCE_FILE`, `CALLER_PROPERTY_NAME`, `CALLER_FUNCTION_NAME`, `CALLER_QUALIFIED_NAME`, `SOURCE_OF` |
| Property kind | `NONE`, `GETTER`, `SETTER`, `INDEXER_GETTER`, `INDEXER_SETTER` |
| Generic constraint (representation) | `NONE`, `VOID` (1), `INTEGER` (3), `NATURAL` (4); values 2 and 5 are retired |
| Layout status | `UNKNOWN`, `AVAILABLE`, `UNSIZED`, `INVALID` |
| Relationship kind | `BASE_TYPE`, `INTERFACE`, `IMPLEMENTED_SLOT`, `EXTENSION_TARGET`, `ALIAS_CHOICE`, `SOURCE_REFERENCE`, `ASCRIBED_TYPE`, `LIFETIME` |
| Value kind | `FIELD`, `STATIC_FIELD`, `INLINE_CONSTANT`, `ENUM_VALUE`, `LATE_CONSTANT`, `ALIAS_SPEC` |
| Type-component role | `STRUCTURAL`, `GENERIC_ARGUMENT`, `CALLABLE_PARAMETER` |
| Projection kind | `DECLARATION`, `MEMBER`, `BASE_TYPE`, `INTERFACE` |
| Attribute argument | `NONE`, `POSITIONAL`, `NAMED`, `SYMBOL` |
| Test skip state | `NONE`, `SKIPPED`, `DISABLED` |
| Condition kind | `TRUE`, `FALSE`, `ATOM`, `NOT`, `AND`, `OR`, `XOR` |
| Condition role | `AVAILABILITY`, `DECLARED_DEFAULT`, `CONFIGURED_VALUE`, `ABSTRACT_REQUIREMENT` |
| Documentation kind | `SUMMARY`, `REMARKS`, `RETURNS`, `PARAMETER`, `TYPE_PARAMETER`, `EXCEPTION`, `EXAMPLE`, `CATEGORY`, `OVERLOAD`, `DEPRECATION`, `SEE`, `SYMBOL_LINK`, `PLACEHOLDER` |
| Owner kind | `DECLARATION`, `CALLABLE`, `PARAMETER`, `GENERIC` |
| WIR role | `IMPLEMENTATION_FUNCTION`, `LIFECYCLE_OPERATION`, `INTERFACE_TABLE`, `INTERFACE_SLOT`, `LOGICAL_EXPORT`, `GLOBAL_STORAGE`, `ABI_COMPONENT`, `TEST_ENTRY`, `COVERAGE_REGION`, `SEQUENCE_POINT`, `EVALUATOR_ROOT`, `STATE_MACHINE_PIECE` |
| WIR origin kind | `SOURCE_DECLARATION`, `ABI_EXPANSION`, `GENERATED_EXPANSION`, `LOWERING` |
| Debug role | `SEQUENCE_POINT`, `LEXICAL_SCOPE`, `VARIABLE` |

Stable bit sets are: type qualifiers `CONST=1`, `VOLATILE=2`; declaration flags
`GENERATED=1`, `STATIC=2`, `EXTERN=4`, `TEST=8`, `ABSTRACT=16`, `VIRTUAL=32`,
`SEALED=64`, `ESCAPED=128`, `SHADOW=256`; callable flags `STATIC=1`, `EXTERN=2`,
`ASYNC=4`, `ITERATOR=8`, `TEST=16`, `ABSTRACT=32`, `VIRTUAL=64`, `OVERRIDE=128`,
`SEALED=256`, `PREP_RESULT=512`; parameter flags `IN=1`, `OUT=2`, `THROWN=4`,
`UPON=8`, `PREP=16`, `OVERLOAD=32`, `ESCAPED=1024`, `RETAINED=2048`; type flags `FIXED_STORAGE=1`,
`ESCAPED_STORAGE=2`, `LATE_LENGTH=4`, `ASYNC_ERROR=8`; and participation flags `SOURCE=1`, `EXPANDED_ABI=2`,
`PUBLIC=4`, `INTERNAL=8`, `ALL=16`, `TEST=32`, `DOCUMENTATION=64`.

## `camp.api` tables

| ID | Table | Columns |
|---|---|---|
| `0x1001` | `module` | `identity STRING32`, `version STRING32`, `flags U32`, `language_capabilities U32`, `runtime_capabilities U32`, `semantic_fingerprint U64`, `source_interface_complete BOOL`, `natural_minimum_bytes U32`, `natural_maximum_bytes U32`, `interface_fingerprint STRING32`, `build_fingerprint STRING32`, `requirement STRING32` |
| `0x1002` | `dependency` | `identity STRING32`, `version_range STRING32`, `api_fingerprint U64`, `flags U32` |
| `0x1003` | `file` | `logical_id U32`, `path STRING32`, `namespace STRING32`, `default_condition REF32? -> condition`, `flags U32` |
| `0x1004` | `declaration` | `key_module U64`, `key_declaration U64`, `owner REF32? -> declaration`, `file REF32 -> file`, `kind U32`, `visibility U32`, `flags U32`, `availability REF32? -> condition`, `name STRING32`, `source_start U32`, `source_length U32`, `participation U32` |
| `0x1005` | `type` | `declaration REF32? -> declaration`, `kind U32`, `primitive U32`, `qualifiers U32`, `related_type REF32? -> type`, `element_count U32`, `component_start U32`, `component_count U32`, `generic_arity U32`, `flags U32`, `name STRING32`, `type_spec STRING32`, `call_spec STRING32`, `source_spelling STRING32` |
| `0x1006` | `type_component` | `owner REF32 -> type`, `ordinal U32`, `type REF32 -> type`, `role U32` |
| `0x1007` | `relationship` | `source_declaration REF32? -> declaration`, `source_type REF32? -> type`, `target_declaration REF32? -> declaration`, `target_type REF32? -> type`, `kind U32`, `visibility U32`, `availability REF32? -> condition`, `ordinal U32`, `flags U32` |
| `0x1008` | `value` | `declaration REF32? -> declaration`, `owner_type REF32? -> type`, `type REF32 -> type`, `kind U32`, `flags U32`, `name STRING32`, `source_value STRING32`, `evaluated_bits U64`, `availability REF32? -> condition`, `ordinal U32` |
| `0x1009` | `callable` | `declaration REF32 -> declaration`, `owner REF32? -> declaration`, `kind U32`, `flags U32`, `result_type REF32 -> type`, `parameter_count U32`, `generic_count U32`, `property_kind U32`, `overload_ordinal I32`, `source_name STRING32`, `invoker_name STRING32`, `callable_name STRING32`, `property_name STRING32`, `call_spec STRING32` |
| `0x100A` | `parameter` | `callable REF32 -> callable`, `ordinal U32`, `kind U32`, `flags U32`, `type REF32? -> type`, `capability_type REF32? -> type`, `name STRING32`, `default_value STRING32`, `source_capture U32`, `source_capture_argument STRING32`, `source_start U32`, `source_length U32` |
| `0x100B` | `generic` | `owner_kind U32`, `owner_declaration REF32? -> declaration`, `owner_callable REF32? -> callable`, `ordinal U32`, `type REF32 -> type`, `constraint U32`, `interface_type REF32? -> type`, `representation U32`, `name STRING32`, `flags U32` |
| `0x100C` | `projection` | `source REF32 -> declaration`, `projected_owner REF32? -> declaration`, `kind U32`, `flags U32`, `name STRING32`, `availability REF32? -> condition`, `ordinal U32`, `target_external_reference REF32? -> external_reference` |
| `0x100D` | `condition` | `kind U32`, `left REF32? -> condition`, `right REF32? -> condition`, `atom STRING32`, `role U32`, `scope U32`, `provenance STRING32`, `documentation STRING32`, `flags U32` |
| `0x100E` | `attribute` | `owner_kind U32`, `owner_declaration REF32? -> declaration`, `owner_callable REF32? -> callable`, `owner_parameter REF32? -> parameter`, `ordinal U32`, `name STRING32`, `argument_kind U32`, `argument_name STRING32`, `argument_type REF32? -> type`, `value STRING32`, `symbol REF32? -> declaration`, `flags U32` |
| `0x100F` | `documentation` | `owner_kind U32`, `owner_declaration REF32? -> declaration`, `owner_callable REF32? -> callable`, `owner_parameter REF32? -> parameter`, `owner_generic REF32? -> generic`, `kind U32`, `ordinal U32`, `name STRING32`, `text STRING32`, `target REF32? -> declaration`, `flags U32` |
| `0x1010` | `external_reference` | `module_key U64`, `declaration_key U64`, `kind U32`, `name STRING32`, `type_closure_root REF32? -> type`, `availability REF32? -> condition`, `flags U32` |
| `0x1011` | `test` | `declaration REF32 -> declaration`, `callable REF32 -> callable`, `name STRING32`, `summary STRING32`, `skip_state U32`, `runner_valid BOOL`, `body_present BOOL`, `source_start U32`, `source_length U32` |
| `0x1012` | `layout` | `type REF32 -> type`, `availability REF32? -> condition`, `status U32`, `byte_size U64`, `byte_alignment U32`, `field_count U32`, `flags U32` |
| `0x1013` | `expansion` | `declaration REF32 -> declaration`, `source_origin REF32 -> declaration`, `origin U32`, `addressability U32`, `view U32`, `serialization U32`, `collision_domains U32`, `availability REF32? -> condition`, `recipe_version U32`, `native_name STRING32` |

The `dependency` table contains both package requirements and shared WIR module
dependencies. `SHARED_MODULE_DEPENDENCY = 0x80000000` identifies a shared module
row. Its `identity` is the logical module name, its `version_range` is empty,
and its `api_fingerprint` is zero. The saved WIR loader uses the flag to load the
provider in its own shared scope. Package resolvers skip these rows. Rows with
the bit clear retain the existing package requirement fields and semantics.

`type.component_start` is a zero-based offset into `type_component`; all actual
metadata row references remain one-based. The selected range must contain rows
whose `owner` and `ordinal` agree with the enclosing type and range position.

The `declaration` table has a required unique index named `by_logical_key` over
`(key_module, key_declaration)`. Its leading key is a stable prehash, but equality
always compares both 64-bit components. Additional owner/name and specialized
indexes may be added compatibly.

`participation` derives source, expanded-Camp, expanded-ABI, public, internal,
all, test, and documentation views from this one superset. Compiler-created
declarations that Camp can name or call receive declaration rows; implementation
artifacts remain associated with their cause only in `camp.wir-map`.

| Requested view | Required participation bit |
|---|---|
| Source declarations | `SOURCE` |
| Expanded Camp declarations | `EXPANDED_CAMP` |
| Expanded source ABI | `EXPANDED_ABI` |
| Public package API | `PUBLIC` |
| Same-module API | `INTERNAL` |
| Complete analysis model | `ALL` |
| Test discovery | `TEST` |
| Documentation | `DOCUMENTATION` |

Consumers filter the same declaration rows and then follow typed references to
the shared type/member/condition/documentation records. They do not decode a
second view-specific model.

Each declaration with the `GENERATED` flag has exactly one `expansion` row;
authored declarations have none. The row preserves the originating declaration,
independent Camp/ABI addressability, semantic view, serialization recipe,
collision domains, normalized availability, and canonical native/callable name.
Consumers must use these serialized facts rather than reconstructing generated
names locally. A generated row is ordinary Camp lookup material only when its
`addressability` contains `CAMP_LOOKUP`.

The originating declaration of an `expansion` row is always an authored
declaration. A helper of a generated type, such as the `create` of an iterator
state, names the declaration that produced the type and not the type itself.

An exported `struct iter` or `class iter` yields the state type `<name>Iter`, its
`next`, `destroy` and `op_iter` members, and the private state fields, each a
generated row that originates at the generator and inherits its availability.
Their default native names extend the generator's native name: `Lib_range`
produces `Lib_rangeIter`, `Lib_rangeIter_next`, `Lib_rangeIter_destroy` and
`Lib_rangeIter_op_iter`, and the `counts` generator of `Owner` in namespace `Lib` produces `LibOwner_countsIter`. The state
fields are ABI-only: a retained `void<Private>*` field is `void*` in a view that
cannot see `Private`, and a `stackalloc` local is never part of the state.

## `camp.wir-map` tables

| ID | Table | Columns |
|---|---|---|
| `0x2001` | `entity` | `declaration REF32 -> declaration`, `role U32`, `availability REF32? -> condition`, `wir_type WIR_REF32?`, `wir_function WIR_REF32?`, `wir_global WIR_REF32?`, `wir_import WIR_REF32?`, `wir_export WIR_REF32?`, `origin REF32? -> origin`, `ordinal U32`, `flags U32` |
| `0x2002` | `origin` | `declaration REF32? -> declaration`, `parent REF32? -> origin`, `kind U32`, `file REF32? -> file`, `source_start U32`, `source_length U32`, `code_version U32`, `flags U32` |
| `0x2003` | `debug_location` | `entity REF32 -> entity`, `origin REF32? -> origin`, `portable_pc U32`, `source_start U32`, `source_length U32`, `scope U32`, `variable U32`, `role U32`, `flags U32` |

Each `entity` row sets exactly one nullable WIR-entity column. The column's
physical domain supplies Waystone's ordinary structural range validation.
Camp additionally validates the declared role, source association, origin chain,
and availability relationship.

### The source mapping of a module's code

A module image that carries code (the module `.wir` a build writes) also records where each instruction came from, so a
module read from disk has its source mapping without the build that made it (B10D.7). The compiler writes:

- one `entity` row of role `IMPLEMENTATION_FUNCTION` for each emitted function that has source, with `wir_function` set to
  the function and `declaration` set to the declaration the function implements (the nearest enclosing declaration that has a
  row, for a function the image does not describe, such as a lambda's body);
- one `origin` row of kind `SOURCE_DECLARATION` for each document the code comes from, whose `file` names the document;
- one `debug_location` row of role `SEQUENCE_POINT` wherever the source span of a function changes: its `entity` is the
  function, `portable_pc` is the first instruction the span covers, and `source_start`/`source_length` select the span in
  the document of `origin`. The source of an instruction is the span of the last row of its function at or before it. A row
  with no `origin` and an empty span ends the mapping (the instructions that follow have no source).

`scope`, `variable` and the other roles stay unwritten: locals, scopes and types come from the build itself. The rows are
not part of the interface fingerprint, and a metadata-only image (no code) has no such rows. A reader that does not know
the tables ignores them; `CampMetadataReader.debugLocationAt` reads one row with its file path and span.

## `camp.flags` tables

`camp.flags` (set tag `0x43464C47`, major 1, minor 0, preservable) records the project flags a build was made with, and the
values it configured, so a loader can check and settle them without the build graph. It holds one table and is written
by the Camp compiler; a module built without flags has an empty table.

| ID | Table | Columns |
|---|---|---|
| `0x3001` | `flag` | `name STRING32`, `default_formula STRING32`, `configured_formula STRING32`, `active_formula STRING32`, `declaring_module STRING32`, `configuring_module STRING32`, `flags U32`, `ordinal U32` |

Rows are in declaration order, and `ordinal` is the row's index. The three formulas are text in one spelling: `true`,
`false`, an atom (a flag name), `!x`, `(a && b)`, `(a || b)` and `(a ^ b)`. `default_formula` is the declared default;
`configured_formula` is the configured value, empty when no `configure` named the flag (and then `configuring_module` is
empty too); `active_formula` is the formula the build resolved. The image's conditions name the flag, which the image
defines by that formula as a defined fact (`predicates-v1.md`), except for a flag with bit 1 below, which is
substituted. A module that configures another module's flag records a row for it too. Bit 0
of `flags` (`CAMP_FLAGS_CONFIGURED`) is set when a configuration named the flag. Bit 1 (`CAMP_FLAGS_FOLDED`) is set
when the flag chose a type or a length as the module was compiled, so the module's code holds its value. Bit 2
(`CAMP_FLAGS_FIXED`) is set when the declaring module configures the flag itself. A C tree written from the image refuses
a definition of a flag with either bit. `declaring_module` and `configuring_module` are module names, which the loader
uses to report a duplicate flag by the modules involved.

The interface fingerprint includes the rows, so changing a flag's value changes the fingerprint of a module that records
it. A reader accepts an image with no `camp.flags` set.

## `camp.package` tables

`camp.package` (set tag `0x43504B47`, major 1, minor 0, preservable) makes an image a **package**: it holds the manifest a restore, a verify and a `--use` read, so a package is one
`.wir` and nothing else. It is written only by `campc package`; a module built any other way has no such set, and a reader
accepts an image without it (the image is then a module, not a package).

| ID | Table | Columns |
|---|---|---|
| `0x5001` | `package` | `name STRING32`, `version STRING32`, `identity STRING32`, `description STRING32`, `license STRING32`, `source_url STRING32`, `producer STRING32`, `camp_language U32`, `ordinal U32` |
| `0x5002` | `use` | `reference STRING32`, `ordinal U32` |

`package` has exactly one row. `identity` is the 32 lowercase hexadecimal digits of the package identity, `producer` is the
tool and its version (`campc/<version>`), and `camp_language` is the Camp language major the package was built for. The
`camp.api` schema major and the WIR format major of a package are those of the image itself, so the manifest never repeats
them. `use` has one row per `--use` line of the project's build file, in file order, each as written (`NAME`, `NAME@REQUEST`
and an optional `:static`, `:shared` or `:api` suffix); `ordinal` is the row's index. The rows are not part of the interface
fingerprint, but the image's content hash covers them, so a changed manifest is a changed package file.

## `camp.entry` table

`camp.entry` (set tag `0x43454E54`, major 1, minor 0, preservable) records the selected
entry of an ordinary portable program. The compiler omits it from libraries, packages,
metadata-only images and test harnesses. It does not contribute to the public API fingerprint.

The `entry` table (tag `0x2101`) has exactly one row with two non-null cells.

| Column | Physical type | Meaning |
|---|---|---|
| `function` | `WIR_REF32` (`FUNCTION`) | Nonzero ID of a function defined in this image. |
| `arguments` | `U32` | `0` for no source parameters or `1` for one `string[]` parameter. |

The runner validates a nonvariadic function returning WIR `i32` or `void`. Form `0` requires
no WIR parameters. Form `1` requires a pointer and a native unsigned length, in that order.
A program image without this record needs to be rebuilt before it can run.

## Representative WIRS shape

WIRS represents metadata as exact physical records, so the hexadecimal bytes,
not comments, are authoritative. This abridged shape shows the records a
disassembler emits for the two Camp sets; omitted table, column, row, string,
and index records follow the same form.

```wirs
metadata begin
metadata-set 1 offset <offset> hex <camp.api set record>
metadata-table 4100 owner 1 offset <offset> hex <declaration table record>
metadata-column 1 owner 4100 type <U64> offset <offset> hex <key_module column>
metadata-column 2 owner 4100 type <U64> offset <offset> hex <key_declaration column>
metadata-row 4100 owner 1 offset <offset> hex <declaration row bytes>
metadata-index 1 owner 4100 offset <offset> hex <by_logical_key index>
metadata-set 2 offset <offset> hex <camp.wir-map set record>
metadata-table 8193 owner 2 offset <offset> hex <entity table record>
metadata end
```

This is a structural excerpt, not directly assemblable input: canonical WIRS
contains concrete offsets and complete lowercase hexadecimal records. Decimal
4100 and 8193 are table IDs `0x1004` and `0x2001`.

## Representative mapped lookup

A dependency reader locates set `0x43415049`, table `0x1004`, and index 1. It
constructs a two-component key from the stable declaration key and calls the
generic sorted index's allocation-free `equalRange`. The resulting row is read
in place from the verified WIR bytes; the lookup does not parse JSON, generated
headers, or materialize every declaration.

In pseudocode:

```text
metadata = verifyAndMapWir(image)
index = metadata.findIndex(0x1004, 1)
key = [U64(key_module), U64(key_declaration)]
(first, count) = index.equalRange(metadata, key)
require count == 1
row = metadata.findTable(0x43415049, 0x1004).row(index.rowIdAt(first))
```

The returned table, index, and row are borrowed views over the verified image.
No declaration collection is allocated by this operation.

## Compatibility, conformance, and JSON

A Camp dependency reader verifies the WIR container, both required schema sets,
the supported major versions, known column shapes, reference closure, and the
complete-interface marker before returning a queryable reader. Compatible
unknown tables and columns remain part of the immutable metadata section and
are ignored by readers that do not understand them. A package loader performs
lock, content-hash, language/runtime capability, and dependency-closure checks
before it exposes this reader.

API conformance joins public declarations by the two-part logical key. It
reports deterministic added, removed, changed-symbol, changed-signature,
changed-condition, changed-documentation, and changed-value records. Conditions
and docs are policy-controlled; semantic string content is compared
independently of string pool numbering. A changed-value record means that a
declaration's value rows differ in kind, flags, name, canonical value text, or,
for a folded value, its bits. A residual value is its expression, because its
bits belong to one target. A folded value written another way, such as `4 * 10`
for `40`, does not differ.

A fingerprint never contains a row identifier. A type is hashed by its structure and, for a type that
names a declaration, by that declaration's key; a referenced declaration is hashed by its key; a
condition by its structure and atoms; the attributes of an owner as a set. The numbering of the rest of
the image, and source positions, cannot change a declaration's fingerprint, so an image can be compared
with another that holds more or other declarations. With the source projection policy only the
declarations the projection prints at its level are compared, and the `extern` flag and the
`@awaitwith` and `@noawait` attributes, which the printed form omits, are ignored. The compared
availability is the declaration's own, not that of its relationships.

An attribute written on a parameter is an `attribute` row owned by that parameter (`owner_kind`
`PARAMETER`, `owner_parameter`), and one written on a callable or declaration is owned by it. A
declaration owns the attributes written on a type, alias, enum member, field or constant.

Relationship rows record these facts of a written declaration, all of them within version 1.4:

- `BASE_TYPE`: `source_type` is a class or interface and `target_type` its base class or base interface,
  base class first.
- `INTERFACE`: a concrete type and an interface it lists.
- `IMPLEMENTED_SLOT`: `source_declaration` is a method written with an `: Interface` marker,
  `target_declaration` the interface member the marker selects and `target_type` the interface type the
  marker names.
An export projection's `target_external_reference` (version 1.9) names the resolved producer declaration. The
external-reference row carries the producer module and declaration keys, its kind, and its qualified spelling.
A consumer checks those keys when it binds the projected declaration; a selected native companion retains the
referenced row. A spelling alone is not the declaration's identity.

- `SOURCE_REFERENCE`: a declaration whose written form names something else. With `target_declaration`, it is
  the function an interface method runs when an implementer omits it. With only `target_type`, it is the
  type E of a generator written `iter(T, thrown E)`.
- `ASCRIBED_TYPE` (version 1.7): `source_declaration` is a function, method or static member written with a
  `: Newtype` marker that names a callable newtype, and `target_type` that newtype. The projection writes the
  marker after the parameter list.
- `LIFETIME` (version 1.7): `source_declaration` is a callable that writes a `scoped` or `unscoped` lifetime,
  and `ordinal` says where: 0 is the result, and a larger number is the one-based position of the parameter in the
  written list. The low byte of `flags` is the lifetime (`SCOPED=1`, `UNSCOPED=2`) and the bits from 8 up are the
  anchor of this row: 0 when the lifetime names none, a one-based parameter position, or 33 for the receiver
  (`this`). A lifetime with several anchors has one row for each, in written order. An `escaped` lifetime has no
  row: it is the callable flag `ESCAPED_RESULT` or the parameter flag `ESCAPED`. The projection writes
  `scoped(text)`, `unscoped(first, second)` and `scoped(this)` in front of the type. `@noawait` and `@awaitwith`
  are not carried: a projection has no bodies, and the rules refuse them on a declaration without one.
- `ALIAS_CHOICE`: an alternative of an alias. One guarded by a configuration requirement carries it as
  `availability`, a condition row of kind `ATOM` whose atom is the whole normalized requirement text.
  An alternative that names another alias has it as `target_type`. One that spells a specifier (`_stdcall`)
  has `target_type` null and a `value` row of kind `ALIAS_SPEC` (5): `owner_type` is the alias, `evaluated_bits`
  is the `ordinal` of the relationship it completes, and `source_value` is the spelling. The row has no
  declaration, so it is no member of a declaration; a reader of 1.7 without the kind rejects the table.
- `CALLABLE_LIFETIME` (version 1.10): `source_type` owns a lifetime of a concrete `fn`, `delegate` or
  `once` type. The declaration and target references are null. `ordinal` is 0 for the result or the
  one-based parameter position. The low byte of `flags` is `SCOPED=1`, `UNSCOPED=2` or `ESCAPED=3`;
  bits 8–31 hold a one-based input position, zero for no anchor, or `0xFFFFFF` for the stored context
  (`this`, only on `delegate` and `once`). Each member of an anchor union has one row. `escaped`
  has one row with no anchor. Parameter names do not affect identity; they are carried per use by
  `qualifier_source` rows (see Callable parameter names). Images carrying
  these rows mark the owning type with `CALLABLE_LIFETIME=16` and require minor version 10;
  older readers that verify row semantics reject the unknown type flag or relationship kind.
  Readers that skip row verification can ignore these additive rows; their source projections
  do not preserve the callable's lifetime constraints. The declaration-owned
  `LIFETIME` rows and escaped declaration flags retain their existing meaning.

### Documentation rows

Doc comments (`///` lines or a `/** */` comment) become `documentation` rows owned by the declaration the
comment documents: `owner_callable` for a function, method, constructor or destructor, `owner_declaration`
for any other declaration. A comment documents the declaration that starts at the next token; it may sit above
a `requires` line, and an ordinary comment between the two detaches it.

- Plain text is the `SUMMARY`. A line `@name text` starts a record of that kind: `@remarks`, `@returns`,
  `@example`, `@see`, `@deprecated`, `@overload` and `@category` (kinds `REMARKS`, `RETURNS`, `EXAMPLE`, `SEE`,
  `DEPRECATION`, `OVERLOAD`, `CATEGORY`). Any other `@name` is the error `SEMANTIC_UNKNOWN_DOC_ATTRIBUTE`.
- A line `- name: text` documents a child. A parameter or generic parameter of the documented callable or type
  gives a `PARAMETER` or `TYPE_PARAMETER` row of the owner with the child's `name`. A member or enum value of
  the documented type gives an ordinary row owned by that member, so `- NORTH: @remarks ...` is a `REMARKS`
  row of `NORTH`. A name that matches none of these is `SEMANTIC_UNRESOLVED_DOC_TARGET`.
- The `text` is normalized: lines of a paragraph join with a space, a blank line is the paragraph break `\n\n`,
  the lines of a fenced block keep their line breaks, and the text is trimmed. A link `[Name]` is written `%s`
  and a percent sign `%%`; code spans and fenced blocks are literal. Each `%s` has a `SYMBOL_LINK` row after
  its record, in placeholder order: `name` is the link as written and `target` the declaration it names, or
  null when it names a parameter or generic parameter. A link that
  names nothing is `SEMANTIC_UNRESOLVED_DOC_LINK`.
- An owner's rows are in one canonical order, whatever order the comment was written in: summary, remarks,
  generic parameters, parameters, returns, examples, category, overload, deprecation, then see, each record
  followed by its link rows. `ordinal` counts the owner's rows from zero.

A documentation attribute written directly on a declaration or callable (`@summary("...")`, `@remarks`,
`@returns`, `@example`, `@see`, `@deprecated`, `@overload`, `@category`) is the same fact as the comment line
`@name text`: it gives the same documentation row, link rules included, and no `attribute` row. An attribute
written on a parameter stays an `attribute` row, and an attribute with no argument is a row only for
`@deprecated`.

Every top-level declaration has at most one effective `CATEGORY` row, which carries no flag whether it was
written or inherited: its own category (comment or attribute), else, for a `this` extension function or an
out-of-scope static member, the category of the extended type (its own, else the default of the file that declares
it), else the default of the declaring file. The default of a file is a standalone `@category("name");` written
after the prelude. A nested declaration (a member, field, enum value or parameter) never inherits; one that
states a category keeps its row. The members of a `static class` are nested.

The file default is validated: a `@category` that is not written with exactly one string literal argument is
`SEMANTIC_FILE_DEFAULT_ARGUMENT`, a second one is `SEMANTIC_FILE_DEFAULT_DUPLICATE`, and file metadata written after
the first declaration is `SEMANTIC_FILE_DEFAULT_PLACEMENT`; all three are errors.

Two placements are warnings and leave the rows as written: an `@overload` on more than one declaration of an
overload group warns at each of them (`SEMANTIC_DUPLICATE_OVERLOAD_DOC`), and an `@category` on a declaration that
is not top-level, including a parameter, warns at the comment or attribute (`SEMANTIC_CATEGORY_NOT_TOP_LEVEL`).
Both spellings are checked.

A class declaration records `SEALED`, `ABSTRACT`, `VIRTUAL`, `SHADOW` and `EXTERN` as written. `STATIC` on a
class declaration marks a `static class` container, which is not a type. The callable flag `CLASS_ITERATOR`
(65536) marks a `class iter` factory; a `struct iter` factory has `ITERATOR` alone.

The Camp-oriented JSON writer is an explicit transactional streaming operation
over verified metadata. It produces stable declaration keys and caller-facing
names and enforces row and byte bounds. Generic inspection uses Waystone's
schema-neutral JSON writer instead, including set/table selection and bounded
reference expansion. Neither JSON representation is a compiler input.

The Camp source projection is a second explicit streaming operation over verified metadata. It
prints the declarations of the `PUBLIC` view, or only the exported ones, as Camp source that
parses again. It is a requested projection, never a dependency input.
