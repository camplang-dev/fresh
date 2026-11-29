# Native library companions and manifests, version 1

*Provisional: the format waits on the owner's approval (queue entry Q-05 of the
B10N.7 packet). The module `wstn-companion` implements it as written here.*

A native library built from a WIR image has three files that belong together:
the native artifact, a metadata-only **companion** WIR image, and a text
**manifest**. A consumer checks all three against what it expects before it links
anything.

## The companion

`makeNativeCompanion(sourceImage)` writes a metadata-only image (container
header flag 2) whose `METADATA_TABLES` section is the source image's, byte for
byte, with the same section flags and alignment. It holds no `CODE`,
`FUNCTIONS`, `GLOBALS` or `INITIALIZERS`, so a reader accepts it as the role the
container specification names. Waystone never decodes a producer's metadata
schema: a producer that wants less in its companion (Camp may empty its
`camp.wir-map` set) passes an image already reduced. The call refuses a source
that does not read and verify, and a source with no `METADATA_TABLES`. The same
source always gives the same companion.

## The manifest

UTF-8 text with LF line ends and no trailing spaces. Keys come in this order and
nothing else is allowed:

| Line | Meaning |
|---|---|
| `format: wstn-native-library 1` | The format and its version. |
| `name: NAME` | The library's name, as consumers name it. |
| `kind: static-library` or `kind: shared-library` | The artifact kind. |
| `source-image: DIGEST` | SHA-256 of the source `.wir`. |
| `companion: DIGEST` | SHA-256 of the companion image's bytes. |
| `artifact: FILE` | The artifact's file name, with no directory. |
| `artifact-sha256: DIGEST` | SHA-256 of the artifact's bytes. |
| `toolchain: TEXT` | The C toolchain profile and version that built it. |
| `target: NAME` | The catalog target it was built for. |
| `target-fingerprint: DIGEST` | SHA-256 of the target's fact set. |
| `export: WIRNAME NATIVESYMBOL` | One line per export, in export order: the name the WIR image exports and the symbol the object defines. At least one. |

A digest is 64 lower-case hexadecimal characters. A WIR name or native symbol has
no space, and no two exports share a WIR name or a symbol. Equal inputs give equal
bytes. `writeNativeLibraryManifest` writes it, `parseNativeLibraryManifest` reads
it strictly (it accepts only text a conforming writer could have written), and
`findNativeLibraryExport` reads one export line.

## Checks before linking

`checkNativeLibrary(expected, manifestText, companion, artifact)` runs these in
order and stops at the first failure. It repairs nothing.

1. The manifest parses.
2. Its `name` and `artifact` equal the consumer's, when the consumer gives them.
3. Its `target` and `target-fingerprint` equal the consumer's selected target.
4. Its `source-image` equals the digest the consumer holds, when given.
5. The artifact's SHA-256 equals `artifact-sha256`.
6. The companion's SHA-256 equals `companion`.
7. The companion reads, verifies, and is metadata-only.

Every result carries the provider (the library's name as the consumer knows it)
and the consumer, and, for a mismatch, what the manifest says and what the
consumer expected. `writeNativeLibraryDiagnostic` formats one line:
`native library 'codec' needed by 'app': it was built for another target (found
linux-x64-glibc, expected macos-x64)`.

## Digests

A digest is the plain SHA-256 of the file's bytes. The WIR content hash is the same
algorithm with the header's hash field read as zero; `computeNativeDigestText`
hashes the bytes with that window out of range.
