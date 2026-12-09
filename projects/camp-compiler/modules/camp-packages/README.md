# Camp Packages

`camp-packages` resolves immutable source-project and WIR dependency inputs.
Ordinary resolution is read-only: it verifies the portable lock, WIR SHA-256,
language/runtime compatibility, and complete Camp metadata before exposing any
declaration. Public metadata is imported lazily by stable declaration key.
Generated declarations are imported only when their serialized expansion
contract permits Camp lookup. Configuration-aware source-name and flattened
callable-identity queries reconstruct the same public expanded declaration
surface from `camp.api`, including inactive, inaccessible, ABI-only, and
ambiguous-name outcomes. Package views retain origin, addressability,
collision-domain, and recipe facts for dependency diagnostics and binding.

Receiver and owner-qualified static extensions are queried by their serialized
target type and member name rather than as unqualified declarations. This
preserves extension visibility, availability, and ambiguity outcomes while
keeping ordinary source-name lookup free of extension-only members.

Discovery, acquisition, restore, and lock mutation remain explicit host actions;
this module does not perform them as a side effect of build or editor queries.

`splitPackageReferenceMode` separates a case-insensitive `:static`, `:shared` or `:api` suffix from
`NAME[@VERSION]`. Acquisition uses the name and version alone, so the suffix does not change a locked version or
its cache location. Resolved dependency descriptors retain the link mode for native publication; source-project
descriptors retain the mode of their graph edge. This module does not link native artifacts.

Direct static references: `camp-core`, `camp-build`, `camp-syntax`,
`camp-symbols`, `camp-target`, `camp-semantics`, `camp-expansion`,
`camp-metadata`, and `wstn-core`. Source and package inputs are normalized to the same public
declaration and diagnostic projection before a consumer can query them.

## The v1 contract model (B10P.1)

`design/PACKAGE_CONTRACT_DESIGN.md` fixes the package contract. This module holds the part of it that needs no file or
network: the strict `versions.ini` catalog reader and version selection (highest unyanked match, yanked versions only for
an exact locked restore), name, identity, version and hash validation, replay and changed-hash detection by catalog serial,
the restore plan (cache, download, offline, withdrawn or changed package files), the independent Camp, API-schema and WIR-format
contract check, the credential rule (a source's token variable `CAMP_SOURCE_TOKEN_<NAME>`, HTTP 401 and 403 as a missing
credential, acceptable source locations), the authoring `package.ini` check that refuses any key outside its set, and the
package command words. Each is a pure function over values the caller already read; B10P.2 and B10P.3 call them from
`restore` and `package`, so the commands and the tests share one rule.

## Package file and restore (B10P.2)

A package is one `.wir` (`design/PACKAGE_CONTRACT_DESIGN.md`, D3): `NAME_VERSION.wir`, whose `camp.package` metadata set
(`camp-metadata`) holds the manifest, so there is no archive layer and no `package.ini` in the package. `camp_package_manifest.camp`
reads that manifest from an image (`readPackageManifest`); `camp_package_inspect.camp` is the complete check (`inspectPackageImage`:
the image reads, its content hash and Camp metadata verify, the manifest is complete, and the Camp language, API-schema and WIR-format
majors are the compiler's) and `hashPackageFile`, the SHA-256 of a package file. `camp_package_restore.camp` holds the text-only
helpers (a build file's `--use` lines, a `use=` list, a lock section). `camp_package_restore_engine.camp` is `restorePackages`, the
public entry the CLI's `restore` command calls: it needs `STD_FILE`, reads directory feeds, and is the only code here that writes
files into a project. It installs `packages/NAME/VERSION/NAME.wir`, keeps the serial and the listed hashes of every source in one
file, `packages/feeds.ini`, writes each download as `NAME.wir.partial` beside its final place and renames it when it verifies, and
deletes a download that does not verify after reporting why. Tests of the engine run against feeds and projects under
`tmp/camp-packages-restore-*`.

Restore, install, upgrade and `package verify` request the full WIR content-hash,
WIR semantics and Camp metadata checks. Ordinary build, run and test consumption
trusts the stored image identity and compares it with the lock; `--verify` adds
the full content checks. File presence, format and package compatibility checks
remain part of ordinary consumption.

### Consumption and its memory bound

Build, run, test and the editor consume packages through the CLI's `--use` (see `camp-cli`), never through this module's engine: they
read `packages.ini` and the installed `packages/NAME/VERSION/NAME.wir` and write nothing. The bound B10P.2 names is
structural, and the tests check it: each selected package contributes exactly one read of its portable image (the manifest is in it), the image is kept once (`CampCliReferences.keepImage`, the same image reached again through a `use=` list is skipped by its
content hash), and nothing of an unselected conditional `--use` or of an uninstalled version is opened.
A service `--budget` does not bound this: sixteen packages built under 300 KB, so the figure is not part of the contract.
Tests: `cliUseConsumesManyPackages`, `cliUseFollowsAPackagesOwnDependencies`, `cliUseConsumesAnInstalledLockedPackage`
(conditional selection).

## Packing and publishing (B10P.3)

`readPackageAuthoring` reads a project's authoring `package.ini` strictly (only `name`, `identity`, `version`, `description`,
`license`, `source-url`, each once). `checkPackageProject` refuses a project with no name or version and one whose build file
references a project or a `.wir` outside itself (D3), and `findPackageBuildUse` lists every `--use` of the build file for the
manifest's `use` rows. `campc package` (in `camp-cli`) builds the project with that manifest and writes `NAME_VERSION.wir`, so identical
inputs give identical bytes and hash on every host. `mintPackageIdentity` makes the 128-bit identity when the author has none.
`publishPackageFile`, `yankPackageVersion` and `verifyPackageFile` work on a directory feed under the exclusive
`<feed>/.publish` lock file: the package file and then the catalog (with a higher serial) are written by atomic move, a published
version is never replaced, and a failed or interrupted publish leaves no catalog line that names a missing file.

### Network feeds and the transport

The standard library has no network API, so reading an `https://` (or loopback `http://`) feed needs one thing from the host: a
`PackageTransport`, which fetches one file of a feed. Everything else is policy in `fetchPackageFeedFile`, tested against a fake
transport: the bearer token (`CAMP_SOURCE_TOKEN_<NAME>`, from the environment only) goes to an `https://` source and never to an
`http://` one; a 401 or 403 is `source requires a credential` naming the variable, with no retry; a failure that may pass (timeout,
429, 5xx) is fetched again up to `PACKAGE_FETCH_ATTEMPTS` times; a body of another length than the source announced counts as such a
failure; a file over its limit (`PACKAGE_CATALOG_MAX_BYTES`, `PACKAGE_FILE_MAX_BYTES`) is refused; a changed body fails the
file hash as for a directory feed. `PackageRestoreRequest.transport` is null in every shipped host until a real client exists
(queue Q-12); then `restore` says `https sources are not available in this build`.
