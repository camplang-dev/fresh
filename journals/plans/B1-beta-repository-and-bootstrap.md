# B1. Beta Repository and Bootstrap Control

Status: implementation segment 1 of 11  
Depends on: canonical plans only  
Canonical references: program Sections 6–11; Waystone Sections 2, 4, 14–16;
compiler Sections 4, 19–20

## Segment outcome

Create the independent `beta/` Git repository, import history without touching
alpha, establish the closed beta project world, pin alpha as an external
bootstrap tool, and make validation/testing reproducible on macOS, Windows, and
WSL/Linux. No compiler feature work begins until this boundary is trustworthy.

## Entry requirements

- The three canonical plans and B0 are present and reviewed.
- The existing alpha, Waystone, package, and playground trees are treated as
  read-only migration inputs.
- Machine-local connection details are available only through an untracked local
  runbook.

## B1.1 — Initialize repository and safety boundaries

Work:

- Initialize `beta/` as its own Git repository without changing any surrounding
  repository/remotes.
- Commit `AGENTS.md`, `.gitignore`, `README.md`, the required beta Camp coding
  style under `docs/`, `projects/`, and `tools/`. Document the future `extras/`
  integration root but do not create or
  populate it initially. Establish ignored root/project `tmp/` conventions and
  keep `local/` ignored.
- Document that alpha/packages/playground outside beta are out of scope.

Tests:

- Run Git root/ignore checks from both the beta root and its parent.
- Create sentinel files under each ignored root and prove none are tracked.

Completion criteria:

- [ ] `git -C beta rev-parse --show-toplevel` resolves exactly to the beta root.
- [ ] `git -C beta check-ignore` accepts `local/private.txt`, `tmp/x`,
  `projects/camp-compiler/bin/x`, `pub/x`, and `cache/x`.
- [ ] `beta/AGENTS.md` contains no host names, account names, credentials, or
  private absolute paths.
- [ ] `beta/docs/camp-coding-style.md` is tracked, linked from `AGENTS.md`, and a
  style-validation fixture accepts its documented example while rejecting
  wrong namespace/filename/indentation and malformed public-doc fixtures.
- [ ] A before/after hash manifest proves no file outside `beta/` changed.
- [ ] A commit with trailer `Beta-Stage: B1.1` is reachable from `HEAD`.

## B1.2 — Canonical plan, criterion, and decision ledger

Work:

- Add tools that enumerate every criterion in the three canonical plans and
  every B-stage criterion/checklist entry.
- Enumerate every decision-to-freeze item in Waystone Section 17 and Camp
  Section 21, assign an owner/resolution stage, and require a decision record,
  affected specification update, and compatibility fixture before that stage's
  freeze point.
- Define closure records and fail on duplicate/missing/unrecognized IDs.
- Record canonical document hashes and precedence over historical plans.

Tests:

- Feed the validator duplicate, missing, invalid-subsumption, and valid fixture
  ledgers.

Completion criteria:

- [ ] `tools/validate-plan.sh` and `tools/validate-plan.ps1` return success on
  the committed planning set.
- [ ] The generated inventory contains every canonical criterion and every
  B1–B11 stage exactly once.
- [ ] The decision inventory contains every Waystone Section 17 and Camp Section
  21 item exactly once with owner, target stage, required records, and status;
  every Waystone W0 item is resolved before B2 begins.
- [ ] Each of four malformed ledger fixtures fails with its expected stable
  diagnostic code.
- [ ] `docs/plan-authority.md` names only the three canonical architecture files
  and B0–B11 as current implementation authority.
- [ ] A commit with trailer `Beta-Stage: B1.2` is reachable from `HEAD`.

## B1.3 — Rehearse history-preserving migration

Work:

- Rehearse Waystone and sponsored Ext imports in ignored temporary clones.
- Compare subtree/filter/rewrite strategies for useful ancestry and blame.
- Produce a deterministic migration manifest and explicit approved exceptions.

Tests:

- Verify representative old commits, authors, tags, file blame, and rewritten
  paths in each rehearsal.

Completion criteria:

- [ ] `docs/migration/history-import.md` records the chosen commands, source
  identities, path map, tag policy, and recovery procedure.
- [ ] At least three representative Waystone files and one file from each Ext
  project retain traceable pre-migration ancestry in the rehearsal.
- [ ] Every lost tag/path/merge has an explicit exception entry and approval
  field; no unexplained loss remains.
- [ ] Repeating the rehearsal from the same inputs produces the same commit map.
- [ ] A commit with trailer `Beta-Stage: B1.3` is reachable from `HEAD`.

## B1.4 — Import Waystone with independent provenance

Work:

- Perform the approved import under `projects/wstn-waystone`.
- Preserve Waystone version/release history while separating future Camp release
  workflows.
- Record the imported implementation/segment baseline without changing it.

Tests:

- Run history, source checksum, build-file, and license/attribution comparisons.

Completion criteria:

- [x] `projects/wstn-waystone` has traceable imported ancestry and a provenance
  manifest naming the source revision.
- [x] Imported source content matches the approved migration transform; every
  content change is isolated to a later stage commit.
- [x] Waystone version and release metadata contains no Camp-version coupling.
- [x] The imported baseline's previously passing tests pass on macOS.
- [x] A commit with trailer `Beta-Stage: B1.4` is reachable from `HEAD`.

## B1.5 — Establish project and module structure

Work:

- Create only immediately useful Waystone/compiler modules from the canonical
  graph; do not create empty placeholder modules.
- Add project READMEs, module `.campbuild` files, source/test roots, and an
  acyclic dependency manifest.
- Enforce naming, flat namespaces, and direct build references.

Tests:

- Run structure/name/dependency-cycle fixtures, including deliberate failures.

Completion criteria:

- [ ] Every created module contains a same-named `.campbuild` and at least one
  real source/test/documentation responsibility.
- [ ] The dependency validator reports zero cycles and zero implicit
  directory/namespace dependencies.
- [ ] Project READMEs list actual modules and direct dependencies exactly as
  reported by the graph tool.
- [ ] Filename and namespace validation accepts all beta sources and rejects the
  supplied nested-namespace/misnamed-file fixtures.
- [ ] A commit with trailer `Beta-Stage: B1.5` is reachable from `HEAD`.

## B1.6 — Seed the closed beta stdlib and Ext world

Work:

- Copy the first coherent stdlib and `ext-ansiterm`, `ext-argparser`, `ext-json`
  sources into beta without editing alpha.
- Preserve/import package history where possible and record file-level alpha
  provenance.
- Comment/omit only declarations explicitly recorded as not yet compilable.

Tests:

- Scan every beta build reference and source path for reach-back into alpha.
- Compare copied files with provenance hashes.

Completion criteria:

- [ ] Each single-module project has `README.md`, `src/`, `tests/`, and its root
  `.campbuild`.
- [ ] Every copied/omitted/commented source unit has a provenance/status entry.
- [ ] No beta `.campbuild`, script, or source reference resolves into alpha,
  packages outside beta, or playground.
- [ ] AnsiTerm exported declarations use the required `Ansi` domain prefixes.
- [ ] A commit with trailer `Beta-Stage: B1.6` is reachable from `HEAD`.

## B1.7 — Pin the alpha bootstrap tool

Work:

- Define an external bootstrap-tool descriptor containing alpha executable
  identity/version/checksum and compatible host requirements.
- Add detection and actionable failure diagnostics; never import alpha source.
- Build the smallest beta bootstrap smoke through the pinned executable.

Tests:

- Exercise matching, missing, wrong-version, wrong-checksum, and unsupported-host
  descriptors.

Completion criteria:

- [ ] `bootstrap.lock` records an exact alpha identity/checksum without a source
  dependency or machine-private path.
- [ ] `tools/bootstrap.sh --verify` and its PowerShell equivalent accept the
  pinned tool and reject all four negative fixtures with stable codes.
- [ ] The pinned tool compiles a beta smoke module into ignored output.
- [ ] The smoke build reads only beta source plus declared external tool inputs.
- [ ] A commit with trailer `Beta-Stage: B1.7` is reachable from `HEAD`.

## B1.8 — Root orchestration tools

Work:

- Implement equivalent build, test, validate, clean, bootstrap, and
  bootstrap-compare entry points for Unix and PowerShell.
- Add plan/dry-run and machine-readable result modes.
- Ensure clean deletes only exact generated roots.

Tests:

- Golden-test command plans/exit codes; run clean against sentinel source and
  generated files.

Completion criteria:

- [ ] Each canonical role has `.sh` and `.ps1` entry points with equivalent
  documented options and exit codes.
- [ ] `tools/build.sh --plan --all` lists a deterministic acyclic module order.
- [ ] `tools/clean.sh --dry-run` lists only known generated roots, and the real
  clean preserves every sentinel source file.
- [ ] JSON results identify every processed project/module and failure.
- [ ] A commit with trailer `Beta-Stage: B1.8` is reachable from `HEAD`.

## B1.9 — Three-platform test lanes

Work:

- Configure portable test dispatch for local Intel macOS, agent-owned Windows,
  and agent-owned WSL/Linux lanes.
- Store connection commands/private paths only under ignored `beta/local/`.
- Capture host/toolchain/test-level manifests without sensitive values.

Tests:

- Run the imported baseline plus beta structure/bootstrap smoke in all lanes;
  restore remote lanes to their documented clean state.

Completion criteria:

- [ ] `tools/test.sh --platform macos|windows|linux --suite baseline` has three
  successful evidence records for one beta revision.
- [ ] Evidence records platform/architecture/tool versions and result counts but
  no host/account/private path.
- [ ] Remote changes occur only in agent-owned locations and cleanup validation
  reports them clean afterward.
- [ ] Unexpected skips, `.actual.*`, and unclassified environmental failures are
  zero.
- [ ] A commit with trailer `Beta-Stage: B1.9` is reachable from `HEAD`.

## B1.10 — Baseline and repository gate

Work:

- Capture imported tests, resource baseline, open feature inventory, and initial
  technical-debt ledger.
- Implement all accepted B1-scoped structure/tooling refactors.
- Run the full available baseline and canonical validators.

Tests:

- Full imported Waystone/beta smoke on macOS, Windows, and Linux; plan,
  structure, history, privacy, README, and clean-state validation.

Completion criteria:

- [ ] `docs/baseline/B1.md` records test counts, known skips, resource measures,
  imported feature status, and exact revision for all three platforms.
- [ ] Every accepted B1 refactoring is merged and tested; each deferral has
  owner, rationale, consequence, and revisit segment.
- [ ] All B1.1–B1.9 criteria and B0 rows are checked with evidence links, and
  every B1.10 criterion has evidence ready for its post-commit B0 check.
- [ ] `tools/validate.sh --all` and the three-platform B1 suite pass from clean
  generated state.
- [ ] A commit with trailer `Beta-Stage: B1.10` is reachable from `HEAD`.

## Segment gate and hands-on result

The B1 gate closes only when the beta repository is safe, closed, reproducible,
and testable without touching alpha source or user working copies.

You should be able to run:

```sh
cd ~/Projects/camplang/beta
./tools/validate.sh --all
./tools/build.sh --plan --all
./tools/bootstrap.sh --verify
./tools/test.sh --platform macos --suite baseline
git log --oneline --decorate -20
```

You should see `README.md`, `AGENTS.md`, `bootstrap.lock`, project READMEs,
history/provenance reports, criterion inventory, three-platform evidence, and no
tracked `local/`, `bin/`, `pub/`, `cache/`, or `tmp/` files.
