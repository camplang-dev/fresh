# Camp Metadata

`camp-metadata` owns the versioned `camp.api`, `camp.wir-map` and `camp.flags` semantic
schemas (`camp.flags` records the project flags of a build: names, formulas as text, and the declaring and
configuring modules; see `docs/metadata/camp-metadata-v1.md`). A fourth set, `camp.imports` (`CIMP`, 1.0, one `IMPORT` table, optional and preservable), records the `--import` lines of a build: the provider alias, the library when it is a logical name, the condition as formula text, the declaring module and a `PATH` flag for a library the build named by a file, so no host path reaches the image; a reader that does not know the set skips it, and the interface fingerprint does not cover it. A fifth set, `camp.package` (`CPKG`, 1.0, tables `package` and `use`, optional and preservable), is the manifest of a package: name, version, identity, description, license, source URL, producer, Camp language major, and one row per `--use`; an image that has it is a package, and `campc package` is the only writer. It projects bound Camp declarations into deterministic Waystone
metadata tables, validates Camp relationships above Waystone's structural
verification, and queries tables through borrowed mapped views.

Ordinary `readCampMetadata` calls trust the producer's stored content identity. They check container and metadata
extents, schema versions, interface availability and the minimum row layouts needed by typed accessors.
`readCampMetadata(bytes, true, true)` additionally checks the content hash, WIR semantics and complete Camp schema
relationships. The compiler's `--verify` and package intake use that full-check path. An owned
`CompilerMetadataArtifact` retains a successful explicit check, so its `verify()` need not repeat it.

Its compiler-facing boundary opens complete interfaces before declaration
queries, emits normalized metadata-only companions, compares APIs by stable
declaration key, and streams a Camp-oriented JSON projection or a Camp source projection only
when asked.
`emitCampSourceMetadataWir` takes its optional document selection, executable
sections, fingerprints, flags, imports, requirement and source mapping through
`CampMetadataPublicationOptions`. These views are borrowed for the call; the
returned artifact owns its encoded image.
`emitCampMetadataWithoutStorage` copies an interface to metadata-only WIR, empties
the private `camp.wir-map` tables and removes field/global initializer text, flags
and evaluated storage bits. It compacts the string heap, while retaining inline
constants, parameter defaults, layouts, documentation and source availability.
Native publication selects its configuration separately before using this
storage-free interface with the companion's language-neutral types.
`emitCampNativeMetadata` performs both operations from an explicit set of enabled
atoms. It removes inactive declarations and dependent rows, remaps references and
indexes, selects the first matching alias alternative and clears availability.
Project flags retain their settled boolean values for residual API expressions;
native-import declarations retain the selected logical bindings without guards.
The operation selects no host target and does not publish a native artifact.
Compiler-created declarations that Camp can name are emitted as ordinary
declaration rows with explicit origin, addressability, reconstruction, and
collision contracts; readers never infer those contracts from generated names.
A module image that carries code also carries its source mapping in `camp.wir-map`
(`entity`, `origin` and `debug_location` rows written by `buildCampMetadataSourcePointRows`
from the compiler's instruction map: one `SEQUENCE_POINT` row where a function's source span
changes). `CampMetadataReader.getDebugLocationCount()` and `debugLocationAt()` read the rows
with their file path and span, so a module read from disk maps its instructions to source.
Logical exports also carry `LOGICAL_EXPORT` associations to their source declaration
keys, including global data. `CampMetadataReader.declarationForExport` reads this
producer identity from a full module; native companions omit the private map.
The canonical image retains erased annotations. `projectCampMetadataType` and
`projectCampMetadataCallable` derive viewer-specific contracts without changing
that image; inaccessible annotations yield opaque pointer/storage components.
Callable projections flatten recursive optional and distributive pointer leaves.
The first result leaf is the return carrier; subsequent leaves use output storage
before supplied capabilities. Erased results keep their whole-object storage
contract. Callable newtypes retain nominal source identity while their physical
view exposes function and context components.
API schema 1.2 preserves callable `in`/`out` component modes, and rejects those
roles if an image claims an older schema.
API schema 1.8 adds the module's requirement (a `module` row column): the Camp source projection prints it as a file-level
`requires (...);`, the JSON view as `require`, and a declaration prints only the requirement its owner does not already hold.
API schema 2.0 reserves `uint.MAX` for receiver anchors, separate from parameter positions 1–127.
Packed lifetime rows use the all-ones 24-bit anchor for the receiver. The reader refuses older major versions.
Re-export targets remain keyed external-reference rows for both types and callables.
Normalized availability predicate rows are preserved by the standalone
dependency-interface emitter as well as source projection, so compiled
consumers evaluate the same configuration surface as source consumers.
Storage-level table selection and bounded reference expansion remain generic
Waystone operations.

The Camp source projection (`writeCampMetadataSource`) prints the declarations a consumer of the
interface can see, as Camp source: in source order, without bodies, as `extern` forms that parse
again. It reads only the verified image. `camp_metadata_camp_printer.camp` selects declarations
and owns the walk; `camp_metadata_camp_spelling.camp` spells types, conditions, attributes and
parameters; `camp_source_text_writer.camp` owns the layout: tabs, Allman braces and one blank line
between declarations. A fact it cannot spell is counted in the result and marked in the text; a visible
member that has neither a callable nor a value row counts too, instead of being left out. A member prints
when its own visibility reaches the chosen level, so the `export` level has only `export` members; a
struct's fields print as its layout. Namespace blocks never nest: each prints under its full name. A `void<V>` or `C<V>` whose `V` is declared below the level prints as `void` or `C`, and an array of such a `void<V>` as the opaque `void[]`. A `static class` prints as a container with no visibility, and only
when it holds a visible member. Bases, interface markers, a slot's default function and the thrown type of
a generator come from relationship rows (see `docs/metadata/camp-metadata-v1.md`). Documentation rows print as
`///` lines above the declaration they belong to, in their canonical order, unless the options turn them off;
`camp_metadata_source_documentation.camp` builds the rows from the records the semantic layer translated from
doc comments and from the documentation attributes written directly (`camp_documentation_bind.camp`, which also
gives each top-level declaration its effective category). An attribute translated this way is flagged and not
written as an `attribute` row.
`camp_metadata_source_project.camp` is the opposite direction, from bound source to metadata.
`compareCampMetadataApis` takes a policy with `sourceProjection` and `sourceLevel`: it then compares only
the declarations the projection prints, which is how an image is checked against the image of its own
projection (the printer records the rows it prints for this). Its fingerprints hold no row identifiers.
`projection-coverage.txt` lists every form the printer can write; `tools/validate-projection-coverage.sh`
checks each against the `// Covers:` lines of the `api` goldens (see the camp-testsuite README).

Receiver extensions and owner-qualified static extensions retain their lexical
declaration ownership while recording the addressed receiver or static-owner
type through `EXTENSION_TARGET` relationships. The callable `THIS` parameter
and `STATIC` flag preserve the selected form, and serialized attributes retain
native-symbol overrides for package reconstruction.

Waystone remains schema-neutral. This module depends on its generic metadata
and WIR writer APIs but does not add Camp concepts to Waystone. Complete
metadata-only interface WIR contains both schema sets without invented code.
Executable/package WIR supplies ordinary Waystone sections alongside the same
metadata section.

The normative version-1 schema and compatibility rules are documented in
[`../../docs/metadata/camp-metadata-v1.md`](../../docs/metadata/camp-metadata-v1.md).

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-target`, `camp-semantics`, `camp-expansion`, `wstn-core`, `wstn-read`,
`wstn-write`, and `wstn-metadata`.

## Module loading contract (B9.3)

The contract is [`design/MODULE_LOADING_CONTRACT.md`](../../../../design/MODULE_LOADING_CONTRACT.md). This module will carry, from B9.4 and B9.5, the module name as the
module identity (never a path), the interface with layout-only members for hidden fields,
the interface fingerprint and the build fingerprint (sections 3, 6, 8 and 9). The
declaration key stays a metadata index; the link name is its canonical text.
