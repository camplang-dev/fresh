# wstn-companion

Provisional (B10N.7, queue entry Q-05): the companion image, the manifest and the
checks that stand between a native library and the link. The format is in
[`docs/targets/native-library-v1.md`](../../docs/targets/native-library-v1.md).

- `makeNativeCompanion` writes the metadata-only companion of a WIR image.
- `writeNativeLibraryManifest`, `parseNativeLibraryManifest`,
  `findNativeLibraryExport` write and read the manifest text.
- `checkNativeLibrary` refuses a mismatched artifact, companion, manifest, source
  image or target, naming the provider and the consumer.
- `computeNativeDigestText` and `nativeDigestMatches` give plain SHA-256 digests.

The module depends on `wstn-core`, `wstn-read`, `wstn-write`, `wstn-verify` and (for
its tests) `wstn-metadata`; no `wstn-*` module references a `camp-*` one. It runs no
tool and writes no file: the caller supplies bytes and text.
