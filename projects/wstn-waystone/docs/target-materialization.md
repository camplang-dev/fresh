# Target inspection and materialization

Status: B3 contract, version 1

Waystone separates a portable package role from host materialization. Portable
WIR preserves all conditional declarations and language metadata. A host image
selects one immutable target context, evaluates conditions, freezes roots,
retains only reachable records, and then binds target-owned layouts, specs,
imports, entries, and signatures. Host images are temporary or in-memory
artifacts, not package redistributables.

## Commands

```text
waystone targets [--extension FILE]
waystone target inspect [--extension FILE] [--variant NAME=VALUE] TARGET
waystone materialize [--extension FILE] --target TARGET
                     [--variant NAME=VALUE] [--profile debug|release|aot]
                     -o OUTPUT.wir INPUT.wir
```

`targets` begins with the statically linked built-in extension, optionally adds
one trusted host-native extension, freezes the aggregate, and writes target
records in canonical catalog order. Its first line is:

```text
targets version=1 count=10 extensions=1
```

Each following line has stable fields:

```text
target linux-x64-musl binding=1 interpretation=1 aot=1
```

`target inspect` writes its version, selected target, catalog generation, true
facts in fact-ID order, and a lowercase SHA-256 configuration fingerprint.
Windows accepts `memory=...`, `charset=ansi|unicode`, and the convenience
`unicode=true|false` variant spellings where those dimensions exist.

`materialize` verifies the input, selects the target and variants, and writes a
nonportable WIR image with a required `MATERIALIZATION` provenance section.
The section records the verified source identity, catalog/target/configuration
identity, versioned profile, fragment root, selected counts, and exact cache
key. `verify` accepts the image, while package readers reject it as portable.
Outputs use the CLI's transactional no-clobber publication contract.

## Library policy

`wstn-materialize` defines three versioned profiles. Debug interpretation keeps
selected debug mappings; release interpretation and AOT publication omit them.
All three omit inactive records and apply only light optimization at this gate.
A nonzero requested function creates a fragment containing that function and
its transitive dependencies rather than materializing every module body.

The cache key covers the verified source identity, aggregate catalog snapshot,
retained extension identities, selected target and variants, artifact role,
profile, and fragment root. An exact cache hit returns the stored provenance.

## Extension-author example

Extensions remain trusted host libraries for B3. An author exports the v1
entrypoint described in `target-extension-abi-v1.md`, then checks aggregation:

```sh
waystone targets --extension ./my-target-extension.dylib
waystone target inspect --extension ./my-target-extension.dylib my-target
```

The extension registration supplies target, fact, variant, type/callspec,
conversion, qualifier, FFI, and compile/link records. The builder copies those
records and retains the library for process lifetime. Extension records use no
Camp type-system objects and are aggregated under the same deterministic rules
as the built-in extension.
