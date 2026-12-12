# Module identities and the loading contract

Stage B9.3 (design only). It governs B9.4, B9.5 and B9.6 and binds B10P and B10N.
It starts from Waystone's loader (`projects/wstn-waystone/docs/runtime/loader.md`,
`linkWirRuntimeModules`); there is no second loader. Where it and a plan differ, the
plan wins and this document is corrected.

It agrees with owner decisions 1 (every `.wir` is portable), 5 (references) and 7
(visibility) of `plans/B9-day-to-day-beta.md` in `camp/hq`. It restates them only where a
rule below depends on them.

## 1. What exists today

These facts were read from the source at beta `b58cb0dd`. Each rule below says what
changes.

- **Camp emits no module imports or exports.** `addWirModuleImport` and
  `addFunctionExport` (`wstn-emit/src/wir_emit.camp`) are never called by
  `camp-wir`. Every WIR function is named `camp.body`, and every static variable is a
  global named `camp.static`. No function is named `main`: `campc run x.wir` searches
  for that name, finds none and runs Waystone's default entry, function 1
  (`campCliResolveWirEntryFunction`).
- **The loader is called by no one, and it only links.** `linkWirRuntimeModules`
  (`wstn-runtime/src/wstn_runtime_loader.camp`) validates, resolves names, orders and
  binds modules, and records the result for inspection. The interpreter
  (`wir_runtime.camp`) executes a call to an import only through the native-import
  path; no call runs through a recorded edge into another module.
- **A module's name is not in its image.** The caller passes `name` beside the bytes.
- **Resolution is by name only.** An import resolves to the one export of that name in
  the provider. Nothing compares the two functions' types.
- **One fact list serves the whole link.** The caller supplies `selectedFacts`;
  nothing evaluates a module's own flag formulas.
- **Camp already derives stable declaration identities.** `camp-metadata`
  (`camp_metadata_keys.camp`) builds a `CampDeclarationKey` from the module identity,
  the chain of declaration kinds and names, an overload selector, a file scope and a
  generated marker. It is a 64-bit hash used as a metadata index.
- **Native providers (corrected by ticket 5189).** At `b58cb0dd` a `.wir` named the provider aliases its native
  calls use and nothing else, so `campc` added `c` for the implicit `std` and any other `-r` library failed at its
  first native call. An image now records the `--import` lines of its own build (section 14).
- **The identity record still holds a target.** `PackageWirIdentity` carries a
  `targetFingerprint`, and `metadata emit` names the module by the input path unless
  `--identity` is given. Both break owner decision 1 and are fixed in B9.4.

## 2. Words

- **Module:** one `.wir` image together with its name. A project builds to one module.
  A `.wir` reference is one module.
- **Provider** and **consumer:** the module that exports a declaration and the module
  that imports it.
- **Root:** the module `campc run` or `campc test` was asked to run. Only a root has an
  entry.
- **Startup:** loading a root and everything it references on the running machine,
  before `main` (owner decision 2).
- **Interface:** what a consumer may see of a module, read from the module's metadata
  (`camp.api`) and filtered by visibility.
- **Interface fingerprint:** a hash of the interface and of nothing else (section 8).
- **Build fingerprint:** a hash of every input of a build (section 9).

## 3. Names

1. **Every project and every `.wir` reference is one module with one name.** The name
   of a project is its build file's `--name`. A `.wir` reference has the name its
   metadata records.
2. **The name is recorded in the image.** It is the module identity in the metadata
   module record (`camp.module`). It is never a path, and `metadata emit` stops defaulting
   the identity to the input path (B9.4, `camp-metadata`, `camp-cli`). The embedder
   (`camp-wir`, `camp-cli`, `camp-service`) reads it from the image and passes it to the
   loader as `WirRuntimeModuleInput.declaredName`; the loader reads no Camp metadata,
   because no Waystone module depends on Camp. A module requested under another name than
   its image declares fails with `NAME_MISMATCH`, so a renamed file does not change what a
   module is (B9.6, steering 34).
3. **Form.** A name is 1 to 128 bytes of ASCII letters, digits, `_`, `-` and `.`, and
   starts with a letter. The standard library is `std`. Names are compared byte for
   byte.
4. **Unique in a graph.** Two different modules with one name are an error at build
   time (a `BUILD_*` diagnostic naming both build files, B9.5) and at load time
   (`DUPLICATE_MODULE`). The same module reached twice (a diamond) is one module.
5. **Test builds.** `campc test` builds the project with its tests and the fact
   `TEST_MODULE` true. That module has the same name and is never referenced by another
   module; a referenced project is always built without tests.
6. **The entry.** A root exports `main` under the link name `main`. `campc run x.wir`
   runs that export. Executable `.wir` files record nothing else about their entry.

Stage and module: names in the image, B9.4 (`camp-metadata`, `camp-wir`); the build-time
name checks, B9.5 (`camp-build`); the load-time check and reading the name, B9.6
(`wstn-core`, `wstn-runtime`).

## 4. What a module contains

A module `.wir` holds the code and data its own project defines, every platform
alternative under its condition, and its metadata. It contains no code from a module it
references.

- **Roots of lowering.** A library project lowers every `public` and `export`
  declaration, generic ones included (as erased bodies, next bullet), every static
  initializer, and everything those reach.
  An executable lowers `main`, the static initializers and what they reach. Lowering
  stays demand-driven; what changes is the set of roots (B9.5, `camp-lowering`).
- **Generic declarations are lowered once, erased,** with their capability parameters
  (`sizeof`, `typenameof`, `vtableof`). They are exported like any other function. A
  consumer passes the capabilities of its own instantiation (`scalarAppendCallCapabilities`
  already does this inside one module). A consumer never lowers a provider's body.
- **A declaration that is not `public` or `export` is internal to its module.** It is
  never exported, and a body that is only reached from inside the module may be
  inlined or removed there.
- **Inline constants are read from the interface, and never imported.** A constant whose
  value is the same on every target is folded into the metadata. A constant whose value
  depends on `sizeof`, an alignment, an offset, a pointer width, a target fact or a project
  flag is not a build-time number (owner decision 1): the interface carries it
  symbolically, in the encoding the B9.4 design note chooses
  (`PORTABLE_BUILD_OUTPUT_DESIGN.md`, section 4.3), and the consumer gets its value at
  startup.

## 5. Imports and exports

### 5.1 Functions

1. **One export per visible callable.** Every `public` or `export` function, method,
   constructor `create` wrapper, destructor `destroy` wrapper, property accessor and
   per-method dispatch stub is a WIR function export with visibility `PUBLIC`. Camp
   makes no difference between `public` and `export` in the WIR export record. `export`
   additionally marks the declaration in the metadata as part of the native API and ABI,
   which B10N reads. A declaration with neither keyword, or `internal`, is never
   exported (owner decision 7).
   **One exception (B9.5).** A method that implements an interface slot of an exported type (a `public` or
   `export` struct or class that lists the interface, the method written with its `: Interface` marker) is
   exported whatever its own visibility, so that a consumer can build the vtable of that type from imports
   (rule 5). The projection prints it with its own visibility and the metadata records the slot it implements
   (relationship `IMPLEMENTED_SLOT`). It is visible to the linker and never to name lookup: a consumer that
   calls it by name gets the same "does not resolve" error as for any other member with no `public` or `export`
   keyword (golden 01-1-39).
2. **The link name is the canonical declaration identity text,** not its 64-bit
   hash. It is the text `CampDeclarationKey` is derived from: the chain of declaration
   kinds and names from the namespace to the member, the overload selector (the
   parameter types, spelled in full with their namespaces and generic arguments), and
   the `camp.generated` marker for generated declarations. It names no module, no file
   and no path. The hash stays a metadata index. A link name is at most 1,024 bytes.
   **Spelling (B9.5).** The text is `kind:name` for each declaration from the namespace down, joined by
   `/`, with the kind spelled `namespace`, `struct`, `class`, `interface`, `enum`, `newtype`, `member` and
   so on (`camp-semantics`, `semanticWriteLinkName`). A receiver overload and an out-of-scope static member
   add `#` and their selector, a generated declaration adds `#camp.generated`, and a constructor and a
   destructor stand as `create` and `destroy`. `struct:Box/member:get` and `namespace:Std/member:clear#StdTArray_clear`
   are examples. A module exports a body of kind `SOURCE` whose declaration is `public` or `export`, with every
   enclosing type too (`semanticSymbolIsLinkable`), and carries the declaration's availability on the export
   (condition entity kind `EXPORT`). Two platform alternatives of one declaration therefore export one name
   twice under disjoint conditions; the loader's duplicate check (7, rule 4) must evaluate the conditions
   (B9.6). A root's entry is also exported as `main`.
3. **One import per distinct callee.** A consumer emits one `WIR_MODULE` import for
   each `(provider, link name)` it calls, with the provider's module name and the link
   name. Two imports of one pair are `DUPLICATE_IMPORT`, so Camp deduplicates. An import
   under a `requires` alternative carries its condition (kind `IMPORT`), so an inactive
   alternative needs no provider (`conditions-v1.md`).
4. **Calling convention.** The expanded form of a call (arrays as pointer and length,
   an erased result as caller storage, capabilities last) is computed from the
   declaration's signature by `camp-lowering` on both sides. Both sides read the same
   declaration, so the shapes agree; the link check in 5.3 proves it.
   Taking an imported function's address yields a thunk in the consumer. The thunk
   forwards the call through the module import and returns the provider's result.
5. **Virtual dispatch.** A class method is called through its stub, which the provider
   exports. A call through an interface goes through the interface's vtable, built by
   each side from the interface's slot order. A class declared in one module is never
   overridden in another (owner ruling on cross-artifact virtuality); a consumer may
   implement a provider's interface.

### 5.2 Globals

1. A `public` or `export` static variable is a global export, and a use of it from
   another module is a global import. Waystone's emitter and loader have function
   imports and exports only today, so this is Waystone work (B9.6, `wstn-core`,
   `wstn-emit`, `wstn-bind`, `wstn-runtime`, specification 13.3).
2. A global's link name follows 5.1 rule 2. A provider's static storage belongs to the
   provider's module instance: there is one instance per loaded module.
3. Static variables that are not `public` or `export` stay unexported and keep their
   module-private storage.

### 5.3 The link check

Resolving by name is not enough. The contract adds two checks, both done before any
initializer runs.

1. **Shape.** An import records the type of the function it expects. The loader compares
   it with the export's function type (parameter and result types, calling convention)
   and reports `IMPORT_TYPE_MISMATCH`. Today's loader does not (B9.6, `wstn-runtime`).
2. **Interface fingerprint.** A consumer records, for each module it was built against,
   that module's interface fingerprint (section 8) in the version field of the import
   (`IMPORTS` offset 20 is unused for a `WIR_MODULE` import; specification 13.3 allows a
   version). The embedder reads each loaded image's own interface fingerprint from its
   metadata (`interface_fingerprint`) and passes it as
   `WirRuntimeModuleInput.interfaceFingerprint`; the loader compares it with the version
   of each import of that module and reports `INTERFACE_MISMATCH`. This catches a provider
   rebuilt with a changed interface after the consumer was built. An import that records
   no version, or a module the embedder gave no fingerprint, is not compared.

Both failures name the consumer, the provider and the link name. (`NAME_MISMATCH` names the module and the name its image declares.) Neither check runs an initializer: a failed link initializes nothing.

### 5.4 Visibility at load time

A WIR export exists only for `public` and `export` declarations, so an import of an
`internal` or file-local declaration names an entry that no export has and fails with
`MISSING_IMPORT`. The loader does not look at Camp visibility words. Binding applies
owner decision 7 itself and never assumes the image already left declarations out.

## 6. Types across modules

1. **A type is not a link entity.** Nothing in a module's exports names a type. The
   consumer learns a provider's types from the provider's interface and declares them
   again in its own image.
2. **Identity is nominal:** the pair (module name, declaration identity text). Two
   modules that both use a provider's type refer to it by that pair, so they agree
   without a shared table.
3. **Layouts agree because both sides compute them from the same fields.** The consumer
   redeclares the provider's struct or class with the provider's fields in declaration
   order, each with its real type and its condition, and Waystone computes the size,
   alignment and offsets at startup on the host (owner decision 1). No size or offset
   crosses a module boundary as a number.
4. **The interface carries layout-only members.** A field that is not visible still
   takes space and moves the offsets of the fields after it. The interface of a visible
   type lists each hidden field with its type and condition and no name, so the consumer
   can place the visible ones. A hidden field's type may itself be `internal` or
   file-local; the interface then carries that type's own fields too (again without
   names), recursively, so the consumer can lay it out, and for a by-value fixed array
   its element type and length. A consumer cannot name, read or write any of it (B9.5,
   `camp-metadata`, `camp-semantics`; the first step of B9.5 is to check what the
   metadata already carries).
   *Spelling (B9.5):* the metadata already records every field of a struct, so the Camp
   source projection prints a visible struct with all its fields, and, for each hidden field,
   the by-value type it holds (a struct, enum or newtype, through fixed arrays and generic
   arguments) as a layout-only declaration: its fields and nothing else, at its own
   visibility. A consumer binds it like any declaration of the provider's module, so its
   visibility keeps it unnameable. The fingerprint (section 8) leaves the names of hidden
   fields out.
5. **An `internal` or file-local type in a visible signature is opaque** to the consumer
   (owner decision 7, golden `01-1-27`): it can be held and passed, not named.
6. **Changing a type changes the interface fingerprint,** including a hidden field's
   type. A consumer built against the old interface then fails to load against the new
   provider (5.3) instead of reading wrong offsets.

## 7. Initialization and graph errors

1. **Order.** The loader orders modules dependency-first, ties broken by module name
   (`orderRuntimeInitializers`, kept as is). Each module's static initializers run
   once, when its module is created, before any module that imports from it. Within a
   module the order is the order the compiler already uses for one compilation.
2. **Diamond.** A module reached by several paths is loaded once.
3. **Cycles.** Project references that form a cycle are rejected when the build graph
   is built (B9.5). A cycle in the imports of hand-made or stale images is
   `LINK_CYCLE`. `-r` references cannot form a cycle, because a `.wir` is built against
   its references.
4. **Duplicate providers.** Two modules with one name are `DUPLICATE_MODULE`. Two
   exports of one name in one module are `DUPLICATE_EXPORT`.
5. **Missing providers.** An active import with no provider module, or no export of that
   name in it, is `MISSING_IMPORT`.
6. **Nothing runs on failure.** Every error above, and every binding failure, is found
   before the first initializer runs. A failure creates no module, no global storage
   and no initializer run (loader.md, "Preflight and initialization"). The result names
   the consumer, the provider and the link name; today it names only an input index
   (B9.6, `wstn-runtime`).
7. **Facts and flags.** A project flag (`--declare`, `--configure`) is recorded in its
   module as a fact declaration with its default and, when the project configures it, a
   formula (owner decision 4; the encoding is the B9.4 design note's). The loader
   evaluates the formulas against the host's facts, once, and gives every module the
   same result. A flag is declared by at most one module and configured by at most
   one, as in dev semantics 12; a second declaration or configuration is
   `DUPLICATE_FACT` at load time and a `BUILD_*` diagnostic at build time. A `.wir`
   reference has the *formula* of every flag it declares fixed by its own build, and a
   consumer cannot configure it (dev semantics 12, "artifact-only static inputs"); the
   value is still evaluated at startup. Dev semantics 12's "fixed values" describes native
   artifacts built for one target; for portable WIR the formula is what is fixed. A source project
   reference can have a flag configured by its consumer; that configuration is part of
   its build fingerprint (section 9).
   *Proposed change (camp/hq#774, not yet accepted):* `design/OPEN_FLAGS_DESIGN.md` keeps flags open in the image and lets
   consumers configure a `.wir` reference; when accepted it replaces this item.

   *Spelling (B9.5):* the record is the `camp.flags` metadata set (`camp-metadata-v1.md`,
   "`camp.flags` tables"): one `flag` row per declared flag with its name, its default,
   configured and active formulas as text, the declaring and configuring module names, and
   a configured bit. `camp-service` writes it from the resolved configuration. The
   analysis of the module's own build still reads the build's flag values, so the
   PC-1 allow-list entries for `buildValues` and `requirementHoldsInBuild` stay until the
   owner decides how the build reads them.

## 8. The interface fingerprint

The interface fingerprint is the SHA-256 of the canonical encoding of what a consumer can
depend on:

- the module name and the format version of its metadata;
- every `public` and `export` declaration: kind, link name, signature, type
  parameters and their capabilities, constants' values, or their symbolic form when they
  depend on the target (section 4), attributes that change meaning, availability,
  conditions;
- the layout-only members of visible types, hidden types' own fields included (section 6,
  rule 4);
- the declared flags with their recorded formulas.

*Spelling (B9.5):* the encoding is the canonical Camp source projection of the public interface
(`camp-metadata`, `computeCampInterfaceFingerprint`), hashed after the module name and the major version of
`camp.api`; the 64-hex-character result is the `interface_fingerprint` column of the module row (schema 1.6).
It leaves out documentation text, bodies, mutable global initializers, internal declarations,
source locations and anything outside the interface. Documentation is left out because the
fingerprint is checked at load time (5.3): a provider rebuilt with only a documentation
change must not make every compiled consumer fail with `INTERFACE_MISMATCH`. A consumer
that is a project reference still rebuilds on a documentation change through the build
fingerprint (section 9), which is enough for the language server. Reformatting a body does not change it. It is stored in the
module's metadata and copied into each consumer's imports (5.3).

## 9. The build fingerprint

The build fingerprint decides whether a referenced project's `.wir` is up to date (owner
decision 5). It is the SHA-256 of, in a fixed order:

1. every source file the project's build file lists: the path relative to the build
   file's directory, and the content with line endings normalized to LF (so a CRLF
   checkout and an LF checkout agree) and no other change;
2. the build file's directives, canonicalized (comments and blank lines removed);
3. the project's configuration formulas as they apply to it: its own `--declare` and
   `--configure`, and any configuration of its flags by a consumer;
4. its references: for each `--project-reference`, that project's build fingerprint; for
   each `-r`, the SHA-256 content hash the `.wir` records in its header; for the
   implicit `std` reference, the same of whichever form was used (`.wir` or sources);
   (*B9.5 spelling:* the hashes of every `-r` of the build, the command line's and the root's `--reference`
   directives, are one field of every project's fingerprint, in the order read. A changed `.wir` therefore
   rebuilds a referenced project that does not use it: conservative, never stale.)
5. the compiler identity: the Fresh version, the SHA-256 of its executable bytes, and the
   WIR and metadata format versions;
6. the build mode (normal or test).

It never covers a target, a host path, a user name, a machine name, a time or a
process identifier. The `--import` lines of the build's directives join it as directives (item 2), and the
lines the image records in `camp.imports` are part of the image, not of the fingerprint's inputs beyond that: they
change only when the directives do, so no reuse rule changes. It is recorded in the module's metadata, so the `.wir` carries the
fingerprint it was built from and no sidecar file exists. The fingerprint is a
reproducible function of the inputs: two hosts that build the same inputs write the same
`.wir` bytes (PC-5).

*Spelling (B9.5):* `computeCampBuildFingerprint` (`camp-service`) hashes, with a length before every text, the
tag `camp-build 1`, the compiler identity text (`campCompilerIdentity`: beta stage, WIR image version,
`camp.api` schema), the compiler executable's digest (below), the build mode, the project's
sources in the graph's order (path under the build file's directory, then the text with `CR LF` read as `LF`),
its directives except the output, publication and artifact directories, the definitions of the command line
(they can change any project), and for each reference its name and its own build fingerprint. A project
that nothing references is not affected by an edit of its consumer. The 64 hexadecimal characters are the
`build_fingerprint` column of the module row (schema 1.6); `campc build -o` records it, and
`CompilerMetadataArtifact.copyBuildFingerprint` reads it.

*The compiler binary (B10S):* `campCliCompilerIdentity` hashes the raw bytes of the running compiler executable
with SHA-256, once per process. A different commit, a missing or dirty `campc.stamp`, a changed file time, or moving
an identical executable does not change this identity. Different executable bytes do, including equal-size changes.
An unreadable executable has *unknown* identity: the build never reuses a project `.wir` and says why. The stamp
written by `tools/stamp-compiler.sh` (`.ps1` on Windows) remains the source of the commit printed by `--version`.
Separately built compilers may have different executable bytes even at the same commit. Tools comparing their WIR
outputs, such as `tools/compare-outputs.sh`, name a common identity in `CAMP_COMPILER_IDENTITY`; it wins and is
trusted, and the caller vouches for equivalence. With that common identity, the same inputs still produce the same
WIR bytes across hosts (PC-5).

**Reuse.** A build reads the existing `.wir`, recomputes the fingerprint and compares.
Equal means reuse, and the build says why (`up to date: <name> <short fingerprint>`).
Missing, unreadable, corrupt or different means rebuild for a project reference, and an
error naming the file and the fix for a `-r` reference (a `.wir` reference is never
rebuilt). The old output is replaced only by a complete new one.

Stage and module: both fingerprints and the reuse rule, B9.5 (`camp-build`,
`camp-service`, `camp-metadata`); `targetFingerprint` removed from the identity, B9.4
(`camp-service`).

## 10. What a `.wir` may never contain

Each item is checkable. The check that catches it is named.

| A `.wir` never contains | Caught by |
|---|---|
| A selected or resolved target, or its identity | PC-1: no module before Waystone's materializer refers to one. PC-5: a target would differ between hosts. |
| A pointer width or any pointer-sized quantity as a number | PC-2: materializing for 4-byte and 8-byte pointers changes the value that depends on it. |
| A layout: a struct size, a field offset, an array stride, a padding byte count, or a byte array standing for a by-value field | PC-2 (offsets and sizes differ by target) and PC-1 (no `getDataLayout`-style query). |
| A chosen `requires` or `configured(...)` branch | PC-3: both alternatives of the standard library are present, each under its condition. |
| An absolute or host-specific path, a user, machine or temporary-directory name, or a time, in strings, metadata or debug records | PC-4's test scans the strings and metadata of the image it runs. PC-5: any of them would differ between hosts. |
| A host address, a handle, a process identifier, or a resolved native library | PC-4 (the disk and memory runs agree) and the materialization rule that these exist only in a materialized module. An image's `camp.imports` rows name a provider alias and a logical library (a bare name); a library the build wrote as a file is recorded by its alias alone, and the PC-4 test scans for the path. |
| A target fingerprint, or a materialized side table | PC-1 and PC-5. |

The PC-4 string scan is part of B9.4's PC-4 test, not a seventh check.

## 11. Waystone limits to raise

The loader's v1 limits (loader.md, last paragraph) are fixed arrays sized for one small
program. The contract needs them replaced by sizes taken from the inputs, with one
configured ceiling on memory.

| Limit today | Where | Why it is too small | Contract requirement |
|---|---|---|---|
| 8 modules | `WIR_RUNTIME_LINK_MODULE_CAPACITY` | A program, the standard library, an `ext-*` library or two and a few project references already reach 8 | At least 64 |
| 64 resolved edges | `WIR_RUNTIME_LINK_EDGE_CAPACITY` | An edge is one imported function; the standard library alone is imported by hundreds of functions | One per active `WIR_MODULE` import, counted from the images' `IMPORTS` sections, with a ceiling |
| 64 selected facts | `WIR_RUNTIME_SELECTED_FACT_CAPACITY` | The built-in vocabulary, the host's facts and each module's flags | At least 1,024 |
| 256 startup values | `WIR_RUNTIME_STARTUP_VALUE_CAPACITY` | Symbolic layouts (B9.4) put every size, alignment, offset and stride in a module's constants | One per bound constant of every module, counted from the images, with a ceiling |
| 64-character names | `WIR_RUNTIME_LINK_NAME_CAPACITY` | A link name can be 1,024 bytes (5.1 rule 2); a module name 128 | 128 for module names, 1,024 for link names |
| 512 characters of name storage | `WIR_RUNTIME_LINK_NAME_STORAGE_CAPACITY` | Same | Sized from the names present |

The numbers are the contract's starting values. B9.6 measures the standard library, the
`ext-*` libraries and the B9.7 programs and records the real counts in
`docs/runtime/loader.md` and in Waystone open item row 2, which this document names as
its owner. A limit that is still exceeded reports `CAPACITY_EXCEEDED` and says which
limit.

Also for B9.6: the loader's inspection arrays (`links`, `startupValues`, `facts`) become
growable, and the one `selectedFacts` list becomes the result of evaluating every
module's formulas (section 7, rule 7).

## 12. Who does what, and when

| Item | Stage | Module |
|---|---|---|
| Module name recorded in the image; identity is the name, never a path (3.2) | B9.4 | `camp-metadata`, `camp-cli`, `camp-wir` |
| `targetFingerprint` removed from the identity (section 1) | B9.4 | `camp-service` |
| Project flags recorded as fact declarations and formulas (7.7); dependency facts carried in the image (open item row 1) | B9.4 | `camp-wir`, `wstn-emit`, `wstn-bind`, `wstn-materialize` |
| Link-name text, one export per visible callable, one import per callee, conditions on imports (5.1) | B9.5 | `camp-lowering`, `camp-wir` |
| Roots of a library project (4) | B9.5 | `camp-lowering` |
| Interface with layout-only members, interface and build fingerprints (6.4, 8, 9) | B9.5 | `camp-metadata`, `camp-semantics`, `camp-service` |
| Reuse of an up-to-date project `.wir`, `-r` binding, graph name and cycle errors (3.4, 7.3, 9) | B9.5 | `camp-build`, `camp-service`, `camp-cli` |
| Implicit `std` reference to `lib/std` (owner decision 6) | B9.5 | `camp-build`, `camp-cli` |
| Global imports and exports (5.2) | B9.6 | `wstn-core`, `wstn-emit`, `wstn-bind`, `wstn-runtime` |
| The interpreter calls through an import into the provider module | B9.6 | `wstn-runtime` |
| Shape and interface-fingerprint checks; the module name in the image (3.2, 5.3) | B9.6 | `wstn-runtime`, `wstn-core` |
| Errors that name consumer, provider and link name; `DUPLICATE_FACT` (7.6, 7.7) | B9.6 | `wstn-runtime` |
| Limits replaced by input-sized tables (section 11) | B9.6 | `wstn-runtime` |
| `run` and `test` load the root, every `--project-reference`, every `-r` and `std` through `linkWirRuntimeModules` | B9.6 | `camp-cli`, `camp-service` |

## 13. Documents this contract changes

- `camp-build/README.md`: references, name checks, the build fingerprint (B9.5).
- `camp-wir/README.md`: imports, exports and what a module contains (B9.4, B9.5).
- `camp-metadata/README.md`: the module record, the interface and its fingerprint (B9.4, B9.5).
- `camp-cli/README.md`: loading at `run` and `test` (B9.6), native providers of an image (ticket 5189).
- `wstn-runtime/README.md` and `wstn-waystone/docs/runtime/loader.md`: the link checks,
  global linking and the new limits (B9.6).
- `camp/hq#701` tracks Waystone's fixed result workspaces and the measurements
  that would warrant revisiting the limits above.

Each of those documents gets a short section that points here at B9.3 and states what the
module owns; the stage that implements an item rewrites its section.

## 14. Native providers of an image (ticket 5189)

An image records the `--import` lines of its own build in the optional, preservable metadata set `camp.imports`
(`CIMP`, 1.0, table `IMPORT`; a reader that does not know it skips it, so this is no WIR version change, and the
interface fingerprint does not cover it). A row holds:

| Column | Meaning |
|---|---|
| `alias` | The provider name the module's native calls use, the default (the library's file name without directory and extension) applied |
| `library` | The library when the build wrote a bare name; empty when it wrote a file |
| `condition` | The formula text of `--import{...}`; empty means always |
| `declaring_module` | The module whose build wrote the line (the image's own name) |
| `flags` | Bit 1 `PATH`: the build named a file, which the image does not keep |
| `ordinal` | The position among the module's lines |

The consumer decides, when the session starts, on the host it runs on:

1. A line is selected when its formula is true under the final configuration (the images' flags are declared in it) and the
   facts of the target the session runs on. One `.wir` therefore serves every host.
2. Providers have a rank, highest first: the command line, the root's build files, referenced projects' build files,
   images' lines. A higher rank replaces a lower one for an alias. Images of project references are not read: the
   build graph supplies their lines.
3. Two images that select one alias with different libraries are an error naming both modules. A `PATH` line that nobody
   supplies is an error naming the alias and the module. A library the host cannot open is an error naming the library, the
   alias and the module. All three are reported before the session runs any initializer.
   Image rows that select the same alias and resolve to the same library share one provider.
4. `campc run FILE.wir` reads the program's own lines in the same way.
5. A name with no directory or extension is a logical library. The host loader resolves it as `X.dll`, `libX.so`,
   or `libX.dylib` on its standard search path. The `c`, `m`, and `kernel32` mappings stay in place. A name with
   a directory or extension names a file.

The rule that a `.wir` contains no host path (section 10) holds: a file's path is never recorded, only the alias that
needs a provider.
