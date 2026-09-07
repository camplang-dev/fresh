# Camp Service

`camp-service` owns the exported compiler-as-a-service façade. Its service,
workspace, and solution-snapshot objects are ordinary owning escaped classes.
Deleting an object releases that ownership; independently returned children
retain the shared backing core and remain usable after their parent façade is
deleted.

`SolutionSnapshot.sourceBytes()` returns a borrowed immutable view. The view is
valid only while that snapshot façade remains alive and open. Callers retain
the snapshot, rather than a raw view, when bytes must outlive the current call.

Each service creates and owns one frozen target catalog. Workspaces and
snapshots retain that service root, so a published snapshot keeps its target
vocabulary and catalog fingerprint after the service façade is deleted.
`CompilerServiceOptions.targetSelection` may additionally select one immutable
target context. The service owns that context for the lifetime of its retained
root; `SolutionSnapshot.getSelectedTarget()` only borrows it. That selection is
used by semantic analysis as well as syntax projection and metadata queries.

All configured memory budgets are finite. Zero selects the selected profile's
conservative default. Allocation failure, invalid source, and resource limits
are routine status/diagnostic results in this initial API; B5.2 documents no
checked exceptional failure. Later service integrations may add checked errors
only for exceptional inability to establish or use an external service.
Compilation-only service policy uses one worker, retains one document, and
enables no LSP or debugger caches. Basic IDE and full tooling policies enable
LSP caches with progressively larger bounded retention and worker counts.

`Workspace.parseMemory()` and `Workspace.parseFile()` return an independently
owned full-fidelity syntax tree and ordered `CompilerDiagnosticSet`.
`parseFile()` reads through the normalized filesystem source provider before
delegating to the same parsing API. Diagnostics retain stable codes,
severity, localization-neutral arguments, primary/related spans, and support
both all-or-nothing caller-buffer copying and deterministic streaming. The
returned syntax tree provides node, token, and source queries without changing
published snapshots. `Workspace.loadBuildModel()` exposes the same diagnostic
shape for closed `.campbuild` input universes.

`Workspace.analyze()` accepts a published snapshot and returns an independently
owned semantic result. Its summary, structured diagnostics, optional streamed
dependency trace, and metadata projection remain tied to that immutable source
snapshot. Releasing the analysis releases its semantic model. Repeated matching
body queries may reuse the workspace's bounded cache; `getCacheStatistics()`
reports totals only and intentionally does not expose cache entries or storage
addresses. `CompilerSemanticAnalysis.emitMetadata()` produces an independently
owned metadata-only WIR artifact containing `camp.api` and `camp.wir-map`.
Its JSON view is streamed only when the caller supplies a sink. Static
`CompilerService.openMetadata()` validates and copies caller WIR bytes, while
`compareMetadata()` compares two such artifacts by stable declaration key.

The generated-C ABI fixture lives in [tests/c_abi](tests/c_abi/README.md). It
is the narrow documented exception to the normal Camp `@test` rule because it
must compile and execute an actual C caller against generated Camp exports.

Direct static references: `camp-core`, `camp-syntax`, `camp-build`,
`camp-target`, `camp-workspace`, `camp-symbols`, `camp-semantics`, and
`camp-metadata`.
