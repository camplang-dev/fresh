# B10P. Packages

Status: sub-segment 2 of 4 of B10 (owner decision, 2026-11-19)  
Depends on: B10D  
Canonical references: compiler Sections 16 (front ends) and 17 (standard library
and packages); program Sections 9–10 and gate P4.3; Waystone Section 9

## Sub-segment outcome

Portable `.wir` libraries can be packed, published, restored and consumed by
name and version. The rest of the work also lands here:

- the Ext libraries as packages;
- `#build` lines and one argument grammar;
- `campc restore` and `campc package`;
- the language server over package dependencies and multi-root workspaces.

## Owner decisions

The B9 and B10 owner decisions apply. In particular:

- **A package carries portable `.wir`.** It holds the same portable WIR that
  `campc build` writes (B9 decision 1), and never a target-specific variant of
  it. Native package variants extend the same identity model after B10N.9.
- **The vocabulary comes first.** It is fixed in B10P.1, before anything
  consumes a package.
- **No implicit restore.** Build, run, test and the language server never
  restore packages or change locks or caches; restore is explicit.
- **One resolver.** B6.9 supplies the one package resolver, locks, API
  reconstruction and conformance model. B10P extends it and creates no other
  resolver.
- **Merging.** Merging several `.wir` files into one is allowed here only if
  B10P.1 decides that packages need it. It is never used by ordinary builds.
- **Testing.** Tests run on macOS; Windows and WSL get builds.
- **Remote feeds are deferred.** The standard library has no network API, so B10P.3 ships the directory transport and a
  fake HTTPS transport that tests use for the credential rule, retries, size limits and corruption cases. The real
  HTTPS transport is ticket `3a1b` (BETA-027 Q-12, steering 03 option (a)); until it exists `campc restore` reports
  `https sources are not available in this build` and names the directory form.

## B10P.1 — Package contract and vocabulary (old B10.1)

Work:

- Decide and freeze the v1 package model:
  - repository or registry forms;
  - naming and versioning, and immutable identities;
  - authentication, and integrity and signing;
  - yank and recovery policy;
  - contents (portable `.wir`, source, documentation; native variants later);
  - provenance;
  - the command-line vocabulary, including `--use`, `restore` and `package`.
- Decide whether a package holds one `.wir` per library or a merged image.
- Keep package publication distinct from native publication (B10N.9).

Tests:

- On macOS: model compatible and conflicting versions, corrupt content, a missing
  credential, replay, yank and recovery, offline use, and independent Camp
  and Waystone versions.

Completion criteria:

- [x] An approved decision names the supported repository forms and the exact
  v1 trust, identity and mutation contracts.
- [x] Package and native publication cannot be confused by API types, command
  spelling, help or manifests.
- [x] Every credential or secret stays outside tracked files, and every
  read-only compiler operation stays free of side effects.
- [x] A commit with trailer `Beta-Stage: B10P.1` is reachable from `HEAD`.

Outcome: the owner approved the contract in `journals/PACKAGE_CONTRACT_DESIGN.md` as written (steering 02 of BETA-027; D1 to
D12). `camp-packages` holds its model: the strict catalog reader and selection, validation, replay and changed-hash checks, the
restore plan, the contract-version check, the credential rule and the authoring-manifest check, with nine tests. A later
change to the archive layout, the manifest or catalog keys or the credential rule needs a new approval.

## B10P.2 — Package consumption and restore (old B9.3)

Work:

- Extend the B6 package service so that a package addressed by its lock
  selects its verified portable `.wir`, optional source and manifest. There
  is no implicit restore during compilation or editor queries.
- Activate `--use` over that service, including conditional selection after
  the final configuration.
- Add `campc restore`.
- Load public indexes before bodies, documentation and inactive
  alternatives.
- Loading a package's `.wir` at startup uses B9.6's loader, unchanged.

Tests:

- On macOS: cover version, lock, integrity, schema and runtime-capability mismatches;
  explicit restore; offline reuse; equivalence between source and `.wir`; and
  bounded reads of many packages.

Completion criteria:

- [ ] A locked package builds, runs and tests from its portable `.wir`
  without source, a generated API header, the producer's compiler or metadata
  JSON.
- [ ] Missing content reports an explicit restore action. Build, run, test
  and the language server change no package root or lock file.
- [ ] Loading declarations first meets the named memory bound, and does not
  load unreachable bodies, documentation or inactive alternatives.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10P.2` is reachable from `HEAD`.

## B10P.3 — Packing, publishing, acquisition and recovery (old B10.2)

Work:

- Implement:
  - deterministic package creation and manifests;
  - atomic publication;
  - authenticated and integrity-checked acquisition;
  - offline cache use and dry runs;
  - yank and recovery;
  - streamed large inputs;
  - `campc package`.
- Publish portable `.wir`, source and documentation first. Native variants
  extend the same identity model after B10N.9.

Tests:

- On macOS: exercise local repositories and the fake HTTPS transport (real HTTPS is deferred to ticket `3a1b`), retries,
  collisions, corruption, interruption, concurrent publication, offline restore and
  clean downstream consumption.

Completion criteria:

- [ ] Identical logical inputs give an identical package identity and
  normalized contents, whatever the producer's path or host.
- [ ] Failed, cancelled, conflicting or corrupt operations publish no partial
  named package and leave existing immutable content unchanged.
- [ ] A clean consumer explicitly restores and builds, runs and tests a
  published package without source or the producer's compiler.
- [ ] Acquisition runs through one transport interface; the directory transport is real and the HTTPS policy is tested against
  a fake transport. The real HTTPS transport is deferred to ticket `3a1b` and is not a criterion of this stage.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10P.3` is reachable from `HEAD`.

## B10P.4 — Ext libraries as packages and one argument grammar (old B9.6)

B9.7 made the Ext libraries build and test with beta. This stage makes them
packages.

Work:

- Complete the approved beta `ext-ansiterm`, `ext-argparser`, `ext-json` and
  other compiler-sponsored Ext surfaces. Each needs idiomatic Camp, caller
  documentation, its own tests, a package, a manifest and provenance.
- Implement `#build` lines.
- Use one grammar and parser for the command line, `.campbuild` files and
  `#build` lines, wherever their shared syntax allows.
- Retire the temporary alpha sponsored-source mapping
  (`journals/provenance/source-files.tsv`).

Tests:

- On macOS: run each package's suite, and downstream consumers of each package both
  from source and from the package.

Completion criteria:

- [ ] Every approved Ext API has an implementation, caller documentation,
  provenance and its own maintained `@test` coverage.
- [ ] Consumers of the source and of the package see the same declarations
  and documentation, and get identical results.
- [ ] The three build-argument surfaces use one parser for their shared
  syntax.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10P.4` is reachable from `HEAD`.

## B10P.5 — Language server over packages and workspaces (part of old B9.10)

Work:

- Support multi-root workspaces, and changes to projects, packages and
  configurations, in `camp-lsp`. Invalidate the right query closure without
  an implicit restore or a full re-analysis of unrelated projects.
- Support hover, definition and completion into package dependencies.

Tests:

- On macOS, language-server transcripts over several projects and packages,
  with project, package and configuration changes.

Completion criteria:

- [ ] Package, project and configuration changes invalidate exactly the
  affected queries, with no implicit restore.
- [ ] Navigation and documentation into a package dependency match the same
  library referenced as a project.
- [ ] A commit with trailer `Beta-Stage: B10P.5` is reachable from `HEAD`.

## B10P.6 — Gate

Work:

- Close the sub-segment: run the macOS suites of the touched modules and
  their golden groups, the Windows and WSL builds, and a README and debt
  review.

Completion criteria:

- [ ] Every B10P criterion is met, and PC-1 to PC-4 pass.
- [ ] A package published on macOS restores (from a directory feed; HTTPS is ticket `3a1b`), and a consumer of it builds, on
  Windows and on WSL.
- [ ] A commit with trailer `Beta-Stage: B10P.6` is reachable from `HEAD`.
