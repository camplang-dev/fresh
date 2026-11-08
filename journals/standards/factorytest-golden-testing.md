# Factorytest Golden Testing

Status: required for discovery-based golden fixtures in beta compiler modules

The module-local harness described below is not currently used by any
module: `camp-service`'s module-local `output`/`errors` fixtures and
`camp-syntax`'s module-local `tokens`/`cst` fixtures were both fully
migrated away (the latter before BETA-013 began; the former during it), and
both modules' discovery runners and their `camp-test-support` build
inclusion were retired once confirmed dead (BETA-013's 20M), which removed
`camp-test-support` itself as it had no remaining consumer. This section's
contract remains the standard for a module that adopts this pattern again;
retrieve `camp-test-support` from Git history to reinstate it. The numbered
`camp-testsuite` variant is described at the end; its own
`projects/camp-compiler/modules/camp-testsuite/CHECKLIST.md` is the durable
ID and purpose inventory.

Golden fixtures are Camp `@test` coverage. One ordinary parent `@test` per
owning module discovers fixture files and calls one `@factorytest` per fixture.
Each call reports an independently filterable child result named by the fixture
file stem, so adding a valid fixture pair needs no test source change.

## When to use a golden

Prefer, in order:

1. `output`: compile and run ordinary Camp source, then compare its intrinsic
   log records and returned error level;
2. `errors`: compile ordinary Camp source whose rejection is the contract, then
   compare canonical compiler diagnostics;
3. `tokens` or `cst`: only when the lexical stream or concrete syntax shape is
   itself the contract;
4. `api`: only when the declared metadata of a module's exported or public
   surface is itself the contract (see Api mode).

These five modes are the complete set. Do not add AST, semantic, expansion,
lowering, lowered-Camp, build-graph, WIR, or metadata-snapshot golden modes
(`api` prints Camp source, never a table dump). Lane
prefixes such as `SEM`, `EXP`, or `LOW` state intent and ownership; those cases
still use `output` or `errors`.

Keep ordinary unit, property, and verifier tests for facts that no fixture
observes: IDs, exact source ranges, malformed internal records, checkpoints,
incremental reuse, cache behavior, resource and depth limits, allocation
behavior, verifier conditions, and binary determinism. Do not delete a unit
test unless every useful assertion has a deliberate replacement, and do not
replace precise low-level coverage merely because an end-to-end fixture also
passes.

## Shared support and ownership

A `projects/camp-compiler/modules/camp-test-support` project, when it exists,
owns representation-neutral support: discovery, naming, directive parsing,
file loading and normalization, expected/actual comparison, and cleanup. It
is a real project with its own tests. No such project currently exists in
the repository (BETA-013 removed it once both its consumers retired); this
section describes the contract to recreate one, sourced from Git history,
if a module needs this pattern again.

Its `src/*.camp` files begin with `requires (TEST_MODULE);`. A participating
module adds exactly `../camp-test-support/src/*.camp` to its `.campbuild`; that
is the only permitted cross-module Camp source inclusion, and repository
structure validation enforces it. Consumers never include the support
project's `tests/*.camp`. Direct inclusion does not inherit the support
project's references, so shared support uses only dependencies available to
every consumer. Cross-file shared helpers are `internal`; other helpers stay
file-private.

Representation belongs to its owning module: token and CST projection to
`camp-syntax`; compilation, execution, and diagnostics to `camp-service`.

## Fixture layout and names

Fixtures are immediate files in the owning module's `tests/assets/` directory.
Directory, multi-file, project, package, and reference fixtures are not
supported. The module build's `tests/*.camp` pattern is not recursive, so asset
sources are compiler inputs, never test-module sources, and they do not begin
with `requires (TEST_MODULE);`.

```text
tests/assets/
  SYN001-literalTokens.camp
  SYN001-literalTokens.expected.txt
```

A stem is `<LANE><three digits>-<lowerCamelDescription>`, preferably about 40
characters or fewer. Each lane has its own number sequence. Numbers are
permanent: never renumber gaps or reuse a retired number. Malformed names,
duplicate lane/number pairs, and expected files without a source are
infrastructure failures.

## Discovery

Discovery uses `FileSystem.iterateDirectory`, accepts only immediate `NAME.camp`
and `NAME.skip.camp` files, ignores `.actual.*` files, copies canonical stems
into owned storage before advancing the iterator, and sorts them bytewise.
Active and skipped sources with the same stem are an infrastructure failure;
an expected file is non-orphaned when either source form exists.

The parent passes only the cheap stem and paths to each factory call. Factory
call arguments are evaluated even when a child is filtered out or skipped, so
file loading, projection, compilation, and execution happen inside the factory
body. Run one child with:

```text
campc test <module>.campbuild --filter '<parent>/<stem>'
```

## Directive and files

The first source line selects exactly one mode:

```camp
//!expected tokens
//!expected cst
//!expected output
//!expected errors
//!expected api
```

The preamble is a harness comment, not Camp syntax, and must be line 1. A
missing, repeated, unknown, or misplaced preamble is an infrastructure failure.
An active fixture puts this plain-comment header immediately after the
directive. `Regressions` and `Incomplete` are omitted when empty:

```camp
// Purpose: Ensures the selected behavior.
// Regressions:
// - short case added later
// Incomplete:
// - known shortfall within the purpose
```

`Purpose` is a stable, one-line, verb-first statement of what the golden is
for (`Ensures ...` for output, `Rejects ...` for errors); read the code before
writing it and synchronize the Checklist purpose if scope changes. Adding a
case or fixing a bug does not itself change the Purpose. `Regressions` lists
later-added cases in a few words each, without folding them into Purpose.
`Incomplete` lists known shortfalls within that Purpose in plain language;
remove resolved bullets. It is not a to-do list or a place for unrelated
work. A passing golden can have `Incomplete` bullets without losing its
PASSING Checklist state; explicit PARTIAL/GAP Checklist decisions remain
separate. Replace old `Partial:` or `Covered here:` prose with these sections;
keep `Addition preserving ...` provenance in the Checklist. Put subtle
semantic explanations beside the relevant code rather than in the header.
Code must exercise its stated Purpose and avoid unrelated errors. If the
compiler does not yet support the intended case, retain a skipped placeholder
and document the GAP in the Checklist; new IDs still require user approval.
Skipped placeholders keep only a one-line verb-first `// Purpose:` comment.

Changing headers in `errors` fixtures shifts expected diagnostic line numbers,
including related locations. Update them by hand and rerun the affected
golden; project goldens with a `.campbuild` root are unaffected when their
diagnostics refer to other source files. `tokens` and `cst` goldens include
header comments in expected output, so regenerate and review expected output
when changing those headers. Never overwrite expected output with an
unreviewed actual file; read any expected file fully before opening it for a
scripted write. The 2026-09-30 audit applied this header format to all active
goldens except the 22 token/CST fixtures.

A skipped `NAME.skip.camp` fixture retains the canonical `NAME` for filtering,
display, and adjacent outputs, but is routed to a dedicated `@skip @factorytest`
without opening, parsing, projecting, compiling, executing, or comparing source.

| Mode | Expected | Actual |
|---|---|---|
| `tokens` | `CASE.expected.txt` | `CASE.actual.txt` |
| `cst` | `CASE.expected.json` | `CASE.actual.json` |
| `output` | `CASE.expected.txt` | `CASE.actual.txt` |
| `errors` | `CASE.expected.txt` | `CASE.actual.txt` |
| `api` | `CASE.expected.txt` | `CASE.actual.txt` |

An expected file with the wrong extension for its mode is an infrastructure
failure.

## Expected and actual lifecycle

- Expected and actual text is compared after converting CRLF and bare CR to LF;
  generated text ends with exactly one LF.
- A missing expected file writes the actual file and fails with instructions to
  inspect it and rename it to the expected name.
- A mismatch writes or replaces only the actual file and fails with both paths
  and the first difference.
- A pass deletes any stale adjacent actual file.
- The harness never writes, overwrites, or blesses an expected file.
- Infrastructure failures are never golden output and cannot be blessed:
  unreadable or malformed fixtures, allocation failure, compiler crashes,
  missing runtime providers, success in `errors` mode, and compile failure in
  `output` mode.
- `.actual.*` files are ignored by Git and must not remain after a passing run.

## Token text

Every token is preceded by its leading trivia, in source order, including the
end-of-file token and its trivia. Each record is one line:

```text
<SYMBOLIC_KIND> `<TEXT>`
```

Only LF (`\n`), CR (`\r`), backtick (`` \` ``), and backslash (`\\`) are
escaped. Every other byte is written verbatim. Indexes, IDs, spans, trivia
offsets, and numeric enum values are not written. The single token formatter
is artifact-internal to `camp-syntax`, not an exported compiler ABI.

## CST JSON

One production projector in `camp-syntax` produces CST JSON for both golden
fixtures and `campc parse`. There is no second serializer. It writes through
`ext-json` behind a `CharWriter` boundary, and the caller selects compact or
indented formatting; goldens use indented output.

The projector writes one recursive, source-ordered hierarchy at two detail
levels:

- `minimal`, the golden contract: symbolic node and token kinds, UTF-8 byte
  `start` and `length`, `missing` only when true, ordered `children`, and token
  source text;
- `verbose`: the same hierarchy and property meanings plus debugging fields
  such as IDs, full spans, reuse and parent information, and trivia indexes.

Minimal omits numeric enum values, capacities, allocation and cache facts,
redundant counts, and storage details. Property order, escaping, and child order
are fixed; children are never sorted. `campc parse` selects the detail level
with a documented option and keeps its command parsing, document envelope,
diagnostics, and conditional context.

## Output mode

An `output` fixture is an ordinary executable with one supported exported
`main`. It observes values only by declaring and calling the recognized
`__intrinsic_log_*` functions; it does not use `Console`, native streams,
foreign output calls, or beta compiler APIs. The service harness compiles an
in-memory closed build input, executes it, captures each `ExecutionLogSink`
record as one line without reformatting its canonical rendering, and appends:

```text
ERRORLEVEL n
```

A program that logs nothing and returns 42 produces only `ERRORLEVEL 42`. The
expected file records logical log records, not terminal newline behavior.

### Service fixture controls

The service harness recognizes these exact line-leading comments when a
fixture needs an execution condition that ordinary source cannot select:

```camp
// Golden target: windows-x64
// Golden run: no arguments => ENTRY_INVALID
// Golden run: argument 41
// Golden lowering demand limit: 1
```

`Golden target` applies only to `output` fixtures. Each nonempty target name
adds one compile-and-run scenario in source order; without the control, the
harness uses its default target. `Golden run` also applies only to `output`
fixtures. Each line adds one invocation in source order and supports only the
two forms above: the exact missing-argument rejection, or one signed scalar
argument. Without the control, the harness invokes `main` once without
arguments.

`Golden lowering demand limit` applies only to `errors` fixtures. It may occur
at most once and must contain a positive `uint`; the harness supplies that
bound to lowering and still requires atomic compilation failure with no
published partial compilation. These controls are fixture inputs, not Camp
syntax or new golden modes. Empty or malformed recognized controls, a repeated
demand-limit control, and out-of-range numeric values are infrastructure
failures rather than expected output.

## Errors mode

An `errors` fixture must fail compilation. It includes a plausible `main` when
the intended error permits one. The harness formats compiler-owned diagnostics,
never captured process output, followed by a nonzero status:

```text
error SYNTAX_EXPECTED_TOKEN (4,9)-(4,14): Expected ';'.
ERRORLEVEL 1
```

Each diagnostic records severity, stable symbolic code, a one-based range, and
its stable message, followed by any related locations in deterministic order.
Paths are fixture-local or absent. Absolute paths, machine names, addresses,
allocator values, host details, cache facts, and nondeterministic IDs are never
written.

## Api mode

An `api` fixture compiles ordinary Camp source (a single file, or the root
module of a project) and compares the **Camp source projection** of the
module's `camp.api` metadata: its authored `export` declarations, or its
`export` and `public` declarations, printed as Camp declarations with no bodies.
The directive is `//!expected api` (default level `public`) or
`//!expected api export`; in a project root it follows `# ` as for the other
modes. The projection prints the declarations as written: it contains no
compiler-generated declarations, no layout and no native names (except an
authored `@symbol`), and constant values print folded where they can be
evaluated at build time. Text is the same output as `campc metadata camp`.

Every `api` fixture also runs three self-checks, and a failed check fails the
fixture with its own message, never as expected output:

1. the projected text analyzes as a standalone module with no diagnostics;
2. projecting that module again at the same level gives the same text;
3. `campc api compare` between the original and re-analyzed metadata reports no
   difference for the printed declarations (the `@awaitwith` and `@noawait`
   rows, which the projection omits by design, are ignored).

An `api` fixture has no bootstrap oracle; its header says so. It tests the
metadata, not expansion or lowering: a generated symbol is covered by an
`output` fixture that uses it, never by an `api` fixture. Do not bless an
expected file that omits a fact the metadata should carry.

## Portable fixture source

`output` and `errors` sources are ordinary Camp so they can later run unchanged
through other Camp compilers. They must not depend on Waystone APIs, beta
service types, compiler-module packages, or internal generated names unless the
fixture deliberately tests a beta integration boundary and says so.

## Independent numbered language suite

`camp-testsuite` is a separate test-only module. Its suite-owned support is
not included by other modules, and it references `camp-service:shared` only.
Both `camp-service`'s module-local `output`/`errors` and `camp-syntax`'s
module-local `tokens`/`cst` support and goldens described above are fully
retired; this suite does not implement token/CST projection for its own
goldens, so that representation-specific proof is not currently exercised by
any golden fixture anywhere in the repository (ordinary unit tests in
`camp-syntax` still cover lexing/parsing directly).
The suite's 24 `goldens/<numbered-group>/` directories use the permanent
`##-#-##-lowerCamelCase` IDs in its Checklist, not the old lane prefixes.
Each group has one parent `@test` and discovers immediate active/skipped roots
only. A root is `.camp`, `.skip.camp`, `.campbuild`, or `.skip.campbuild`;
same-stem project helper `.camp` and `.campbuild` files are supplied to the
closed build universe but are not children. Every helper build must be reachable
through normal project references from the one root. Helpers are ordered by
logical path; the input bound remains one root plus 64 helpers. Malformed or duplicate IDs/stems, simultaneous
active/skipped forms, orphan expectations/helpers, and ambiguous standalone
and project roots fail discovery. Skips do not open source or require expected
files. Expected/actual naming and the no-blind-blessing lifecycle stay as
described above.

An active `.camp` starts with the same `//!expected` directive and supports
all five modes. An active project root starts with a normal build-file comment
`# //!expected output`, `# //!expected errors` or `# //!expected api`, then uses ordinary build
arguments to select explicitly named same-stem local sources. The harness
supplies only its own root and local helper text in memory, never host-file
fallback; production build collection resolves arguments and source selection.
Project token/CST projection is not supported. Language roots and helper builds
cannot select a target or variant. Configuration flags use ordinary build
arguments, not old `// Golden ...` controls.
The suite uses the shared service's token/CST projection, compilation,
diagnostics and execution APIs; no second syntax library is linked into it.
Warnings precede a fixed `OUTPUT` line and normal output in one transcript.
