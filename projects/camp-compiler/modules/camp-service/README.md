# Camp Service

`camp-service` no longer owns any module-local factorytest fixtures; its
former `output`/`errors` goldens in `tests/assets/` were fully migrated into
the independent `camp-testsuite` language suite and the module-local runner
retired. See `standards/factorytest-golden-testing.md` for the
shared contract and `camp-testsuite/README.md` for the suite that now owns
this coverage.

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
The service selects no target: a build and its analysis see every target fact as
false, and a target is resolved only where a program runs (see "Execution" below).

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
The module `.wir` that a build writes also carries `camp.wir-map` rows for its code
(`compilationSourcePoints` feeds the instruction map to the metadata emitter), so every
module records where its instructions came from.
Its JSON view is streamed only when the caller supplies a sink. Static
`CompilerService.openMetadata()` validates and copies caller WIR bytes, while
`compareMetadata()` compares two such artifacts by stable declaration key.

`Compilation.emitModuleWir` emits the module `.wir` of a compilation: its code image and its metadata in one
artifact (B9.5), which is what `campc build -o` writes.

`CompilerService.compile()` is the B7.3 project path. Its caller supplies an
already loaded `BuildGraph`, the exact closed `BuildModelInput` universe that
produced it, the root `.campbuild` path, and any `-d`/`-c` definitions. It does
not scan files or restore packages. The returned `Compilation` owns every
graph-selected syntax tree and the symbol/type/signature/body/lowering state
that produced its `PackageWirArtifact`. The artifact is verified portable WIR;
`copyWir()` is all-or-nothing and its identity records graph, semantic,
configuration, and entry identities, and a constant in place of a target's fingerprint (a portable image names no target). The entry
forms are the four of semantics 02: `int` or `void` result, and no parameters or one `string[]`. The entry is the root module's one `main` of that shape, wherever it is written: a `main`
in a namespace is as much an entry as one in the global namespace (ticket 1a85). When several are written, a `main`
of the global namespace wins; otherwise a namespaced one declared `@symbol("main")` wins; several of the same rank
report `ENTRY_AMBIGUOUS` at the last of them, in every build. (Beta has no explicit library mode: a root that declares
no `main` is a library, and `run` then reports `ENTRY_NOT_FOUND`.) Unsupported operations return structured source
diagnostics and publish neither an artifact nor a session.

`CompilationOptions.testMode` (and `ProjectCompilationRequest.testMode`) compiles the root module with
`TEST_MODULE` true; with `metadataOnly` it stops after declaration binding, and `Compilation.getTestCount()` and
`getTest()` then describe the root module's `@test` functions in source order with the bootstrap manifest
identity (`CompilationTest`: qualified name, source file and line, `@summary`, `@skip`, runnable signature) and
`matchesFilter()` applies the `campc test --filter` rules, so the command line and API share one selection.
`getFactoryTestCount()` and `getFactoryTest()` expose `@factorytest` declarations separately, including
their optional `@testname` parameter. They never add entries to the runnable top-level test table.
Discovery alone does not instrument calls. When `testHarness` is set, `camp_service_test_factory.camp` writes, with
the harness, the runtime of the child records and two generated functions per runnable factory
(`campFactoryBegin_N`, `campFactoryEnd_N`, taking the `@testname` argument as a `string` or a `const char[]`), and the
second pass hands lowering a list of them (`LoweringFactoryTest`, built by `compilationFactoryLoweringTable`).
Lowering builds each listed factory's self-reporting wrapper (semantics 01; `camp_scalar_factory.camp` in
camp-lowering): the factory's own body asks `begin` whether the call runs, runs the body as written (its
implementation body) with a failure slot of its own, and reports the outcome to `end`; a call inside the body
is followed by a check that returns through the pending cleanups once a nested factory call has interrupted it.
So every valid declaration shape is covered and no source text is rewritten.
`CompilationTestRunOptions.filters` supplies the current `--filter` patterns, one per line, with
`overrideFilters` selecting that view even when empty. `CompilationOptions.testFilters` supplies a default for
source API callers; filters are never baked into the generated harness. A call that no `parent/child` pattern
selects, by its `@testname` value or by that name followed by `.N` (its
call number under the parent), reports `filtered` and does not run its body; it still takes part in the numbering of
repeated names and is left out of the children. Calls are numbered by exact name using growing storage;
neither names nor call counts have the old fixed cuts. Name records cross the harness log boundary in
length-prefixed chunks, so the user's per-LOG input limit does not truncate a name. Runner bookkeeping
uses its own default allocation context, outside the parent's tracking allocator, and is released on exit.
`Compilation.getTestChildCount()` and `getTestChild()` describe the children of the last `runTest`.
Copied child names remain valid until the compilation is destroyed, including across later runs.
Test listings and runnable harnesses reject factory `out` parameters, following the bootstrap.

`CompilationOptions.testHarness` (set by `campc test`, and by `ProjectCompilationRequest.testHarness`) makes the
compilation run in two passes: the first discovers the tests, `camp_service_test_harness.camp` writes a generated
module-level source from them, and the second pass compiles that source with the program. For each runnable,
non-skipped test the generated wrapper creates a tracking allocator (an `Allocator` that fills fresh blocks with
`0xA5` and records live blocks) when the test declares `within`, calls the test with `catch` for its `thrown`
slot, and reports one record through the log. `Compilation.runTest(ordinal, options, out result)` runs one test in
a session of its own, so no state survives from one test to the next, and classifies the outcome as a
`CompilationTestOutcome`: `PASSED`, `SKIPPED`, `ASSERTION_FAILED`, `CHECKED_FAILED`, `TRAPPED`, `MEMORY_LEAK`,
`MEMORY_ERROR`, `INVALID` or `ERROR`. A `CompilationTestResult` carries the outcome, the failure's message, source
file and line, and the allocation counts. `CompilationTestRunOptions.ignoreLeaks` turns a leak into a pass that
still reports it. The generated source is a document named `<test harness>`; production code never sees it.

`Compilation.writeTestArtifact()` writes a private, versioned test-build bundle containing the complete root harness,
discovery catalog and immutable coverage/admission data. `CompilerService.openTestArtifact()` copies that bundle and
the current dependency images supplied in `CompilerTestArtifactOptions`; it retains no compilation, syntax tree or
binding model. `CompilerTestArtifact` shares the source runner's discovery, filtering, child-name loans, outcomes and
coverage behavior. Target selection, the unlowered-extern guard and native-provider choices are prepared once for
the owner, while each `runTest()` creates fresh runtime storage and counters. Missing, old or malformed bundles miss;
the private byte format is not a portable publication contract. Dependencies are not embedded in the bundle.
For metadata-only test compilations, the bundle holds discovery without an executable harness.
`CompilerTestArtifactOptions.discoveryOnly` opens either kind for listing without resolving a target or native
providers; `runTest()` returns false on an owner opened in that mode. Production compilations do not write test bundles.

`CompilationTestRunOptions.coverage` takes a `CompilationCoverage`, which counts the instructions each test runs and
adds them to the accumulator as `LINE`, `FUNCTION` and `BRANCH` records of the compilation's own sources: the
generated harness, `@test`, `@factorytest` and `@testonly` declarations and code the configuration removed are left
out. A record carries its origin (`AUTHORED`, `EXPANDED` or `IMPLEMENTATION`), file, line, and for a branch its
column; a function record carries its qualified name (`pathOf(column - 1)`). Counts add and stop at the largest
32-bit value, the record count stops at `COVERAGE_RECORD_LIMIT` (`getOverflowed()` reports a run that passed it), and
`merge` sums records that name the same region, so the totals do not depend on the order of the runs. `readRecord(n)`
returns the records ordered by path, line, kind and origin. A run with no accumulator is the ordinary run.

`CompilationReferenceSet` builds projects apart in memory, the way a build builds each referenced project: `build()`
compiles a project as a library (`ProjectCompilationRequest.library`) against the projects already kept, emits its module
`.wir`, and keeps the image with its projected interface text, module name and fingerprint. `list()` and `select()` hand
the kept modules to the build of a project that references them (`ProjectCompilationRequest.compiledModules`). The
cross-module goldens of camp-testsuite use it.

A compiled input selected across a `:shared` boundary sets
`CompilationCompiledModule.settledConfiguration`. The service then excludes its producer's private flag
declarations and formulas from the consumer configuration. The caller sets this default-false marker from the
reference kind; image content never implies it. Ordinary `:static` and `:api` inputs leave it false and contribute
their flags normally. The marker changes no image, companion, or loader ABI.

`CompilerService.compileBuildRequest()` accepts a closed `BuildModelInput`
universe and a logical root `.campbuild` path, or command-line-style build
tokens in `ProjectCompilationRequest.arguments` with a logical path for their
transient root. It creates and loads the workspace graph before compilation.
Every referenced build, response, and source document must be supplied in
memory; the service does not fall back to host files. `@` files are expanded
recursively, with target-fact conditions evaluated with no target selected (every
target fact false) before reading an active edge. Relative source and project-reference paths are rebased from the file
that declared them. Request input views need to stay alive only through the
call. A successful `Compilation` and any returned diagnostic set own their
state independently of those views. Unsupported tokens and failed expansion
return a diagnostic result. Response-file failures identify the original
input document and byte span, with informational diagnostics for every
root-to-failure include site. The diagnostic set owns those document paths;
`getDocumentPath()` resolves its one-based document IDs after request inputs
have been released.

`getBuildRequestRootTarget()` reads an unconditional `--target` on a supplied
root through the production build model and returns an owned copy (or null
for an absent or invalid/ambiguous target). Shared consumers can pass that
selection in `ProjectCompilationRequest.target` without linking a second
build-model library; ordinary compilation still reports build diagnostics.

Closed-request compilation diagnostics also retain normalized graph document
paths. Shared consumers can use `formatGoldenLine()` with a chosen display
path and the matching supplied source text to obtain the canonical
source-range diagnostic transcript.

The shared artifact exposes `CompilerService.begin()` and `compileRequest()`
with `Compilation.createDefaultSession()` or `createLoggedSession()` and
`ExecutionSession.runRequest()`. A log callback target remains caller-owned
until its session is deleted. The external Camp test project in
[`tests/shared_consumer`](tests/shared_consumer/README.md) compiles transient
source, observes output and diagnostics, and runs against a native shared
service reference. `camp-cli` continues to link the service statically.

`CompilerService.projectSyntax()` returns token records or the minimal CST
JSON projection without requiring semantic compilation. It runs in the
service's own statically linked syntax instance, so a shared consumer does
not link a second syntax library. The returned byte array belongs to the
caller's allocation context. The independent `camp-testsuite` uses this
narrow projection while the older syntax goldens coexist.

`Compilation.createSession()` creates the same in-memory persistent Waystone
execution path used by later callers. `ExecutionSession.run()` returns a scalar
terminal result, while `start()` and `resumeWithBudget()` expose completed,
paused, trapped, and cancelled cooperative events over the same retained module
and frames. A zero resume budget continues to the next normal debugger stop; a
positive budget retains a cooperative paused boundary. Program output is not
accumulated in a result: `Console` uses the selected host-native import
directly, so the ordinary host stream observes it incrementally. The service
does not invent stream events or run an external Waystone process.

**Debugging.** `Compilation.createDebugSession()` (the compilation must be built with `CompilationOptions.debug`, which keeps
source paths and the retained instruction maps) returns a `CompilationDebugSession` over the same Waystone execution. It binds
source breakpoints to sequence points (`VERIFIED` exact, `MOVED` to the next statement of the same function, `REJECTED`,
`PENDING` for an unknown path), steps by statement through logical frames (authored and expanded code; generated code is
hidden unless the physical frames are asked for), and names every stop with an identity: a request made with the identity of
an earlier stop returns `STALE_STOP`. `copyVariables` lists the parameters and locals of a logical frame with their Camp
types and values; `copyChildren` expands a struct, class, fixed array or pointer one level at a time, bounded by
`DEBUG_CHILD_LIMIT`, `DEBUG_PATH_LIMIT` and `DEBUG_VALUE_BYTE_LIMIT`, lists only declared fields (never slots the compiler
adds), and marks a pointer that returns to memory already on the path as `CYCLE`. Field offsets and sizes come from the
module as bound at startup, so the session lays out an aggregate the way the running target does. A call into a referenced module that was
loaded as its own `.wir` is a frame of the same session: `CompilationDebugSession.addReference(name, compilation)` hands the
session the module's own debug build (a `CompilationReferenceSet` built with `debug` keeps it: `getDebugCompilation`), and its
frames, breakpoints, steps, locals and fields then read through that module's source map. Every frame, breakpoint location and
step names its module by initialization index (`DebugFrame.module`; a function identity names a function of that module only).
A referenced module the session was not told about stays opaque: its frames read as generated code, a step passes over its calls,
and a breakpoint in its sources stays `PENDING` with its reason. A native library is never a frame: calls into it step over.
A breakpoint in code the executing target leaves out (`CompilationDebugSession.copyInactiveLines`) is accepted and reported
`INACTIVE` with a reason naming the target, never refused. A trap leaves a stop whose frames and values stay readable until
the next command, which ends the run (`TRAP`).

**Evaluation.** `CompilationDebugSession.evaluate(stop, frame, text, &result)` evaluates one side-effect-free expression in a
logical frame of a stop: names of the frame's variables (a name whose declaration has not run is `NOT_IN_SCOPE`), literals, member
and index selection (a pointer or object reference is followed), `*` dereference, casts to primitive types, arithmetic,
comparison, logic and conditionals, with C#-style promotion (`int`, `uint`, `long`, `ulong`, `float`, `double`, `bool`; mixing a
signed value with `ulong` is a type error). Every node is checked before anything is read: a call, assignment, `++`/`--`, `new`
or lambda is `SIDE_EFFECT` wherever it sits, any other form is `UNSUPPORTED`, and the evaluator only reads the program's memory.
Text, node and depth limits bound the work (`LIMIT`); a failure names the offending span of the expression.

**Edit and continue.** `CompilationDebugSession.replaceCode(candidate)` takes the compilation of an edited program (compiled with
debugging, the same project) and replaces the code the session runs without recreating the runtime. The session builds the
candidate's source map, asks Waystone to replace the module (`camp_service_execution.camp` resolves the target), and on success
keeps both generations: a call that starts afterwards runs the new bodies, while a frame paused before the replacement keeps its
old code and its old lines and variables (`DebugFrame.generation` says which). `DebugReplacement.replacedFunctions` counts the
bodies that changed, so an edit that touches one function replaces one function. The breakpoints are bound again against the
new code and counted as verified, moved or lost. Anything a running program cannot take (a signature, type or field layout,
global, read-only data, import, export or set of functions, which includes edits that add a lambda, a capture or an expansion,
or change what the configuration makes available) answers `RESTART_REQUIRED` with the reasons in `DebugReplacement.issues`
before anything changes: the old generation, the stop and the breakpoints stay as they were. The session keeps at most
`DEBUG_GENERATION_LIMIT` generations and refuses a program that references other modules: replacement stays with the entry module.

**Execution.** `camp_service_execution.camp` is the only file of this module that names a
resolved target (design note section 5, PC-1; owner ruling of 2026-11-21). After the portable
WIR exists, `Compilation.createSession` resolves the host through
`TargetCatalog.resolveHostTarget` and hands it to Waystone, so a caller (the CLI, a language
server, the shared library) never names a target to run a program. `CompilationOptions.target`
is an optional override for tests only; it selects where a session runs, never what the build
produces. The check that a root extern the target selects was lowered (`UNSUPPORTED_NATIVE_CALL`)
also runs there, against the session's target.
`CompilerService.createWirFileExecution` is the entry point of `campc run FILE.wir`: it takes the image's bytes, its entry
function, the `.wir` of the modules it imports from (the standard library among them, which the caller reads as `run
APP.campbuild` does) and the command line's `--import` providers, resolves the host itself, decides the image's
`camp.imports` lines against the host's facts, links the modules, and returns an owner of the execution session. The CLI
reads no target.

The returned `ExecutionSession` remains valid after its originating
`Compilation` is deleted. Creation transfers the compilation-owned resolved
target to the WIR session, and the session releases that state exactly once during
teardown. A live
session also retains the service core it needs, so deleting the service facade
does not leave a borrowed target context behind.

Shared consumers can read an execution result's event and diagnostic through
the exported getters. The testsuite includes these terminal facts beside any
captured program output when execution fails.

`CompilationOptions.nativeImports` is a session-only list of already selected
logical-provider names and physical libraries. It is retained by the completed
compilation and opened atomically when a session is created; handles and symbol
bindings are cached for that session and never serialized into `PackageWirArtifact`.
Native library, native symbol, ambiguous provider, unsupported native call, and
native invocation failures retain distinct `CompilerDiagnosticCode` values.
Final target facts are supplied to Waystone's transactional load operation, so
inactive guarded imports remain portable without host validation or resolution.

The generated-C ABI fixture lives in [tests/c_abi](tests/c_abi/README.md). It
is the narrow documented exception to the normal Camp `@test` rule because it
must compile and execute an actual C caller against generated Camp exports.

## Requirement modes

`compilationRequirementMode` reads the mode of the root: an option wins (`--explicit-requires` or `--implicit-requires`, in
the build file or on the command line through `CompilationOptions.requirePolicy`; different modes conflict), then
`--artifact` (`static` and `shared` are explicit, `exec` implicit), then whether a root source declares `main` (implicit) or
not (explicit). It is a sibling of `compilationDefaultsToExplicitWithin` and keeps its own setting. The availability
analysis runs in that mode: explicit mode reports an unproven use, implicit mode accepts it and records its predicate as a
requirement contribution (`Compilation.getRequirementContribution`), except a use of a `TEST_MODULE` declaration. The
written module requirement is every unconditional `--requires` of the root, from the build file and from the command line.

The module requirement is published (`camp_service_requirement.camp`) as one simplified text, the written requirement and every
contribution together (`Compilation.getPublishedRequirement`), plus each contribution on its own with the position of the first use
that needs it (`getPublishedContributionText`, `getPublishedContributionOrigin`). The text goes into the `camp.api` module row, so the
Camp API view prints a file-level `requires (...);`, and into WIR as `MODULE_REQUIREMENT` condition records. Beta checks the
requirement when the image is bound (Waystone startup, AOT binding), never at build time: a false written requirement builds, and fails
to link. The bootstrap rejects it at build.

## Adding a diagnostic code

`projects/camp-compiler/diagnostics/diagnostics.def` is the one table every
diagnostic is declared in; its header describes the format. Adding a diagnostic
is one `diagnostic` block at the end of the list:

```
diagnostic SEMANTIC_NAME
	message NAME
	text The message text.
	body BODY_MEMBER
		/// What the binder found.
```

`message` and `text` name a message template of the code's own (omit them for a
shared template), `severity warning` marks a warning, and a line such as
`body MEMBER` declares the `SemanticBodyDiagnosticCode` member (with its `///`
documentation) and maps it to the code. The same holds for `signature`, `type`
and `symbol`; `constant`, `spec` and `iterator` map an existing member.

Run `tools/generate-diagnostics.py` after editing the table. It writes
the compiler code and message enums, catalog and message text in
`../camp-diagnostics/src/camp_diagnostic_catalog.camp`, plus maps from each stage's
own codes in `../camp-diagnostics/src/camp_diagnostic_frontend_maps.camp` and
`src/camp_service_diagnostic_table.camp`. It also writes
one `*_diagnostic_codes.camp` file in `camp-semantics`, `camp-symbols`, `camp-syntax`,
`camp-build`, `camp-wir` or `camp-lowering` for each stage enumeration;
`--check` fails when a generated file is stale, and `tools/validate.sh` runs it.
A new member is numbered after the last one, so existing numbers, which appear
in diagnostic output, never change.

A `body`, `signature` or `constant` line may end in words that say what the
failure reports beyond its code: `related` shows the failure's related location,
and `first=FORM:SOURCE` and `second=FORM:SOURCE` add an argument (the table's
header lists the forms and sources). `compilationReportBodyDiagnostic` and
`appendSignatureFailureDiagnostic` report through the generated maps and shapes;
only a failure that chooses its code or message from other state (a character
literal's target, a specifier error's detail) keeps an explicit branch ahead of
them. `appendCatalogDiagnostic` reports a catalog code and takes the message and
the severity from the catalog. A code that shares a message template with other codes (syntax, build and
resource-limit diagnostics) has no `message` line, or a `sharedmessage` one; a
shared message with one fixed wording carries its `text` line under `sharedmessage`.
The lexer, parser, configuration, response-file, WIR and lowering failures map the same
way (`lexer`, `parser`, `configuration` and `request` lines also name their message
with `message=NAME`; `execution`, `session` and `emission` map a WIR code; `lowering`
maps a lowering code). The wording that depends on a parser or lowering detail stays in
`compilerDiagnosticMessageText` and its helpers, and the two failures that choose their code from other state
(`CAPACITY_EXCEEDED` in lowering, `VERIFICATION_FAILED`'s name argument) keep an explicit branch.

Direct static references: `camp-core`, `camp-syntax`, `camp-build`,
`camp-target`, `camp-workspace`, `camp-symbols`, `camp-semantics`,
`camp-expansion`, `camp-metadata`, `camp-lowering`, and `camp-wir`.
