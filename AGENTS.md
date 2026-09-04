# Beta Agent Instructions

These instructions apply to all work under `beta/`.

## Authority and scope

- Treat `../1-self-hosting-program-plan.md`,
  `../2-waystone-product-plan.md`, and
  `../3-camp-compiler-architecture-plan.md` as the canonical architecture.
- Follow the numbered `../B0-*.md` and `../B1-*.md` through `../B11-*.md`
  implementation plans in order. Historical plans do not override them.
- Keep implementation changes inside `beta/`. Do not modify the alpha compiler,
  alpha standard library/packages, or playground as part of beta work.
- Alpha may be invoked only as a pinned external bootstrap tool or behavior
  oracle where the active stage permits it.

## Local and sensitive information

- Store host names, connection commands, credentials, private paths, and other
  machine-local notes only in `beta/local/`.
- `beta/local/` is ignored and must never be committed.
- Do not put machine-identifying or sensitive information in tracked source,
  READMEs, tests, logs, fixtures, manifests, or comments.
- Keep remote work inside the agent-owned test location identified by the local
  runbook. Never alter a user working copy or its remotes.

## Work protocol

- Work on one numbered stage at a time. Read its full completion criteria before
  editing.
- Treat token and execution efficiency as an ongoing project constraint. Prefer
  bounded stage requests, batch related edits before testing, preserve valid
  cumulative evidence, and avoid exploratory work outside the active stage.
- During iteration, run only directly affected tests on the implementation host.
  Use the prescribed three-platform matrix for platform-specific changes and
  segment gates; do not repeat unaffected upstream suites or clean builds unless
  the stage explicitly requires them or their inputs changed.
- Keep progress reporting concise and evidence-oriented. Report a real blocker
  promptly; otherwise report at the requested milestone or stage completion
  rather than interrupting active builds for routine status checks.
- Prefer concise retained evidence (command, platform, revision, result totals,
  and relevant diagnostics) over voluminous command transcripts. Keep remote
  agent-owned environments warm and incremental; use clean builds only when the
  active criterion requires them.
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
- Treat a required full-suite result as cumulative across the gated change. A
  downstream-only correction invalidates and reruns that module and its affected
  downstream tests, not already-passing upstream modules whose inputs did not
  change. Rerun an upstream suite only when its own inputs or behavior changed.
- Platform-specific stdlib and Waystone target work requires Windows, Linux,
  and macOS evidence. Generic code may use the implementation platform normally,
  with the scheduled cross-platform insurance required by the plans.
- Finish each stage with at least one commit carrying the exact trailer
  `Beta-Stage: Bn.s`. Do not combine unfinished stages in that commit.
- Check a stage criterion only after preserving its evidence. Check the stage in
  the B0 ledger only after every criterion in the segment file is checked.
- At every segment gate, run the required debt/refactoring review and implement
  accepted gate-scoped refactorings before closure.

## Code and documentation

- Read and follow `docs/camp-coding-style.md` before writing Camp source. All new
  beta Camp code and tests must conform to it. Imported historical source is not
  subject to a wholesale style rewrite unless an active stage approves one.
- Begin every maintained `tests/*.camp` source included by a `.campbuild` with
  the file-level requirement `requires (TEST_MODULE);`.
- Use the canonical flat namespaces and project/module/source naming rules.
- Treat every `.campbuild` as a module boundary. Reference another beta module
  through its `.campbuild` with `--project-reference <path>:static`; do not add
  that module's source files to the consuming build. Sharing source files
  between modules is exceptional and requires a documented architectural
  justification plus an explicit validation-policy exception.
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

- A passing test without the required platform, artifact, measurement, or
  compatibility evidence does not close a criterion.
- Do not mark deferred work complete. Record it using the canonical closure
  states and required owner/rationale/consequence/revisit trigger.
- Do not weaken a criterion to match the implementation. Update the plan only
  through an explicit reviewed planning decision.
