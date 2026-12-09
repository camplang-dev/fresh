# Design note: the v1 package contract

Written for B10P.1 (BETA-027). **Status: proposed, awaiting the owner's approval** (queue entry Q-09). Nothing in B10P.2
or later is a stage commit until a steering file approves it. It fixes the model that B10P.2 to B10P.6 build and the
vocabulary that B10N.9 must not collide with. Sources: compiler plan sections 16.1, 17.9 and 18.5; program gate P4.3;
B6.9 (`camp-packages`); `design/MODULE_LOADING_CONTRACT.md`; the accepted bootstrap proposal 019 (source-only package
publishing), which beta keeps where it fits and changes where portable `.wir` packages need more.

## 1. What a package is

A **package** is one library, published as one immutable file: its **portable `.wir`** (the file `campc build` writes,
rule 1) with its complete Camp metadata, whose `camp.package` metadata set carries the manifest (section 5). There is
no archive, no source tree and no separate documentation (owner ruling, 2026-12-09). A package is identified by a
**name** and a stable **identity**, selected by an exact **version**, and checked by two hashes: the **file hash** (the
SHA-256 of the file, what restore downloads) and the **`.wir` content hash** (what the compiler and the loader compare
with the producer-written WIR header; this is the `sha256` that B6.9's lock check already reads). Restore, install/upgrade
and explicit verification recompute that hash and validate the complete image.

Everything below follows from these rules, which are the plan's owner decisions applied:

- A package carries portable `.wir` and never a target-specific variant. Native variants extend this model after B10N.9
  and never replace it.
- Build, run, test and the language server **never** restore, download, write a cache or rewrite a lock (B10P owner
  decision "no implicit restore"). Only the commands in section 6 write anything.
- One resolver (B6.9). B10P extends it; no second resolver exists.
- Package publication and native publication are different operations with different words, types, manifests and files
  (section 9).

## 2. Decisions

Each decision has a recommendation (what B10P.2 starts to build) and the alternatives rejected. The approval answers
D1 to D12 together; a change to any of them is a change to this document first.

### D1. Repository forms

**Decision.** Two forms, one layout: a **directory feed** (a local or network-share directory) and a **static HTTPS feed**
(the same directory served read-only over HTTPS). A feed is read through `--use-source NAME LOCATION`, where LOCATION is a
path or an `https://` URL. The layout is the one of proposal 019:

```text
<feed>/<package-name>/versions.ini                  the catalog of that package
<feed>/<package-name>/<package-name>_<version>.wir   one package file per version
```

There is no registry server, no search, no index of packages and no upload protocol in v1. Publication writes to a
directory feed (section 6); an HTTPS feed is made by serving or copying that directory with any tool the owner of the feed
already uses. Plain `http://` is refused except for a loopback address (tests). A source is local configuration and never
appears in a lock.

**Why.** It is the smallest model that has a trust story, runs offline, tests on macOS with no server and matches the
bootstrap users already know. **Rejected:** a registry service (an operational promise the project cannot keep yet);
git-based sources (no integrity story beyond the host's); a package index file (cannot be kept consistent across
independently served feeds).

### D2. Names, identity and versions

- **Name:** lowercase ASCII letters, digits and `-`, starting with a letter, at most 64 characters. Names are compared
  exactly. (`ext-json`, `textlib`.)
- **Identity:** 32 lowercase hexadecimal digits (128 random bits), minted once by `campc package` the first time a
  project is packaged and then kept in the project's tracked `package.ini` (section 5). It never changes. Two sources that
  offer one name with different identities are an error unless the lock already names the identity; the identity, not the
  name, says "the same package".
- **Version:** `MAJOR.MINOR.PATCH`, each a decimal number without leading zeros. There are no pre-release or build
  suffixes in v1. A request is a prefix: `1`, `1.2` or `1.2.3` (the rule `packageVersionMatches` already implements); no
  request selects the highest published, unyanked version.
- **Immutability:** a published (name, version) never changes. Publishing a version that exists is an error, whatever the
  bytes; a corrected package is a new version. The catalog never lists two files for one version.

**Why.** Prefix requests and exact selection are what 019 settled and B6.9 tests; adding ranges or pre-releases adds a
resolver that backtracks, which D5 rules out. **Rejected:** author-chosen identities (collisions and squatting need a
registry to settle); content-derived identities (a package would change identity with every release).

### D3. Contents, and one image per package

**Decision.** A package is **one `.wir` and nothing else**: the portable image `campc build` writes, with the manifest in
its `camp.package` metadata set (section 5). It holds no source and no documentation; the library's source and docs belong
to the library's own repository (`source-url` points at it).

A package is **one `.wir`**. A library made of several projects is several packages that `--use` one another. **There is
no merged image in v1 and no merge command.** A package project may not name a `--project-reference` or an `-r` outside
itself: `campc package` rejects it with a message that says to package the dependency and `--use` it. Each package thus
loads as one module of the program, with its own module identity, interface fingerprint and `DEBUG_LOCATION` rows, so the
loader (B9.6), the debugger (B10D.7) and the diagnostics need no new case.

**Why.** Merging would change module identity, initialization order and fingerprints, would break per-module debugging, and
the plan allows merging only if packages need it; none does. A container around one file added a format, a reader and a
second hash for no consumer, and the image already carries its own metadata. **Rejected:** a zip archive around the image;
a merged image per package; several `.wir` per package (it makes the lock and the cache keys structured for no consumer).

### D4. Integrity, identity of content and trust

**Decision.** v1 integrity is **hash pinning**, not signing.

1. The catalog records, per version, the SHA-256 of the package file. A restore downloads it beside its final place as
   `NAME.wir.partial` and renames it only when its file hash and its image verify; a file that does not verify is deleted
   after its error is reported.
2. The lock (`packages.ini`) records the identity, the version, the `.wir` content hash (`sha256`) and the file hash
   (`file`). Once a package is locked, the lock is the authority: a catalog, a mirror or a cache that offers different
   bytes for the locked version is an error, never an update.
3. Ordinary use compares the stored `.wir` content hash against the lock, the identity and version against the
   metadata, and the supported schema/language/runtime contracts, complete-interface marker and dependency closure.
   Container and typed-table bounds remain checked. Restore and `--verify` additionally recompute content hashes
   and verify WIR and the complete metadata schema. Successful checks are retained for the invocation's immutable inputs.
4. The first restore of an unlocked dependency is trust on first use: the lock it writes is committed, and review of that
   diff is the trust decision.
5. **Signing is not part of v1.** The catalog and manifest carry `format=1`; a reader rejects an unknown major format, so
   signed catalogs can arrive as `format=2` without v1 readers ignoring a signature they cannot check.

**Why.** It gives repeatable restores, detects substitution after the first restore and corruption at any time, and needs
no key management that nobody can operate yet. **What it does not give,** stated plainly: it does not authenticate who
published the first copy, and it does not prove freshness (D7 covers replay of a stale catalog). **Rejected:** signing now
(a key-distribution and revocation design is a project of its own); trusting the catalog alone (it is mutable by whoever
serves it).

### D5. Resolution

The resolver is the one of 019. Direct dependencies come from the `--use` lines; transitive ones from each selected
version's `use=` list in the catalog and manifest. An existing lock is reused unless the package is named by `--upgrade` or
becomes incompatible. An unlocked dependency gets the highest version that satisfies every request. If two requests cannot
be met by one version the result is a **conflict diagnostic naming both requesters**; there is no backtracking and no
silent choice. Two versions of one package never coexist in one build (a conflict, not a duplicate module).

### D6. Yank and recovery

- **Yank** marks a version in the catalog, `yanked=<one-line reason>`. A yanked version is **not selected by a new
  resolution** (an unlocked dependency or `--upgrade`). A lock that names the exact version and hash still restores it,
  with a warning that names the reason, so a published build stays reproducible. `unyank` removes the mark. A yank never
  removes bytes and never changes a hash.
- **A withdrawn package file** (the feed no longer serves a locked version) is the error `locked but unavailable`, which names
  the package, the version and the sources consulted. Recovery is explicit: add a source that serves the same identity,
  version and hash (the hash proves it is the same file), or `campc restore --upgrade NAME`, which selects another
  version and changes the lock.
- **Content damage in a cache entry** is detected by `--verify` or restore; ordinary use trusts its stored hash. A
  restore verifies the installed file and replaces it atomically (by rename) from a verified download.
- **A failed restore changes nothing:** each download is written as `NAME.wir.partial` beside its final place and renamed
  into place only when it verifies; the lock is written last, by an atomic rename, and only when every package verified.

### D7. Replay and rollback

A catalog carries a monotonic integer `serial`, increased by every publish, yank or unyank. A restore records the highest
serial seen per source, with the hash it listed for each version, in one file in the project, `packages/feeds.ini` and **refuses a catalog with a lower serial**
(`catalog is older than the one seen`), and refuses a catalog that lists a different file hash for a version it
already listed. Re-serving an old file for a locked version fails the lock check anyway. This detects replay and
rollback for a user who has seen the feed before; a first contact cannot be protected without signing (D4).

### D8. Authentication

- Reading a public feed needs no credential.
- A private HTTPS feed may require a bearer token. The token comes **only** from the environment variable
  `CAMP_SOURCE_TOKEN_<NAME>` (the source name uppercased, `-` replaced by `_`), is sent only over HTTPS, and is never
  written to a lock, a cache, a catalog, a manifest, a log, a diagnostic or a build file. A `--use-source` line carries
  no secret by construction.
- A missing or rejected credential (HTTP 401 or 403 from the source) is the diagnostic `source requires a credential`
  that names the variable to set. It never prompts and never retries with other credentials.
- v1 has no publish-over-the-network and therefore no write credential. Writing to a directory feed uses the operating
  system's own access control.

### D9. Provenance

The published manifest records, informationally and never as a compatibility check: the producer's tool and version
(`campc/<version>`), the language version, and an optional `source-url` and `source-revision` that the author writes in
`package.ini`. It records **no path, host name, user name, time or environment**, so identical logical inputs from the
same compiler give the same package bytes whatever the machine. The `.wir` content hash is in the image's own header.

### D10. Versions of Camp, Waystone and packages are independent

The manifest `requires` section records the contracts the package was built against: `camp-language`, `camp-api-schema`
(`camp.api`), `wir-format` (the portable WIR feature level) and the capability names the image needs. Restore and use check
each against the running compiler and its Waystone and report a **structured diagnostic naming the contract, the package's
value and the compiler's value** before unsafe use. A newer compatible minor is accepted; an unsupported major is an
error. Camp and Waystone versions need not move together; a package built by an older compatible compiler stays usable.

### D11. Offline use and dry runs

`campc restore --offline` uses only the project's `packages` folder and contacts no source; a locked package
that is cached verifies and succeeds, one that is not fails with `locked but not installed`. `campc restore --dry-run` and
`campc package --dry-run` print what would be read, written and changed (packages, versions, hashes, paths) and write
nothing, not even a scratch file. Build, run, test and the editor are always offline.

### D12. Where files live

| Item | Place | Tracked |
|---|---|---|
| `package.ini` (authoring manifest) | beside the library's `.campbuild` | yes |
| `packages.ini` (lock) | the consuming project's root | yes |
| installed packages | `<project-root>/packages/<name>/<version>/<name>.wir` | no |
| feed state (serials and listed hashes) | `<project-root>/packages/feeds.ini` | no |
| sources | `--use-source` options in commands, build files, source preludes, or global configuration | build file yes |
| tokens | the environment only | never |

There is no dot-folder under `packages/`. A `cache/pkg` or `cache/feeds` folder of an older layout is not read; restore says so once and leaves it for the user to delete. The standard library is the compiler's own image
(`lib/std/std.wir`) and is not a package.

## 3. Compatibility with the lock that B6.9 reads

The existing lock sections keep their three keys, with `sha256` meaning the **`.wir` content hash**, exactly as
`findPackageLock` and the `packagesLockMismatches` test use it:

```ini
[textlib]
identity=<32 hex>
version=1.2.0
sha256=<64 hex: the .wir content hash>
file=<64 hex: the SHA-256 of the package file>
```

`file` is new and required once restore exists; a lock without it still verifies a package that is already installed
and tells the user to run `campc restore` to complete it. Source names are never recorded.

## 4. Command-line vocabulary

| Spelling | Meaning | Writes |
|---|---|---|
| `--use NAME[@REQUEST]` | a package dependency of a project (build file or command line) | nothing |
| `--use-source NAME [LOCATION]` | a named source (path or `https://`), local configuration. The command line requires `LOCATION`. | nothing |
| `campc restore PROJECT [--upgrade [NAME[@REQUEST]]] [--offline] [--dry-run]` | resolve, verify and install, then write the lock | `packages/`, `packages.ini` |
| `campc package PROJECT [-o DIR] [--dry-run]` | build the project into its package `.wir` from its `package.ini` | `NAME_VERSION.wir` in DIR |
| `campc package publish FILE.wir --to FEED` | add a package file to a directory feed: file, then catalog, atomically | the feed |
| `campc package yank NAME VERSION --reason TEXT --in FEED` | mark a version | the catalog |
| `campc package unyank NAME VERSION --in FEED` | clear the mark | the catalog |
| `campc package verify FILE.wir` | check a package file against its manifest and hashes | nothing |

`campc help` lists them with these words. The verbs are `restore` and `package`, as B9 reserved; no package command uses
the word `native`, `publish` appears only as `package publish`, and no command writes a package as a side effect of
another. `campc package` never publishes; `campc package publish` never builds.

## 5. File formats

All are UTF-8 INI with `#` comments and a `format=1` key. A reader never skips what it cannot interpret: an unknown key,
section or format major in a manifest or catalog is an error.

**`package.ini` in the project (authoring):**

```ini
[package]
name=textlib
identity=b3570b68026a47d79548bf949ba58f7e
version=1.2.0
description=Text helpers.
license=MIT
source-url=https://example.org/textlib
```

**The manifest in the package (published)** is not a file: `campc package` builds the project and writes the same
fields into the image's `camp.package` metadata set, one `package` row (`name`, `version`, `identity`, `description`,
`license`, `source-url`, the producer of D9 and the Camp language major of D10) and one `use` row per `--use` line of the
project's build file. The `camp.api` schema major and the WIR format major of D10 are the image's own. A reader takes the
manifest from the image; an image with no `package` row is a module, not a package.

**`versions.ini` (catalog):**

```ini
[package]
format=1
name=textlib
identity=b3570b68026a47d79548bf949ba58f7e
serial=7

[1.2.0]
sha256=<file hash>
src=textlib_1.2.0.wir
use=ext-ansiterm@1.2
yanked=
```

## 6. What may write, and where

Only these operations write, and each is explicit, bounded and atomic:

| Operation | Writes | Never writes |
|---|---|---|
| `restore` | `NAME.wir.partial` beside the final place; verified files by rename; `packages/feeds.ini`; `packages.ini` last | a build file, a source file, anything outside the project |
| `package` | the package `.wir`, by rename, in the named directory | the project, its `packages` folder, the lock |
| `package publish`, `yank`, `unyank` | the feed's package file and catalog: file first, catalog by rename last | the project |

A failed, cancelled, conflicting or corrupt operation leaves the destination as it was: no partial file, no catalog
that lists a missing file. Concurrent publication to one feed is serialized by creating the lock file
`<feed>/<name>/.publish` exclusively (success means held; the standard library's directory creation accepts an existing
directory, so a directory could not be the lock); a held lock is an error, never broken. A package file that an interrupted
publish left unlisted is finished by publishing the same bytes again and refused for other bytes.

## 7. Diagnostics every contract has

Each is a structured diagnostic with a stable code (numbers assigned in B10P.2 from the next free block), the package, the
version, the source and the one action that fixes it: `package not installed (run restore)`, `locked but not installed`,
`locked but unavailable`, `lock mismatch` (identity, version, `.wir` hash, file hash), `catalog format unsupported`,
`catalog older than seen`, `catalog changed a listed hash`, `source requires a credential`, `package file corrupt`,
`manifest invalid`, `contract mismatch` (D10), `identity ambiguity`, `version conflict` (D5), `version exists`
(publish), `version yanked` (warning on a locked restore; error on a new request that names only yanked versions).

## 8. Tests that model the contract (B10P.1, macOS)

A model of the contract, with no network and no real feed, in `camp-packages`: compatible and conflicting requests
(D5), a corrupt package file and a corrupt `.wir` (D4), a missing credential (D8, with a fake source answering 401), replay of
an old catalog and a changed hash (D7), yank and recovery including a withdrawn package file (D6), offline use (D11) and a
package built for another language or `wir-format` major (D10). They run against the resolver data types, and B10P.2 to
B10P.5 reuse them against the real commands.

## 9. Package and native publication cannot be confused

| | Package (B10P) | Native (B10N.9) |
|---|---|---|
| Verbs | `restore`, `package` | its own, chosen in B10N.9; never `package` or `restore` |
| Artifact | the portable `.wir` with a `camp.package` manifest | executable, static or shared library with a target |
| Manifest | the image's `camp.package` set (authored in `package.ini`) | the plan's own manifest, never named `package.ini` |
| API types | `Package*` (`PackageLock`, `PackageManifest`, `PackageCatalog`) | `Native*`/`Aot*` (the B10N.1 extension-owned plan and sinks) |
| Chooses a target | never | always, at publication |
| Config | `--use`, `--use-source` | `--import`, `--link`, `--framework` and the native request |
| Help | listed under "Packages" | listed under "Native artifacts" |

A native variant added later to a package would be a **second file beside the package `.wir` with its own manifest and hash**,
selected by an explicit native request; the portable `.wir` stays the only file a build or run ever loads on its own.

## 10. What could still change B10P.2

B10P.2 (consumption and restore) can start before approval only on what these cannot change: the lock reader with the
`file` key, the loader of an installed `packages/<name>/<version>/<name>.wir` file, the `--use` aggregation and the
restore-oriented diagnostics. It waits for the approval on the package file (D3), the catalog and manifest keys (section
5), the source forms (D1) and the credential rule (D8), because each fixes a format.

## 11. Open points for the owner

1. D4: is hash pinning with trust on first use enough for v1, with signing reserved as `format=2`?
2. D7: is a per-source serial in the user cache acceptable state, given that build, run and test never touch it?
3. D1/D8: is a bearer token from the environment the right minimum for private feeds, or should v1 refuse private feeds?
4. D3: one `.wir` per package and no merged image, with packages that `--use` one another for multi-project libraries.
5. D2: no pre-release versions in v1.
