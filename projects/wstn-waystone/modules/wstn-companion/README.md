# wstn-companion

The companion image, the manifest and the checks that stand between a native
library and the link (B10N.7). The format is in
[`docs/targets/native-library-v1.md`](../../docs/targets/native-library-v1.md).

Companion construction and native-library checks verify content by default.
Construction accepts `verify = false`; `NativeLibraryExpectation.skipContentVerification`
lets a consumer trust producer-written identities while retaining container bounds,
required files, target, toolchain and ABI checks. A consumer that already checked
the exact immutable WIR and metadata can set `skipWirVerification` separately,
retaining native header and library checks. Signature queries read bounded
structure and do not themselves certify image integrity.

- `makeNativeCompanion` writes the metadata-only companion of a WIR image: the
  producer's `METADATA_TABLES` plus the language-neutral interface (`STRINGS`,
  `TYPES`, `FIELDS`, `FUNCTION_SIGNATURES`, `FUNCTION_TYPES`).
- `makeNativeCompanionWithMetadata` combines a producer-projected metadata-only
  interface with the source's language-neutral interface, then verifies the
  result. The producer selects configuration and removes its private mappings;
  Waystone preserves the replacement metadata without interpreting its schema.
- `makeNativeCompanionForTarget` settles language-neutral bound types, conditional
  fields and array extents through the binder using an explicit target and complete
  facts. It composes that interface with producer-selected metadata, keeps stable
  source type/function identities, and verifies the result. Only literal constants
  needed for array extents remain; no object storage or initializer is introduced.
  Interned pointer, array and function types whose components were excluded are
  removed transitively. An active field, global or signature needing a removed
  type still refuses publication.
- `writeNativeLibraryManifest`, `parseNativeLibraryManifest`,
  `findNativeLibraryFile` and `findNativeLibraryExport` write and read the manifest
  text: header keys, one `file:` line per published file, one `export:` line per
  export with its signature. A zero-export native library is valid; its file,
  source, companion, configuration and toolchain identity checks still apply.
  `nextNativeLibraryExport` walks parsed exports with one byte cursor initially zero; indexed lookup remains for
  individual queries. Both forms return borrowed text and use the same field parser.
- `writeNativeFunctionSignature`, `writeNativeDataSignature` and `nativeImageHasSignature`
  spell and look up function signatures and `data:TYPE` signatures. Data signatures use the companion's
  type descriptions without adding global storage to it.
- `computeNativeTargetFingerprint` and `writeNativeTargetFactEncoding` hash and
  write the canonical encoding of a target's fact set.
- `checkNativeLibrary` refuses a mismatched file, companion, manifest, source image
  or target before linking, naming the provider and the consumer; a changed file is
  named with both hashes.
- `checkNativeLibrarySource` additionally requires the current source digest and
  regenerates its selected interface from independently projected producer metadata.
  Comparing the complete deterministic companion catches changed aggregate fields
  and producer rows even when the sidecar hashes were updated together. The producer
  bridge still checks export identities and actual C symbol mappings.
- `computeNativeDigestText` and `nativeDigestMatches` give plain SHA-256 digests.

The module depends on `wstn-core`, `wstn-read`, `wstn-write`, `wstn-verify` and
`wstn-target`, `wstn-bind`, `wstn-target-flat64`, and (for its tests) `wstn-metadata` and `wstn-emit`; no `wstn-*`
module references a `camp-*` one. It runs no tool and writes no file: the caller
supplies bytes and text.
