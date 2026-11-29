# B11. Self-Hosting, Independent Releases, and Authority Cutover

Status: implementation segment 11 of 11  
Depends on: B10 (all four sub-segments: B10D, B10P, B10N, B10F)  
Canonical references: all three canonical plans, especially program Sections 3–4 and 11–14;
Waystone Sections 14–16; compiler Sections 19–20

## Segment outcome

Prove reproducible self-hosting, graduate Waystone as an independently releasable
product, package the Camp compiler for all planned host forms, establish later
GitHub/release infrastructure, close every canonical criterion, and deliberately
flip authority from alpha to beta. After this gate, building the compiler to
portable WIR and running and testing it interpreted require no alpha, .NET,
or C compiler. Build the native release `campc` by compiling generated C with
an installed toolchain (B10N step 2). Bring up a new host by compiling the
delivered portable C99 tree for its first `campc` (B10N step 3).

## Entry requirements

- B9 has already established the day-to-day Camp development milestone,
  including portable `.wir` output and direct `.wir` references. B10's four
  sub-segments close debugging and coverage (B10D), packages (B10P), native
  artifacts (B10N), and public clients, hardening and the frozen compiler
  service/API (B10F).
- Alpha and existing external projects remain unchanged/read-only throughout
  bootstrap comparison and cutover preparation.

## B11.1 — Waystone product completion beyond Camp

Work:

- Polish and release-qualify Waystone's standalone WIRS/CLI/library/documentation
  surface completed in B4, and finish the C99 product track.
  Pin/checksum/configure libpng without source edits; compile it
  to verified/bound WIR against WIR-produced zlib; run PNG read, write/transform,
  setjmp/longjmp error, callback, host-call, packaging, diagnostics, and coverage
  fixtures; recalibrate every major C99 area and freeze documented limitations/
  workarounds.
- Verify install/use without Camp while retaining independent version/release
  infrastructure.

Tests:

- Build/assemble/verify/inspect/run/AOT from WIRS, embed as a library, compile/run
  the C99/libpng workload, and install from a clean environment.

Completion criteria:

- [ ] Every Waystone canonical criterion not already closed in B1–B10 is linked
  to a passing result in the criterion ledger.
- [ ] Pinned libpng sources compile without edits, consume WIR-produced zlib, and
  pass read, write/transform, error-path, callback, package/host-call, diagnostic,
  and coverage smokes at their declared platform support levels.
- [ ] A non-Camp WIRS sample round-trips/runs, and zlib/libpng plus all targeted
  package/full Waystone suites pass with a truthful C99 support matrix and every
  remaining workaround carrying a minimal reproduction and approved risk.
- [ ] A clean consumer can install/use Waystone library/CLI/docs without Camp
  compiler files or Camp release metadata.
- [ ] Waystone versioning, release notes, artifact manifest, and publish dry-run
  operate independently of the Camp release.
- [ ] A commit with trailer `Beta-Stage: B11.1` is reachable from `HEAD`.

## B11.2 — GitHub and secure release infrastructure

Work:

- Set up the deferred remote/branch protections, CI matrices, external x86/
  arm64/musl/WASI lanes, provenance/signing/attestation as selected, release
  workflows, and independent Waystone/Camp publish permissions.
- Keep credentials and machine identifiers only in provider secrets or ignored
  `beta/local/`, never tracked files.

Tests:

- Run pull-request, protected-branch, fork/no-secrets, release dry-run, artifact
  verification, failed job, and independent-product permission scenarios.

Completion criteria:

- [ ] Required checks enforce B0/criterion validation plus applicable platform
  matrices before protected-branch merge.
- [ ] Fork/PR workflows receive no publish/signing secret and cannot invoke a
  production release.
- [ ] Waystone and Camp dry-run releases use distinct version inputs,
  permissions, artifact sets, and manifests.
- [ ] A fresh verifier validates hashes/provenance/signatures for every dry-run
  artifact without access to build workspaces.
- [ ] A commit with trailer `Beta-Stage: B11.2` is reachable from `HEAD`.

## B11.3 — Stage-1 bootstrap with pinned alpha

Work:

- Use the exact B1 pinned alpha executable to compile the beta compiler, stdlib,
  Ext dependencies, and required Waystone-facing Camp components into stage 1.
- Capture complete inputs, configuration, targets, extensions, tool identities,
  WIR/native outputs, normalized hashes, and diagnostics.

Tests:

- Rebuild from clean/isolated beta checkouts on each supported bootstrap host,
  compare API/behavior, and inject pin/input mismatches.

Completion criteria:

- [ ] One documented command produces a complete stage-1 compiler from beta
  source using only the pinned external alpha tool plus declared Waystone/system
  inputs.
- [ ] The stage-1 manifest identifies every input/tool/configuration/artifact and
  verifies all hashes before use.
- [ ] Stage 1 passes the compiler conformance, CLI, API, stdlib, and Ext suites
  needed to build stage 2.
- [ ] No file outside beta is modified and no source/package/playground outside
  beta is consumed.
- [ ] A commit with trailer `Beta-Stage: B11.3` is reachable from `HEAD`.

## B11.4 — Stage-2 self compilation

Work:

- Use only stage 1 as the Camp compiler to compile the identical beta inputs into
  stage 2, while using the independently built/pinned Waystone components defined
  by the bootstrap manifest.
- Compare semantics, metadata, WIR, native artifacts, API, diagnostics, and tests.

Tests:

- Clean stage-2 builds on three hosts where supported; normalized artifact and
  complete behavioral comparison against stage 1.

Completion criteria:

- [ ] Stage 2 builds without invoking alpha or any .NET compiler/runtime process,
  as proven by process/input tracing.
- [ ] Stage 2 passes the complete B1–B10 functional suite applicable to built
  compiler artifacts.
- [ ] Every stage-1/stage-2 normalized difference has a deterministic explained
  category and none changes public API or behavior unexpectedly.
- [ ] Stage-2 compiler can independently build the complete beta project graph
  from clean inputs.
- [ ] A commit with trailer `Beta-Stage: B11.4` is reachable from `HEAD`.

## B11.5 — Stage-3 convergence and reproducibility

Work:

- Compile the identical inputs with stage 2 to produce stage 3, normalize only
  documented nondeterminism, and require convergence with stage 2.
- Repeat clean builds across available hosts and verify source/package metadata
  and target-agnostic WIR preservation.

Tests:

- Byte/semantic/API/hash comparisons, perturb build order/paths/timezones,
  cross-host reproducibility, and deliberate nondeterminism fixtures.

Completion criteria:

- [ ] Normalized stage-2 and stage-3 compiler, stdlib, metadata, and package WIR
  artifact hashes are identical.
- [ ] Changing build order, absolute checkout path, locale, or timezone does not
  change normalized outputs.
- [ ] Cross-host differences are limited to documented host-native deliverables;
  target-agnostic WIR and metadata are identical.
- [ ] Any allowed raw-byte nondeterminism has a named format field, normalization
  rule, and independent semantic-equivalence test.
- [ ] A commit with trailer `Beta-Stage: B11.5` is reachable from `HEAD`.

## B11.6 — Six Waystone archives, Camp deliverables, and clean installation

Work:

- Produce the six canonical Waystone archives—Linux x86/x64, macOS x64/arm64,
  and Windows x86/x64—with SHA-256 files and Unix/PowerShell installers. Produce
  separately versioned Camp compiler/stdlib/Ext deliverables, licenses/notices/
  docs/examples, manifests,
  installers/archives, upgrades, uninstalls, and offline verification.
- Exclude source-control-only, cache, tmp, local, alpha, secret, and accidental
  build inputs.

Tests:

- Install/smoke/upgrade/uninstall each artifact in clean macOS, Windows, and Linux
  environments; inventory contents and run offline hashes.

Completion criteria:

- [ ] All six named Waystone archives and SHA-256 files are reproducibly built,
  scanned, independently inventoried, and pass help, WIRS round-trip/run,
  metadata, C99, and supported no-C-package smoke commands.
- [ ] Unix and PowerShell installers pass detection, checksum failure, help,
  dry-run, stable-location, optional-PATH, and post-install smoke tests; Waystone
  remains usable without Camp.
- [ ] Clean installs can compile/check/run the shipped sample without alpha,
  .NET, a C compiler, source checkout, or network access.
- [ ] Package inventory contains no `local/`, `tmp/`, `cache/`, unrequested
  source, credentials, machine paths, or unlicensed input.
- [ ] A commit with trailer `Beta-Stage: B11.6` is reachable from `HEAD`.

## B11.7 — Release qualification and recovery rehearsal

Work:

- Run full three-platform/architecture/legacy/performance/memory/security-
  robustness/API compatibility/package qualification and independent Waystone
  and Camp release rehearsals.
- Rehearse failed publish, rollback/yank/replace policy, corrupted download,
  bootstrap recovery, and disaster rebuild from tagged inputs.

Tests:

- Execute the release checklist in clean environments and the documented failure
  drills without production publication.

Completion criteria:

- [ ] All required primary and external lanes pass from the exact candidate
  artifacts, including platform-specific three-platform paths.
- [ ] Legacy straight compilation and basic-IDE numeric memory/time criteria from
  B10 pass using the release candidate.
- [ ] Failed publish, corrupt artifact, rollback policy, and clean tagged rebuild
  drills each produce the documented verified recovery result.
- [ ] Independent Waystone and Camp candidate manifests can be promoted or
  rejected without changing the other product's release state.
- [ ] A commit with trailer `Beta-Stage: B11.7` is reachable from `HEAD`.

## B11.8 — Canonical criterion and protocol closure audit

Work:

- Re-enumerate every completion criterion in the three canonical plans and
  B0–B11. Close every item due through B11.8, keep B11.9–B11.10 visibly open,
  link closed items to immutable evidence, and allow an otherwise unchecked
  due criterion only
  with `no longer relevant due to planning changes`, `subsumed by <specific
  task>`, or `approved for omission` plus approval/evidence.
- Audit commits, platform policy, comments/docs/READMEs, directory conventions,
  direct-reference policy, and alpha/outside-beta isolation.

Tests:

- Run the criterion validator against complete, missing, duplicate, forged,
  invalid-disposition, and stale-evidence ledgers.

Completion criteria:

- [ ] Every canonical and implementation criterion appears exactly once; every
  item due through B11.8 has passing evidence or one permitted, specifically
  approved disposition, while B11.9–B11.10 remain explicitly open.
- [ ] Every stage through B11.8 has at least one reachable commit with its exact
  `Beta-Stage: Bn.s` trailer; every stage criterion was checked before its B0
  stage box, and every segment's stage boxes preceded its segment box.
- [ ] Testing/commenting/README/refactoring policies have concrete audited
  evidence at every segment gate.
- [ ] A tracked-file scan proves no secret/machine identity/private path and a
  scope manifest proves no alpha/package/playground modification.
- [ ] A commit with trailer `Beta-Stage: B11.8` is reachable from `HEAD`.

## B11.9 — Final architecture, resource, and debt review

Work:

- Review the complete code/dependency/lifetime/target/metadata/bootstrap/release
  architecture against the canonical plans; profile representative compilation,
  IDE, interpreter, and AOT workloads; close gate-blocking debt/refactors.
- Validate public language, internal sparse comments, and operational docs from
  a new consumer/contributor perspective.

Tests:

- Run architecture rules, dependency cycles, ABI checks, resource regressions,
  documentation examples, clean-room contributor build, and debt closure tests.

Completion criteria:

- [ ] Architecture validators report zero forbidden dependency/cycle/ownership
  boundary violations and diagrams match generated graphs.
- [ ] Release-candidate time/peak-memory metrics meet every numeric baseline or
  have an approved canonical change; no unexplained regression remains.
- [ ] All gate-blocking debt is closed with tests; remaining debt has owner,
  priority, rationale, and no contradiction with success criteria.
- [ ] A new clean-room contributor can follow only tracked README/docs to build,
  test, and run the samples without private local instructions.
- [ ] A commit with trailer `Beta-Stage: B11.9` is reachable from `HEAD`.

## B11.10 — Authority flip and independent releases

Work:

- Obtain explicit approval, tag immutable Waystone and Camp releases, publish
  independently, make beta copies authoritative, update planning/status language,
  and retain a documented bootstrap/recovery path.
- Do not alter alpha during this plan; any later archival/rename/change is a
  separately authorized operation.

Tests:

- Install published artifacts from clean hosts, verify signatures/manifests,
  build/test consumer projects, exercise recovery bootstrap, and inspect
  authority/release links.

Completion criteria:

- [ ] Explicit recorded approval authorizes the beta authority flip and names the
  exact accepted Camp and Waystone release identities.
- [ ] Published Waystone and Camp artifacts independently verify and pass clean
  install/smoke on macOS, Windows, and Linux.
- [ ] The authoritative stdlib/Ext/compiler/Waystone source and documentation
  links point to beta releases; no normal build invokes alpha, .NET, or C.
- [ ] Every B0 stage/segment box through B11.9 and every canonical criterion is
  checked or has an allowed approved disposition; B11.10 evidence is complete
  and ready for its post-commit B0 stage/segment checks, and the release report
  is immutable.
- [ ] A commit with trailer `Beta-Stage: B11.10` is reachable from `HEAD`.

## Segment gate and hands-on result

The program is complete only when all B11 and B0 boxes are checked. From a clean
installed environment, these representative commands must work without alpha,
.NET, a C compiler, or a source checkout:

```sh
waystone verify sample.wir
campc check sample/sample.campbuild
campc run sample/sample.campbuild
campc build sample/sample.campbuild --kind executable --target host -o tmp/sample
campc test sample/sample.campbuild
```

The stage-2/stage-3 convergence report must show identical normalized hashes;
the installed C and C# examples must call the compiler service; the Waystone CLI
must work independently; and the release manifests must prove all six canonical
Waystone archives, the Camp deliverable set, and every enabled target outcome.
