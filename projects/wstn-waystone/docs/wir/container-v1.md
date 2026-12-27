# WIR Container v1 Contract

WIR v1 retains the eight-byte `WSTN` magic, little-endian encoding, a 92-byte
header, and 40-byte section-directory entries. Entity identifiers are unsigned
32-bit values; zero is reserved wherever an entity domain permits a null ID.
Container offsets and lengths are unsigned 64-bit values. Readers on hosts that
cannot address a declared range must return a resource-limit status before
forming a native pointer.

Producer order is the canonical v1 section order. Padding is zero. The 32-byte
content hash is SHA-256 over the complete image with bytes 60–91 treated as
zero, together with the payload of the optional fixed-size `BUILD_RECORD` section below.
The flags field, directory, padding, and all other section bytes remain in the
hash domain. This producer and both reader paths use format 0.17. Other format versions are rejected;
there is no compatibility reader for the former inline function-signature records or build-record-free hash domain. An unknown
required feature or required section, or a record size a section's kind does not
allow, rejects the image; an unknown optional section is ignored by an
execution-only reader and retained by a future preservation-capable reader.

## Header and directory

| Header offset | Width | Field |
|---:|---:|---|
| 0 | 8 | `WSTN\r\n\x1A\n` magic |
| 8 | 2 | major version |
| 10 | 2 | minor version |
| 12 | 4 | header size |
| 16 | 4 | flags; bit 0 means content hash valid; bit 1 means metadata-only |
| 20 | 8 | complete file size |
| 28 | 8 | section-directory offset |
| 36 | 4 | section count |
| 40 | 4 | semantic-profile ID |
| 44 | 16 | producer UUID |
| 60 | 32 | SHA-256 content hash |

Each 40-byte directory entry is kind `u32`, flags `u32`, offset `u64`, byte
size `u64`, entry count `u32`, entry size `u32`, alignment `u32`, and reserved
`u32`. Directory arithmetic and every `offset + size` relation are validated
without wrapping before a pointer or source read is formed.

`readWirImage` and `WirBufferedReader.validate` read container structure without re-hashing by default.
Their explicit content-hash option performs that check when requested. `copyWirContentHash` and
`copyWirContentHashText` return the identity stored by the producer. Explicit verifier entry points check
contents; ordinary Camp commands trust stored identities and request full checks with `--verify`.

## Standard section and feature vocabulary

Section values 1–29 are: `STRINGS`, `FILES`, `SEMANTIC_PROFILE`, `EXTENSIONS`,
`TYPES`, `FIELDS`, `CONST_LITERALS`, `CONST_EXPR`, `CONSTRAINTS`, `RODATA`,
`GLOBALS`, `INITIALIZERS`, `FUNCTIONS`, `REG_TYPES`, `LOCAL_OBJECTS`,
`REF_TABLES`, `CALLSITES`, `SWITCHES`, `CODE`, `IMPORTS`, `EXPORTS`,
`DEBUG_LINES`, `DEBUG_SCOPES`, `DEBUG_LOCATIONS`, `FEATURES`,
`FUNCTION_SIGNATURES`, `METADATA_TABLES`, `PREDICATES`, and `CONDITIONS`, in that exact order.
Zero means no section. Features are zero `NONE`, 1 `LARGE_IDS_64` (recognized
but not currently emitted), 2 `OPTIONAL_DEBUG`, 3 `METADATA_TABLES`, 4 `PREDICATES`,
5 `CONDITIONS`, 6 `LOGGING`, and 7 `CONDITIONAL_CALL_CONVENTIONS`.

`FILES` (kind 2) and `ORIGINS` (kind 33, optional and ignorable) record the
source file and producing module of types, globals and functions, as defined by
[origins-v1.md](origins-v1.md). Kinds 30–32 are `MATERIALIZATION`,
`WIDE_DESCRIPTORS` and `CONSTRAINT_ORIGINS`. A `WIDE_DESCRIPTORS` record is 20 bytes: id (4), function (4), kind (1), a reserved byte, the three register operands as `u16` at offsets 10, 12 and 14, and the entity (4) at offset 16. A callsite record is 24 bytes, with the first argument register as `u16` at offset 8, the argument count at offset 10, the result register as `u16` at offset 20 and the pointer register as `u16` at offset 22.

`BUILD_RECORD` is kind 35. It is optional and nonsemantic: exactly one 192-byte
entry, entry size 192, flags `OPTIONAL_UNKNOWN_IGNORABLE` (8), reserved zero.
Its aligned payload must follow the directory and overlap no other section.
The payload bytes hash as zero, so replacing build facts changes neither the
program's content identity nor consumers' content-based identities. A producer
may omit the section; an execution reader never interprets its contents.
Camp emits an empty placeholder with its module images. An empty, missing or
invalid producer record cannot prove that a build is current.

Camp's `CBR1` payload is little-endian:

| Payload offset | Width | Field |
|---:|---:|---|
| 0 | 4 | `CBR1` magic/version |
| 4 | 32 | compile digest: own sources, compiler identity, target/configuration and ordered dependency API digests |
| 36 | 32 | full-input digest used by `rebuild` |
| 68 | 32 | the module's own public-API digest |
| 100 | 60 | the existing Camp project/module, graph/semantic/configuration/target and entry identity facts |
| 160 | 32 | SHA-256 of payload bytes 0–159 |

The identity facts are root project and module `u32`; graph, semantic,
configuration and target fingerprints `u64`; entry symbol, entry source,
entry document, span start and span length `u32`. The record contains no
per-dependency vector or duplicate image hash: its compile digest combines
the dependency API digests, and the container header already identifies the
program. Other producers need not use this Camp payload schema.

An unchanged build reads the header, directory and this fixed record, not the
image payload. Consuming the program or explicit verification still performs
the corresponding image checks. A dependency-body change can update the
full-input digest without changing the program hash. Successful publication
writes image and record in one sibling temporary file, then replaces the
output atomically. A failed compilation keeps the complete previous output;
its old compile key does not prove new inputs current. Record refresh preserves
the program bytes and header hash in the same atomic-file manner.

### Test-build sections

Kinds 36–38 are `TEST_CATALOG`, `TEST_COVERAGE` and `TEST_ADMISSION`. Each is
an optional blob: flags 8, entry count 1, entry size 0, alignment 4 and reserved
zero. A Camp test build carries exactly one of each, beside its ordinary code,
metadata and `BUILD_RECORD`. There is no outer test-build envelope. Execution
readers may ignore these sections; a test-artifact reader requires and validates
all three. Their payloads participate in the program content hash.

Camp uses these little-endian payloads (all words are `u32`):

- `TEST_CATALOG`: magic `0x43544331`, version 1, test count, factory count;
  then ordinary test descriptions followed by factory descriptions. A description
  has signature ID, source line, flags, test-name ordinal, then six length-prefixed
  byte strings: name, qualified name, source file, summary, skip reason and test
  name. Flag bits 0–4 mean skipped, valid, allocator slot, factory and has test name.
- `TEST_COVERAGE`: magic `0x43565031`, version 1, text-byte count, site count,
  instruction count; then the text bytes, 40-byte site records and 36-byte
  instruction records. A site has cause ID, document ID, path start/length,
  name start/length, declaration line, body start, origin and test flag. An
  instruction has function ID, PC, site index, line, column, source offset,
  flags, miss line and miss column; flag bits 0–2 mean resumed, async setup
  and switch dispatch. Text spans and site indices are bounded by these tables.
- `TEST_ADMISSION`: version 1, harness entry function ID, harness-present flag
  (0 or 1), condition count, then that many condition IDs from the Camp metadata
  condition table. The entry is zero exactly when the harness is absent. A
  present entry must name a defined function with the three harness parameters.

Decoders reject unsupported payload versions, trailing or truncated data,
invalid flags and out-of-range references. A discovery-only build has no
execution harness and cannot satisfy a request to run tests. The build contains
only its root module; callers supply current dependency implementations when
opening it. Its build record follows the same `CBR1` rules as other module images,
and image and record are published atomically as `NAME.wir`.

`METADATA_TABLES` is section kind 27 and requires the `METADATA_TABLES` feature.
It is a language-neutral container facility. Its schema and table identifiers
are 32-bit values, and its table references are explicitly 16- or 32-bit.

`PREDICATES` is section kind 28 and requires the `PREDICATES` feature. Its
fixed-width DAG encoding is defined by [predicates-v1.md](predicates-v1.md).

`CONDITIONS` is section kind 29 and requires the `CONDITIONS` feature. Its
sparse association encoding is defined by [conditions-v1.md](conditions-v1.md).

A `GLOBALS` record is four `u32` values: the global's ID, the string ID of its
name, its type ID and the constant expression ID of its initializer, zero for
none. In an image with a flagged global every record of the section is 20 bytes
and has a fifth `u32`, the flags: bit 0 marks a read-only global and every other
bit is zero. The section's entry size says which form its records have. A
read-only global holds the same typed static initializer as any global (specification section 15). No
`STORE.GLOBAL` names it.

`REG_TYPES` contains four-byte `TypeId` entries. Each `FUNCTIONS` record names
its vector with the zero-based `reg_type_first` entry index at byte offset 24
and the register count, two bytes, at byte offset 20; the parameter count is the byte at offset 22 and byte 23 is reserved. This permits exact independent type
vectors for every function and retains the container-wide 32-bit ID model.

`FUNCTION_TYPES` (kind 34) is a required semantic section when an image has
static function types. A `TYPES` record of kind 10 names its signature by a
one-based index in the related-type slot. The directory entry size is zero.
The payload starts with one 24-byte header per signature, followed by a
packed pool of little-endian parameter TypeIds as `u32`.

Each header stores the owner TypeId, return TypeId, fixed parameter count and
zero-based first parameter index as `u32` at offsets 0, 4, 8 and 12. Bytes 16
through 18 give the [call specification](#specifications), code address space and pointer flavor.
Byte 19 is reserved and zero. A `u32` at offset 20 holds the flags, with bit 0
meaning variadic. Parameter lists are consecutive in header order and use the
entire pool. An empty list starts at the current pool index. A pointer to a
function type uses the address space and pointer flavor recorded in its signature.
Variadic metadata may have zero fixed parameters, including `void(...)`.
The C99 backend refuses that shape because C99 requires a named fixed parameter.

`FUNCTION_CONVENTION_ARMS` (kind 39) is a required semantic section when any
function type chooses its call specification at target selection. It requires
feature 7 `CONDITIONAL_CALL_CONVENTIONS`. The function type header names no
specification. An arm record is 12 bytes, aligned to four bytes. It contains the
function TypeId at offset 0, the one-based arm ordinal at offset 4, the
specification byte at offset 8, and three zero reserved bytes. Records sort by TypeId, then ordinal.
Every list starts at ordinal one and has at least one guarded arm followed by
one unconditional fallback. Guard attachments use condition entity kind 19.

Target selection evaluates the guards in order and uses the first true arm,
or the fallback if every guard is false. An unknown fact in a guard reached
during selection rejects the binding. Specification zero in an arm selects the
target default. A zero specification byte in a type with no arm list means the
target default too. A fixed-only image omits kind 39 and feature 7.

### Specifications

`SPECS` (kind 43) is a required semantic section, present only when the image
uses a type or call specification, that names the ones it uses. Each record is 8
bytes, four-byte-aligned: the spelling's StringId (4), the kind (1; 1 for a type
specification, 2 for a call specification) and three zero bytes. Other records
name a specification by the record's one-based position, and zero names none. An
image has at most 255 records, and no two with both the same kind and spelling.

A function type, a convention arm and a native import name a call specification.
A primitive, pointer or bound-integer `TYPES` record names its type
specification at offset 12.

An image says only which specification it uses. What it does comes from the
selected target's entries (see
[specs-and-conversions.md](../targets/specs-and-conversions.md)). Binding an
image for a target with no entry for a specification used in active code fails
with `SPEC_UNAVAILABLE`. A use is a function declared with it, a call through a pointer
of it or a native import that names it. A pointer that active code only holds or
passes on needs nothing, since a function's registers include those of code the
target leaves out.

### Named values

`NAMED_VALUES` (kind 41) is a required semantic section of format 0.10, present only when a named type has enumerators, that holds the enumerators of the
`NAMED` types in `TYPES` (specification section 9.3.1). Each record is 16 bytes, four-byte-aligned: owner TypeId (4),
constant name StringId (4) and signed 64-bit value (8). A `NAMED` type selects its run with `firstField` (the zero-based
index of its first record) and `fieldCount`.

### Public declarations

`PUBLIC_DECLARATIONS` (kind 42) is a required semantic section of format 0.16, present only when it has records, that lists what a
module publishes to C besides its exported functions, globals and named types, whether or not one of those uses it. Each
record is 16 bytes, four-byte-aligned: kind (4), name StringId (4), item (4) and availability PredicateId (4, zero for
always).

| Kind | Name | Item |
| --- | --- | --- |
| 1, type | zero | the TypeId of a struct type, an interface table included, or of a named type |
| 2, constant | the constant's C name | the ConstExprId of its value |
| 3, text constant | the constant's C name | the StringId of its UTF-8 text |

The high bit of the kind word, only public, marks a declaration that is `public` but not exported; the header of a shared
library leaves it out.

Only a public header writer reads it. The verifier reports `PUBLIC_DECLARATION_INVALID` for any other kind, name or item.

### Physical parameters

`PARAMETERS` (kind 40) is a required semantic section in every format 0.9, 0.10 and 0.11
image, including an empty table when no retained declaration has parameters.
Each fixed physical parameter has one 20-byte, four-byte-aligned record:

| Offset | Width | Field |
| --- | --- | --- |
| 0 | 4 | owner domain: 1 function, 2 function import, 3 struct field (format 0.11) |
| 4 | 4 | one-based owner ID in that domain |
| 8 | 4 | zero-based physical ordinal |
| 12 | 4 | physical TypeId, or zero for an untyped slot signature |
| 16 | 4 | name StringId, zero only for a genuinely unnamed parameter |

Records sort by domain, owner and ordinal. Every owner's ordinal range is
complete and consecutive; duplicate, missing, extra, out-of-range or unknown
owners are invalid. A typed parameter agrees with `FUNCTION_TYPES`; untyped
functions use zero. Function import records describe the fixed parameters of
their referenced function. Variadic ellipses and `void` create no record.
Names belong to declarations and do not affect shared function-type identity.

A field owner (domain 3, format 0.11) is a struct field whose type is a pointer to a function type, such as a slot of an
interface dispatch table. Its records name the fixed parameters of that function type: the ordinal and TypeId are the
function type's own, and the field has records for all of its fixed parameters or for none. A zero name leaves that
parameter unnamed. The function type itself is shared and carries no names, so two slots of one function type may name
their parameters differently. A producer that cannot name a slot's parameters distinctly records none for that field.
A companion keeps the records of every field it keeps, under that field's ID in the companion.

Metadata-only companions retain the complete records for every signature they
expose, with stable owner, type and string IDs. They omit import rows when the
companion has no imports. Stripping implementation or debug information never
strips names from the retained interface. Linking selects the owning image's
records with its function; names are not resolved through producer metadata.

C emission uses the declared name in definitions, public/import prototypes,
and parameter reads. Only genuinely unnamed parameters use `pN`. These arise
from an unnamed C99 prototype or Camp extern parameter, or a deliberately
unnamed WIRS/low-level declaration. Compiler-supplied arguments have deterministic
`__wstn_` names. Invalid C identifiers and duplicate physical names are refused;
an explicit name is never silently rewritten. A table slot with no records declares
its receiver as `this` and its other parameters without names. A function-pointer type
reached any other way has no owning parameter declarations and needs no names.

The `u16` at offset 6 of a named `STRUCT` or `UNION` type record can describe
its public C declaration. Zero uses the default projection. One requests a
complete definition even when reached from a pointer. Two marks an opaque
class and three marks an interface dispatch table whose fields are callable
slots. Only structures use values two and three. This annotation changes no
WIR size or field layout.

An `IMPORTS` record is 32 bytes. Byte 6 names the call specification of a
native function import, the one of its static function type, or zero. Its final
three `u32` string IDs at offsets 20, 24, and 28 name the library, the module and
the entry point. A native library import has no module, and its only flag is bit
0, for a variadic function. The selected target context looks the specification
up when invoking the import; no invocation-plan key is stored in the record, so
target-owned plan keys keep their complete unsigned 32-bit width. The offset-20 field of a WIR-module import is zero or a string ID: the version of the provider the importer was built against (Camp writes the provider's interface fingerprint). The loader's caller compares it with the provider's own version; the verifier only requires the string to exist. An import record of kind
`SYMBOL_GLOBAL` names a global of the importing module in its `global` field
(offset 16) and no function; that global has no initializer and takes the storage of the provider's export of
that name (source `WIR_MODULE`) or of the data symbol of that name in a native library (source `NATIVE_LIBRARY`: the
offset-20 field names the library, the offset-28 field the symbol, and the specification, the offset-24
field and the flags are zero). An `EXPORTS` record of kind `SYMBOL_GLOBAL` names the exported global in its `global` field
(offset 16).

The `u32` at offset 8 of an `EXPORTS` record holds its flags. Bit 0, only public, marks a declaration that is `public` but
not exported: other modules link to it as to any export, and the header of a shared library leaves it out. The verifier
refuses every other bit.

Format 0.17 names specifications in the `SPECS` section ([above](#specifications)). A function type, a convention arm and
a native import name one instead of a convention number, a native import keeps none in its module field, and a type names
its specification there too. Both readers accept exactly 0.17; old images must be rebuilt, without a compatibility path.

| Case | Reader result |
|---|---|
| current version, valid directory/checksum | accept |
| unknown optional section | accept/ignore or preserve by reader profile |
| unknown required section/feature | reject |
| offset or size outside image | reject before access |
| addressable range exceeds host profile | resource limit |
| null reserved entity ID where non-null required | reject |

Portable package WIR, temporary in-memory WIR, executable WIR, and metadata-only
WIR all use this outer container. Their role is expressed by present sections
and features, not by changing ID or offset widths. Unknown optional bytes are
only promised byte preservation by a preservation-capable reader; ordinary
execution readers may ignore them.

A metadata-only image sets header flag bit 1, contains `METADATA_TABLES`, and
contains no `CODE`, `FUNCTIONS`, `GLOBALS`, or `INITIALIZERS` section. Readers
reject a contradictory flag/section combination. It may also carry `STRINGS`,
`TYPES`, `FIELDS`, `FUNCTION_SIGNATURES` and `FUNCTION_TYPES`, which give the language-neutral
interface: the verifier checks each signature's types but not that its function
exists, since the functions belong to the image the metadata describes. Metadata-only images need no
fake function or code record. Mixed executable images carry metadata without
the role flag.

## Defined function types (introduced in format 0.6)

A `FUNCTION_SIGNATURES` record is 8 bytes. Offset 0 holds the FunctionId;
offset 4 holds `function_type`, a nonzero TypeId of kind `FUNCTION` with its
`FUNCTION_TYPES` entry. No return type, count, flags or inline parameter list
is duplicated in this association. Defined signatures support up to 127 fixed
parameters.

That function type is authoritative for return and parameter types, variadic
state and calling convention. Its existing first-parameter index and count
select the variable parameter vector in `FUNCTION_TYPES`. The verifier checks
the association and, when present, agreement with the `FUNCTIONS` return and
parameter count.
Typed `ADDR_FUNC` and initializer function addresses must agree with this static
type, including the calling convention. A metadata-only companion retains the
association without introducing a function definition. Source emitters intern
the lowered ABI type from the declaration's resolved call-spec; neither names nor
address uses infer it. C definitions and declarations and native manifest
signature text use this association. This changes no runtime C API layout.

Format 0.9 also carries `INIT_SOURCE_ADDRESS` (42) and `INIT_GLOBAL_SUBOBJECT_ADDRESS` (43) in the existing 24-byte `CONST_EXPR` record. The descriptor names a root global, typed source path and reached type; the address step separately names its destination path and next step. See specification section 15 for verification and binding.
