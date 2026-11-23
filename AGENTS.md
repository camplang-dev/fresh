# Beta Agent Instructions

These instructions apply to all work under `beta/`.

## Authority and scope

- Treat `journals/plans/1-self-hosting-program-plan.md`,
  `journals/plans/2-waystone-product-plan.md`, and
  `journals/plans/3-camp-compiler-architecture-plan.md` as the canonical
  architecture.
- Follow the tracked `journals/plans/B0-*.md` and `journals/plans/B1-*.md`
  through `journals/plans/B11-*.md` implementation plans in order. Historical
  plans do not override them.
- Keep implementation changes inside `beta/`. Do not modify the alpha compiler,
  alpha standard library/packages, or playground as part of beta work.
- Alpha may be invoked only as a pinned external bootstrap tool or behavior
  oracle where the active stage permits it.

## Beta issue tracking

- Track beta issues with `tix` from the parent camplang workspace root. Its
  central `tickets/` directory is intentionally outside beta and unversioned.
  Ticket management is permitted outside the implementation boundary. Do not
  create repo-local or remote ticket stores.
- Make all ticket changes through tix commands, never direct ticket-file
  edits. Use `tix edit` for body changes without a dedicated command; command
  failures do not authorize bypassing tix. Criteria use the exact heading
  `## Acceptance Criteria`. `tix check <id> <number>` toggles one 1-based
  checkbox per invocation; inspect current state before changing it and
  verify afterward. See onboarding for command usage and error handling.
- Follow the ticket workflow in the workspace's
  `handoffs/beta-handoff-onboarding.md`, including direct assignments,
  preparation, commits, testing, and review. `fix ticket <id>` authorizes a
  scoped fix, verification, and commit, but no push; `prepare to fix` waits for
  a start instruction. Numbered-stage requirements still apply where relevant.
- Every beta ticket has tag `beta`; compiler tickets also use `camp` and/or
  `waystone` as applicable. Other tags require prior user approval; suggest
  new tags instead of inventing them.
- Search existing tickets before recommending a new one. Creating tickets
  requires approval unless autonomous creation was explicitly authorized.
  Assigned tickets may be updated with status, notes, acceptance checkboxes,
  and dependencies without another approval; do not silently change scope.
- Fence every code example, repro, command, diagnostic text and identifier
  list in a ticket with backticks: inline code in single backticks, anything
  longer than a line in a fenced block (use a language tag such as `camp`),
  formatted over several lines rather than squeezed onto one. Never escape
  characters such as `*` inside a fence. Put the text in a file and pass it to
  tix rather than relying on shell quoting; check the result with `tix show`.
- Keep concise timestamped ticket notes for decisions, blockers, and results.
  Implementation agents submit verified committed work as `review`; the user
  or orchestrator accepts it as `done`. Do not delete/archive tickets without
  instruction. Use `on-hold` and a next-action note for blocked work.
- Canonical plans remain authoritative for architecture and numbered stages.
  Tickets track actionable issues; avoid parallel issue-status records in
  journals. Bootstrap defects continue under the existing
  `dev/tests/OutstandingBugs.md` protocol, including its standing authorization
  to record confirmed bugs. A separate beta blocker ticket requires approval.
- `TESTING.md` is the testing policy: which kind of test to write, where it
  goes, how to run, accept and move tests. Read it before writing or moving a
  test. Where this file and `TESTING.md` disagree on testing, `TESTING.md`
  is right. Its first rule: expand an existing golden or scenario before
  adding a new test; if unsure, ask the orchestrator.
- Language-feature tickets must reference camp-testsuite golden IDs or the
  appropriate Checklist section. Fixes/additions normally activate a skipped
  golden, expand an existing purpose, repair a failing golden, or add an
  approved new golden. Prefer coherent expansion before proposing a new ID;
  obtain approval for new goldens unless already authorized. Existing reserved
  placeholders may be activated within the assigned scope without a new gate.
- Use source-visible goldens for observable language syntax, semantics,
  expansion and lowering behavior. API/internal-contract tests remain at their
  owners; they are not a substitute for adequate language golden evidence.
  Preserve original facts, stable IDs and logical failure boundaries. Update
  purpose comments and the suite Checklist, review changed expected outputs,
  and record golden IDs/results in the ticket completion note. Follow the full
  language-ticket policy in the beta onboarding document.

## Local and sensitive information

- Store host names, connection commands, credentials, private paths, and other
  machine-local notes only in `beta/local/`.
- `beta/local/` is ignored and must never be committed.
- Do not put machine-identifying or sensitive information in tracked source,
  READMEs, tests, logs, fixtures, manifests, or comments.
- Keep remote work inside the agent-owned test location identified by the local
  runbook. Never alter a user working copy or its remotes.

## Documentation and journal hygiene

- Every `docs/` directory is reserved for organized, user-facing documentation
  that is suitable for publication with its owning product.
- `journals/` contains only durable maintainer knowledge: consequential
  decisions, brief milestone summaries, unresolved work, active migration
  provenance, and standards that do not belong in user documentation.
- Place product-specific records in that product's `journals/` directory. Keep
  compiler-only and genuinely cross-product records in the beta-root journal;
  link when discovery benefits, but do not duplicate records across journals.
- Do not retain raw logs, generated inventories, command transcripts,
  per-test results, duplicated plan criteria, or a per-stage audit trail. Put
  disposable work in ignored `tmp/`, machine-specific material in `local/`, and
  CI results in the CI system.
- Before adding a journal entry, confirm that it will help a future maintainer
  and cannot be recovered more naturally from source, tests, Git history, or
  the canonical plans. Give temporary records an explicit removal trigger.
- Keep `journals/milestones.md` brief. Stage checkboxes and `Beta-Stage` commit
  trailers are the completion record; a separate evidence file or closure
  ledger is not required.
- Track new actionable issues in tix under its approval policy. Retain existing
  `journals/open-items.md` entries until resolved or explicitly migrated; remove
  resolved entries instead of preserving an audit trail. Do not duplicate a
  ticket's status there.

## Work protocol

- Work on one numbered stage at a time. Read its full completion criteria before
  editing.
- At stage start, develop a working checklist from the completion criteria that
  identifies the initial test matrix and every required artifact or measurement.
- Read and keep the bootstrap repository's `tests/OutstandingBugs.md` in
  context while writing beta code and while testing beta code. Apply documented
  workarounds and constraints before diagnosing a new bootstrap issue.
- Treat token and execution efficiency as an ongoing project constraint. Prefer
  bounded stage requests, batch related edits before testing, preserve valid
  cumulative evidence, and avoid exploratory work outside the active stage.
- During iteration, run only directly affected tests on the implementation host.
  Platform-independent tests, goldens above all, run on macOS only; Windows and
  WSL get builds only (owner rules of 2026-11-17 and 2026-11-19). Run tests on
  another platform only where the stage names them (native artifacts, ABI
  checks, the B9 cross-host portability checks). Do not repeat unaffected
  upstream suites or clean builds unless the stage explicitly requires them or
  their inputs changed.
- Keep progress reporting concise and outcome-oriented. Report a real blocker
  promptly; otherwise report at the requested milestone or stage completion
  rather than interrupting active builds for routine status checks.
- Keep remote agent-owned environments warm and incremental; use clean builds
  only when the active criterion requires them. Test output is transient unless
  a still-relevant platform or resource result is summarized in the journal.
- Use `rg`/`rg --files` first for searches and `apply_patch` for manual edits.
- Preserve unrelated user changes and avoid destructive repository commands.
- Run targeted tests while iterating, then every test required by the stage.
- Write maintained behavioral tests as Camp `@test` declarations by default. A
  test that runs outside the `@test` runner requires a written exception in its
  owning README, plan, or evidence: name the external boundary, explain why an
  `@test` cannot cover it, state its supported platform-neutral invocation (or
  the required platform coverage), and give an owner plus removal or revisit
  trigger. Do not add a platform-specific test script where a portable test
  path is available.
- Discovery-driven golden fixtures follow
  `journals/standards/factorytest-golden-testing.md`. Each `@factorytest` child
  reported under a module's parent `@test` is a maintained Camp test; its
  `tests/assets/` source and expected files are fixture inputs, not test-module
  sources, and do not begin with `requires (TEST_MODULE);`.
- Treat a required full-suite result as cumulative across the gated change. A
  downstream-only correction invalidates and reruns that module and its affected
  downstream tests, not already-passing upstream modules whose inputs did not
  change. Rerun an upstream suite only when its own inputs or behavior changed.
- Platform-specific stdlib and Waystone target work requires Windows, Linux,
  and macOS evidence. Generic code may use the implementation platform normally,
  with the scheduled cross-platform insurance required by the plans.
- Finish each stage with at least one commit carrying the exact trailer
  `Beta-Stage: Bn.s`. Do not combine unfinished stages in that commit.
- Canonical B-plan changes are beta repository changes. Commit each plan update
  with the implementation it governs; a reviewed planning-only decision may
  use its own commit. Do not keep an external or uncommitted canonical plan
  copy.
- Check a stage criterion only after verification. Check the stage in B0 only
  after every criterion in the segment file is checked.
- At every segment gate, run the required debt/refactoring review and implement
  accepted gate-scoped refactorings before closure.

## Code and documentation

- Read and follow `journals/standards/camp-coding-style.md` before writing Camp
  source. All new beta Camp code and tests must conform to it. Imported
  historical source is not subject to a wholesale style rewrite unless an
  active stage approves one.
- Begin every maintained `tests/*.camp` source included by a `.campbuild` with
  the file-level requirement `requires (TEST_MODULE);`.
- Treat file-private visibility (no modifier) as the default. `internal` is a
  deliberate same-module API: use it only after identifying a consumer in
  another source file, including a maintained test. Keep helpers with their
  callers whenever that preserves file-private visibility. Treat `public` and
  `export` as consumer and ABI design choices, never convenience modifiers.
- Use the canonical flat namespaces and project/module/source naming rules.
- Treat every `.campbuild` as a module boundary. Reference another beta module
  through its `.campbuild` with `--project-reference <path>:static`; do not add
  that module's source files to the consuming build. Sharing source files
  between modules is exceptional and requires a documented architectural
  justification plus an explicit validation-policy exception.
- The `camp-service/tests/shared_consumer/` project is an external Camp test
  consumer of the service's native shared artifact. Its `:shared` reference is
  confined to that test project; it is excluded from the production module
  graph by structure validation. Production compiler modules keep static links.
- `camp-testsuite` is an independent test-only module and may reference only
  `camp-service` as a shared project. It owns `src/camp_testsuite_*.camp`
  harness implementation and numbered `goldens/` fixtures; production modules
  do not reference it. `camp-service`'s and `camp-syntax`'s old asset-based
  module-local golden fixtures and runners are both fully retired (BETA-013);
  neither owns any module-local golden fixtures any more.
- The one approved exception for a module wanting discovery-based golden
  fixtures of its own is golden-test support: it may add a guarded,
  representation-neutral `camp-test-support` project's `src/*.camp` (every
  file beginning `requires (TEST_MODULE);`) directly into its own
  `.campbuild`, never its `tests/*.camp`, with structure validation
  allowlisting only that exact inclusion pattern so direct inclusion never
  becomes transitive. No module currently exercises this exception (both
  former consumers are retired, so the `camp-test-support` project itself was
  removed); see `journals/standards/factorytest-golden-testing.md` for the
  full contract and retrieve the project from Git history to reinstate it if
  a module needs it again.
- Never use alpha's legacy `call(..., within allocator)` argument form; apply
  allocation context as `within (allocator) call(...)`. The beta compiler must
  reject `within` as an argument modifier.
- In allocator-aware library code, propagate the supplied context through all
  returned and temporary allocations and matching cleanup. Do not use
  `within (default)` or another allocator as an undocumented escape from
  explicit-within policy; tracking allocators must observe the whole call.
- An escaped owner of caller-funded allocations captures the allocator and uses
  it during destruction; do not require the caller to supply that allocator a
  second time. A method's `within` parameter is already the active context, so
  do not redundantly wrap ordinary calls, `new`, or `delete` in it.
- Keep IDs 32-bit or narrower and maintain the legacy resource profiles.
- Give every public API a basic caller-accessible doc comment. Use sparse,
  helpful comments in non-trivial implementation code; do not narrate obvious
  code or require blanket comments on private APIs.
- Keep repository/project/module READMEs synchronized with actual layout,
  dependencies, commands, and generated inputs.
- Keep generated output in ignored `bin/`, `pub/`, `cache/`, or `tmp/` roots.

## Completion discipline

- A passing test without a required platform, artifact, measurement, or
  compatibility result does not close a criterion.
- Do not mark deferred work complete. When an unresolved issue needs tracking
  beyond the canonical plans, recommend a tix ticket with its consequence and
  next action; create it only when authorized. Until approval, report the
  finding in the assigned ticket or required handoff response.
- Do not weaken a criterion to match the implementation. Update the plan only
  through an explicit reviewed planning decision.
