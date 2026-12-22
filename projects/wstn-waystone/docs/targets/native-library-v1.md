# Native library companions and manifests, version 2

A native library built from a WIR image is published as several files that belong
together: the native library, any files it needs beside it, a metadata-only
**companion** WIR image, and a text **manifest**. A consumer checks all of them
against what it expects before it links anything. The module `wstn-companion`
implements this page.

This companion and manifest arrangement is temporary until after the B10N gate.

## The companion

`makeNativeCompanion(sourceImage)` writes a metadata-only image (container
header flag 2). It copies these source sections byte for byte, retaining their
flags and alignment, and emits the required format-0.9 parameter table:

| Section | Why it is kept |
|---|---|
| `STRINGS` | Names that `TYPES`, `FIELDS` and the metadata point into. The whole table is kept, so no string id changes. |
| `TYPES`, `FIELDS` | The types the signatures use, with struct and union names and fields. |
| `FUNCTION_SIGNATURES` | Associates each function id with its authoritative static function type in `FUNCTION_TYPES`. |
| `METADATA_TABLES` | The producer's own metadata, never decoded by Waystone. |
| `FUNCTION_TYPES` | Static callback signatures, including calling convention and variadic parameters. |
| `PARAMETERS` | Complete function-domain records for every retained signature, sorted by owner and ordinal with stable owner, type and string IDs. Import-domain records are omitted because the companion has no imports. The section is present even when empty. |

The language-neutral sections let a consumer check types without reading
a producer's metadata schema. A section the
source lacks is left out, except for the required `PARAMETERS` section. The companion holds no `CODE`, `FUNCTIONS`, `GLOBALS`
or `INITIALIZERS`, so a reader accepts it in the role the container
specification names, and the verifier checks its signatures' types but not that
their functions exist (`container-v1.md`). A producer that wants less in its
companion (Camp may empty its `camp.wir-map` set) passes an image already
reduced. The call refuses a source that does not read and verify, and one with
no `METADATA_TABLES`. The same source always gives the same companion.

## The manifest

UTF-8 text with LF line ends, no empty line and no trailing space. Keys come in
this order and nothing else is allowed:

| Line | Meaning |
|---|---|
| `format: wstn-native-library 3` | The format and its version. Only version 3 is accepted. |
| `name: NAME` | The library's name, as consumers name it. |
| `kind: static-library` or `kind: shared-library` | The kind of library. |
| `source-image: DIGEST` | Stored WIR content identity of the source image. |
| `companion: DIGEST` | Stored WIR content identity of the companion image. |
| `toolchain: TEXT` | The C toolchain profile and version that built it. |
| `target: NAME` | The catalog target it was built for. |
| `target-fingerprint: DIGEST` | SHA-256 of the canonical encoding of the target's fact set (below). |
| `header: RELATIVE_PATH<TAB>DIGEST` | Optional public header reference, followed by one tab and its SHA-256. It follows the fixed header lines and precedes every `file` or `export` row. |
| `file: ROLE NAME DIGEST` | One line per published file, at least one: its role, its file name with no directory, and the SHA-256 of its bytes. |
| `export: N:WIRNAME NATIVESYMBOL SIGNATURE` | One line per export, in export order; a library may have no exports. N is the decimal byte length of the exact WIR name, followed by the symbol the object defines and the export's signature (below). |

The `file` lines come before the `export` lines. The roles are
`static-library`, `shared-library`, `import-library` and `debug-symbols`. Exactly
one file has the role named by `kind`: it is the library itself. `import-library`
(a Windows DLL's import `.lib`) and the library roles appear once; `debug-symbols`
may repeat, with other names. A static library has no import library. No two files
share a name.

The optional `header` row uses a tab between the relative path and digest. Its
path uses `/`, has no absolute prefix, drive, backslash, empty or `.` component,
and no component beginning/ending with a space or ending with a dot,
and permits leading `..` components. This is a syntax check; the consumer resolves it relative
to the manifest's folder and confines the result to the module's output root;
it checks the expected path and supplied header bytes before linking. This does
not relax the basename-only rule for native binary files.

Computed Camp publications include the header row, and graph consumers require it.
Their static and shared binaries live in separate
`bin/<native target>[_flags]_static_<PROFILE>/` and
`bin/<native target>[_flags]_shared_<PROFILE>/` folders. Both refer to the same
`../c99[_flags]/NAME/NAME.h`, whose bytes depend only on the source and configured
flags. The header is generated from the portable closure and every eligible
target; each module owns its whole C tree under its generated file-stem spelling,
so rebuilding another module under the same output root cannot remove the header.
It is not copied into binary folders. Explicit `-o` and direct `--out-dir path/.`
destinations are honored. A binary folder outside that C-tree output root omits the
header row and the private graph-cache input record; it is not reused automatically.
Other producers may omit the row.

Camp's per-flagset C-tree and public-header placement are temporary until after the B10N gate.

A digest is 64 lower-case hexadecimal characters. N is at least one, with no
leading zero. The reader takes exactly N bytes after the colon as the WIR name,
then requires one space. Spaces, tabs, percent signs and quotes in that name are
preserved without escaping or decoding; the returned name borrows the original
text. Line breaks and NUL remain invalid. Native symbols and file names have no
space; no two exports share a WIR name or a symbol. The
signature is the rest of the `export` line. It has no separate fixed character
limit: writers measure the complete text and write into storage sized for it,
and readers retain a view of that line. A 127-parameter `c_int` function requires
768 characters. The existing type-depth limit remains eight; deeper types render
as `?` and cannot pass native binding's checkable-signature requirement. Length
arithmetic is checked against the host's addressable size; no larger fixed text
buffer or per-export storage limit is introduced. Equal inputs
give equal bytes. `writeNativeLibraryManifest` writes it,
`parseNativeLibraryManifest` reads it strictly (it accepts only text a conforming
writer could have written), and `findNativeLibraryFile` and
`findNativeLibraryExport` read one `file` or `export` line.

The writer emits version 2 and the reader accepts version 2 only. Version 1 is
refused as an unsupported format version; its diagnostic names the found version.
Remove old local native caches and rebuild them; no migration is performed.

For a C library tree, `streamWirAotExportSymbols` in `wstn-aot` obtains this mapping
from the emitter's import-resolution and naming passes. It selects the root's
exports from explicit producer facts and streams each WIR name, entity, data type
and actual C symbol. Text is borrowed during the callback. This includes names
changed to avoid a C collision; a publisher must use the emitted symbol rather
than derive one from a source declaration. A failed callback or unresolved fact
invalidates the partial enumeration.

## Signatures

`writeNativeFunctionSignature(image, functionId, destination)` writes
`RETURN(PARAMETER,PARAMETER)` from the image's `FUNCTION_SIGNATURES`, `TYPES`,
`FUNCTION_TYPES` and `STRINGS`. A type is written as:

| Type | Text |
|---|---|
| Primitive | its name: `b1`, `c_char`, `c_short`, `c_int`, `c_long`, `c_llong`, `uchar`, `ushort`, `uint`, `ulong`, `ullong`, `void`, `f32`, `f64`, `nint`, `nuint` |
| Data pointer | `*` and the pointee, as in `*c_char` |
| Code pointer | `^` and its function type: `^RETURN(PARAMETERS)`; a non-default convention precedes the return type, e.g. `^stdcall:c_int(c_int)` |
| Function type | `RETURN(PARAMETERS)`; `sysv:`, `win64:`, `stdcall:` or `pascal:` precedes it for a non-default convention; a variadic list ends in `...` |
| Array | the element and `[]` |
| Struct, union | `struct:NAME` or `union:NAME`, with the name from `STRINGS` |
| Anything else (a bound-width type, a chain deeper than eight) | `?` |

Pointers, arrays and function types each count toward the depth-eight limit.
The default C convention writes no prefix. Callback types nest, for example
`void(^void(^c_int(c_int)))`.

Top-level variadic signatures also end in `...`, as in `c_int(*c_char,...)`
or `void(...)`. Fixed and variadic signatures are distinct in companion and
runtime import checks.

Defined function signatures use the static function TypeId associated at offset
4 of their 8-byte format-0.6 `FUNCTION_SIGNATURES` record. Return type, parameter
count and vector, calling convention and variadic state come from that type;
the association duplicates none of them. A non-default convention
prefixes the complete signature, for example `stdcall:c_int(c_int)`. The same
association survives in the companion and controls generated C definitions and
declarations.

For example `c_int(c_int,*c_char)`, `void(*struct:Pair)` and
`c_int(^c_int(c_int))`. A consumer that holds
its own import record compares the text; `nativeImageHasSignature` tells whether
some function of an image has a given text.

A global-data export uses `data:TYPE`, with the same type spelling. For example,
`data:c_int`, `data:struct:Pair` and `data:^stdcall:c_int(c_int)` describe an integer,
a record and a function-pointer variable. `writeNativeDataSignature(image, typeId, destination)`
writes this form from `TYPES`, `FUNCTION_TYPES` and `STRINGS`.
`nativeImageHasSignature` checks a data signature against the type descriptions, including in
an image with no function signatures. Aggregate fields remain in `TYPES` and `FIELDS`;
the signature text names their type, and the companion verifier checks the field descriptions.
Camp's bridge must also check the export's identity and type
against the producer's public metadata before binding its real C symbol.

A data signature describes an external object; it adds no storage, initializer or executable
`GLOBALS` section to the companion. Static references bind the exported storage directly.
Shared data references on Windows declare that object with `dllimport`.

Consuming a static library through its companion is not supported yet: Camp refuses a direct reference to one, and
a consumer references the library's project with `:static` instead.

`makeNativeCompanionForTarget` combines producer-selected metadata with types
selected by the binder for explicit target facts. Bound integer and struct heads
become their selected shapes, inactive fields and static function types are
removed, and retained function-type slots and parameter pools are remapped.
Source TypeIds and function-signature identities stay stable. Array extents are
frozen into literal `CONST_EXPR` and `CONST_LITERALS` records, referenced only by
the interface's array types. These constants describe type geometry; they do not
initialize objects. No source initializer expression, storage, body or condition
section is copied. Missing facts or an inconsistent remaining type closure refuse
the result.

For C generation, `WirAotPortableInput.nativeProvider` marks a metadata-only
provider. Its `WirAotNativeExportBinding` records map module export names and
function-signature or data TypeIds to the verified C symbols and read-only data
flags. The convention comes from the function's associated static type, with no
second convention field in the descriptor. The caller retains these borrowed descriptors throughout
generation. AOT refuses malformed identifiers, ambiguous bindings and mismatched
signature spellings; the bridge must first verify the manifest, producer export
identity and complete type closure. A named aggregate's signature alone does
not prove that its fields agree.

Every native provider also supplies its original portable `namingImage`, an
owned `WirAotNamingPlan`, and the exact `namingScope` input identity used by its
native cache. `createWirAotNamingPlan` computes function, global, type and field
names in the producer's complete original scope, including inactive export
spellings. The identity covers the original images and configuration scope;
an image hash alone cannot identify a scope. Consumers validate the plan's
scope, module and original source identity and refuse a missing or mismatched
plan before writing files. They never resolve a provider's private body imports
against their own inputs. The bridge retains the plan with its verified provider
and recomputes it from the checked original scope on disk reuse; there is no
additional persisted file or WIR, manifest, runtime or DLL ABI change.

The same plan supplies canonical public-header naming and inactive export
reservations, so companion selection cannot rename a consumer's public symbols.
Static and shared roots keep identical private-name prefixing and collision
renaming. Type checking and calls still use the selected companion and exact
verified C bindings. A shared library's private dependencies stay inside its
configuration scope.

`WirAotPortableInput.apiAssociation` is a separate declaration-only role,
mutually exclusive with `nativeProvider`. Its `WirAotApiAssociation` supplies
canonical static-ABI bindings and the same original-scope naming plan, with
ordinary signature and import verification. It neither claims a verified native
binary nor generates definitions, a provider archive or an automatic link input.
The caller explicitly selects any implementation to link; a missing
implementation is an ordinary linker error. API preparation needs no C
toolchain and uses its own cache identity. In Camp this role belongs to package
`:api` references; project references do not accept that mode.
Portable API preparation uses a storage-free, unselected metadata companion
and streams potential exports with `allConfigurations`. This preserves
conditional declarations and checks their availability against the original
source when emitting calls, using `apiAssociation.portable`. A selected API
keeps its producer's availability decisions; the consumer never evaluates its
private flags again. Ordinary native publication enumeration still
requires a complete fact assignment. No API preparation certifies a binary.

The companion supplies declarations only. It has no executable `FUNCTIONS`,
`GLOBALS`, `CODE` or `INITIALIZERS` section, creates no provider C tree or archive,
and does not constrain the eligibility of code already compiled for the checked
target. The verified binary is a separate native link input. Static data uses an
ordinary external declaration; shared data adds `dllimport` on Windows. Root
images must contain the program or library implementation, rather than being
native-provider interfaces. An unbacked metadata-only image is refused before tree output.

## The target fingerprint

`computeNativeTargetFingerprint(context, destination)` is the SHA-256 of this text,
so two producers that agree on the facts agree on the value:

```text
wstn-target-facts 1
layout: 8 8 4 4
fact: ARCH_X64
fact: HAS_ATOMIC
...
```

Line one names the encoding. The `layout` line gives pointer size, pointer
alignment, `int` size and `int` alignment in bytes, in decimal; it reads
`layout: none` for a target without a data model. Then one `fact: NAME` line for
every fact that holds for the selected target and variants, in ascending order of
the name's bytes, each once. Every line, the last too, ends with one LF. The
target's own name is not in the encoding, so the `target` line and the
fingerprint are two checks. `writeNativeTargetFactEncoding` writes the text.

Both functions also take an optional set of enabled project-owned build atoms.
These follow the catalog facts as sorted, unique `build-fact: NAME` lines. Camp
publication and reuse supply this set for the exact selected configuration, so
libraries built with different project flags have different fingerprints even
when their public API happens to be identical. Atom names are nonempty, at most
128 characters, and contain no ASCII whitespace or control characters.

## Checks before linking

`checkNativeLibrary(expected, manifestText, companion, files)` runs these in order
and stops at the first failure. It repairs nothing, and `files` are the published
files the consumer found, each by name.

These are the default embedded Waystone checks. A caller can set
`NativeLibraryExpectation.skipContentVerification` to trust the stored content
identities. File presence, container extents, target, toolchain and ABI agreement
remain checked. `skipWirVerification` independently hands off a successful WIR
and metadata check of the exact immutable image; native file contents are still
checked. Camp uses the trusted path for ordinary commands and full admission
checks when `--verify` is requested.

1. The manifest parses.
2. Its `name`, artifact `kind` and `toolchain` equal the consumer's, for each expected value supplied.
3. The library file's name equals the consumer's, when given.
4. A consumer that links through an import library (a Windows shared library) finds
   an `import-library` file listed.
5. Its `target` and `target-fingerprint` equal the consumer's selected target.
6. Its `source-image` equals the digest the consumer holds, when given.
7. Every file the manifest lists was found; its SHA-256 equals the line's when content checking is enabled.
8. The companion's stored WIR content identity equals `companion`.
9. The companion reads and is metadata-only; it is fully verified by default or carries the caller's check.
10. Every export's function or `data:TYPE` signature is one the companion describes.

`checkNativeLibrarySource` adds an independent current-source check. Its producer
metadata input must be projected from that source for the selected configuration,
never copied from the sidecar under inspection. The check compares the current
source's stored WIR identity, then regenerates the settled companion and compares the entire deterministic
image. Changed aggregate fields, array geometry, static function ABI types and
producer rows are refused even if both sidecar hashes were updated consistently.
The producer bridge separately checks export identity and the actual C symbol map.

A library re-signed or stripped after publication is a mismatch at step 7, and the
diagnostic names the file and its role and gives both hashes, the file's and the
manifest's, so a changed file is told apart from a swapped one. Every result
carries the provider (the library's name as the consumer knows it) and the
consumer. `writeNativeLibraryDiagnostic` formats one line, for example:

```text
native library 'codec' needed by 'app': it was built for another target (found linux-x64-glibc, expected macos-x64)
native library 'codec' needed by 'app': a file is not the one its manifest names ('libcodec.so', shared-library) (its sha256 is 3f..., its manifest says 9a...)
```

## Digests

Header and native-library file digests are plain SHA-256 of their bytes. The
`source-image` and `companion` fields instead copy the WIR content identity
stored in each image's header: SHA-256 with the header's hash field read as zero.
An image without a valid stored identity cannot match a publication.

Version 2 used whole-file SHA-256 for those two WIR fields and is not read as
version 3. Camp regenerates a v2 publication it derived itself; an external
publication it cannot rebuild receives an unsupported-format diagnostic and
must be republished. `computeNativeDigestText` remains the plain file-hash helper.
