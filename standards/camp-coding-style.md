# Beta Camp Coding Style

Status: required for new Camp source under `beta/`

Applies to: Camp compiler, Waystone, standard library, sponsored Ext projects,
and Camp code in beta tools and examples

## 1. Purpose and authority

This guide defines the house style for Camp code written in the beta repository.
All new Camp source and tests must follow it from the start.

Imported or migrated source is not required to be reformatted or reorganized
solely to match this guide. When an existing file is changed, new declarations
and substantial new code follow this guide, but unrelated legacy code is not
rewritten without a stage-approved refactoring reason.

Apply guidance in this order:

1. the current Camp language and semantics documentation;
2. the three canonical self-hosting plans and active B-stage plan;
3. this guide and `beta/AGENTS.md`;
4. the owning project/module README and nearby beta source; and
5. historical Waystone, standard-library, or package source as examples only.

When historical source conflicts with the current language, architecture, or
this guide, do not copy the historical convention. Do not invent an API or a
language feature by analogy with C, C++, C#, Java, Rust, or another language.

## 2. General principles

- Prefer direct, unsurprising code over compressed or clever code.
- Make ownership, lifetime, allocation, availability, and error behavior visible.
- Keep target-specific and foreign-ABI details at the narrowest boundary.
- Preserve deterministic results; never depend on filesystem or hash iteration
  order unless the order is explicitly normalized.
- Design data structures for flat 32-bit and constrained-memory systems as well
  as modern hosts.
- Use existing Camp and standard-library facilities after verifying their exact
  signatures in documentation, metadata, or nearby source. Do not invent helpers.
- Comments explain contracts, invariants, reasons, and surprising constraints;
  they do not narrate straightforward statements.

## 3. Project, module, and file organization

### 3.1 Namespaces and modules

Use the canonical flat family namespaces:

```camp
namespace Camp;
namespace Wstn;
namespace Std;
namespace Ext;
```

A file uses the namespace belonging to its project. Compiler modules do not
create namespaces such as `Camp::Syntax` or `Camp::Compiler`. Waystone modules do
not create module-derived namespaces. A module is a `.campbuild` dependency
boundary, not a namespace.

Keep the dependency graph explicit and acyclic. During beta development,
references between beta projects and modules are direct `.campbuild` references.
Directory containment and a shared namespace do not grant access.

Compile each module's source exactly once, as that module. A consuming module
references the dependency's `.campbuild` as a static dependency:

```text
--project-reference ../wstn-core/wstn-core.campbuild:static
```

Do not list another module's `src/*.camp` files in the consumer. Doing so merges
the sources into one module, defeats `internal` and `public` boundaries, and
prevents reuse of the dependency's compiled artifact. Source sharing between
modules is exceptional: document why ownership cannot reside in one module and
add a narrowly scoped exception to repository structure validation before using
it. Build files list direct dependencies rather than copying a dependency's
transitive reference list.

Dependency edges between beta modules use static linkage. Executable and
shared-product modules consume those static `.campbuild` references and choose
their own final artifact kind.

### 3.2 Source and test names

Source filenames use:

```text
<lowercase_namespace>_<lower_snake_case_feature>.camp
```

Examples include:

```text
camp_diagnostics.camp
camp_source_text.camp
camp_parser_recovery.camp
wstn_metadata_table.camp
std_file.camp
ext_ansi_color.camp
```

Tests normally use the same feature name followed by `_tests`:

```text
camp_diagnostics_tests.camp
wstn_metadata_table_tests.camp
```

Tests live with the module or project whose behavior they verify. Do not create
a synthetic integration-test module or cross-product test category.

Every Camp source under a project's `tests/` directory that is included by a
`.campbuild` starts with this file-level requirement:

```camp
requires (TEST_MODULE);
```

The requirement applies to the entire file, including test helpers and types
that are not themselves marked `@test`. Keep it as the first non-comment,
non-blank line so none of the file's declarations enter a non-test build.

### 3.3 File responsibility and size

A file owns one coherent feature or closely related group. One file per type is
not required. Small related IDs, descriptors, or operations may live together
when they share an invariant and change together.

Split a file when it contains independently understandable algorithms,
ownership models, or dependency responsibilities. Around 500–800 lines, review
whether the file still has one coherent responsibility. This is a review prompt,
not a mechanical line limit. A long tightly coupled table or verifier switch may
remain together; unrelated parsing, storage, and presentation code should not.

Do not use a large existing Waystone file as precedent for a new multipurpose
file. Generated output belongs in ignored `cache/`, `tmp/`, or `bin/`, not in a
source directory, unless a plan explicitly designates a generated artifact as
reviewed source truth.

### 3.4 Declaration order

Use this order unless a language construct or a clearer local grouping requires
otherwise:

1. file prelude directives;
2. `using` declarations;
3. the file namespace;
4. file-wide attributes or availability requirements;
5. constants and compact private representation declarations;
6. the primary public or exported declarations;
7. internal cross-file declarations; and
8. file-private implementation helpers.

Keep methods with their owning type. Keep a requirement or attribute adjacent
to the declaration it governs. Use a file-wide `requires` only when most
top-level declarations share the same availability.

## 4. Naming

### 4.1 Identifier forms

Use these forms:

| Construct | Form | Examples |
|---|---|---|
| class, struct, interface, enum, newtype, alias | `PascalCase` | `CompilerService`, `SyntaxNode`, `DocumentId` |
| function and method | `lowerCamelCase` | `parseDocument`, `findSymbol`, `copyText` |
| field, parameter, and local | `lowerCamelCase` | `sourceLength`, `requiredBytes`, `documentId` |
| inline constant and enum value | `UPPER_SNAKE_CASE` | `DEFAULT_PAGE_SIZE`, `RESOURCE_LIMIT` |
| source/test filename feature | `lower_snake_case` | `parser_recovery`, `metadata_table_tests` |

Use meaningful names such as `document`, `buffer`, `diagnostic`, `position`, or
`result`. Avoid placeholder names except for genuinely tiny local loops or
mathematical operations.

### 4.2 Flat-namespace names

Public declarations carry enough domain information to remain clear in the flat
family namespace. Prefer `SyntaxNode` over `Node`, `TargetDescriptor` over
`Descriptor`, and `MetadataTable` over `Table`. Unprefixed generic names are
reserved for abstractions that are genuinely generic across the namespace.

Do not repeat the namespace in a Camp-owned source name. In `namespace Camp`,
name the type `CompilerService`, not `CampCompilerService`; normal ABI lowering
produces `CampCompilerService`. In `namespace Wstn`, use `WirModule`, not
`WstnWirModule`.

Spell acronyms as words within ordinary identifiers:

```text
WirModule
WirEntityId
writeWir
```

Format constants may retain uppercase terminology, such as `WIR_HEADER_SIZE`.

### 4.3 Operation names and properties

Reserve `getXxx` and `setXxx` for members deliberately intended to support Camp
property accessor syntax. A property is a cheap, field-like observation or
assignment.

Use an ordinary verb for other work:

- `findSymbol` for lookup;
- `enumerateTargets` for enumeration;
- `copyText` for copying;
- `writeMetadata` for streaming or serialization;
- `resolveTarget` for resolution; and
- `applyChanges` for mutation.

Do not disguise an expensive query, allocation, I/O operation, or command as a
property getter.

## 5. Formatting

- Indent with tabs. Do not mix spaces into leading indentation.
- Put an opening brace on the line following its declaration or control clause.
- Write one declaration or statement per line.
- Use braces for every multi-statement body.
- A short, structurally obvious single statement may omit braces. Add braces
  when nesting, comments, control transfer, or likely future changes make the
  unbraced form less clear.
- Use blank lines between logical phases, not between every statement.
- Treat approximately 100–120 columns as a soft wrapping target. Clarity and
  stable diffs take precedence over mechanically meeting a column count.
- When a call or declaration no longer reads comfortably on one line, place
  arguments or parameters on separate lines with one tab of continuation
  indentation.
- Preserve nearby vertical formatting for compact tables, initializers, and
  repetitive declarations when doing so makes differences easier to review.
- Do not leave trailing whitespace.

Member access through a pointer uses `.`, never C/C++ `->`.

## 6. Visibility and exported API shape

Use the narrowest visibility that works:

- no modifier for file-private declarations;
- `internal` only for declarations needed by another file in the same project or
  package;
- `public` for the Camp consumer surface; and
- `export` only for declarations that cross the external ABI boundary.

File-private visibility is the normal implementation default, not a fallback.
Do not mark a declaration `internal` speculatively or merely to avoid deciding
where a helper belongs. Before adding `internal`, identify its maintained
consumer in another source file (a test is a valid consumer). If a helper has no
such consumer, leave it unmodified; if its only consumers are a small local
feature, move it beside them when that makes it file-private. Apply the same
rule to members: an `internal` member is a same-module protocol, whereas a
file-private member is implementation detail of its source file.

Choose `public` only for the intended Camp-facing surface of the module, and
choose `export` only when that surface must be visible through the external ABI.
Neither modifier substitutes for an internal implementation seam.

Camp compiler APIs are authored once as direct exported Camp declarations.
Do not create a separately designed C API. Do not use an export projection or
`@symbol` merely to restate the natural exported name of a Camp-owned type or
member.

When an exported signature uses a standard-library type, re-export that type
under the approved Camp-owned name, for example:

```camp
namespace Camp;

export Std::Allocator as CampAllocator;
```

Do not project Camp-owned compiler types. Wrap non-stdlib dependency concepts in
direct Camp-owned declarations when they belong in the compiler API.

## 7. Documentation and comments

### 7.1 Public API documentation

Every public or exported API declaration has a basic caller-oriented `///` doc
comment. Write in terms understandable to a consumer of the API. Explain
compiler, WIR, ABI, or debugger terminology when the caller needs it; do not use
internal implementation vocabulary merely because the implementation does.

The summary is the first line of the doc comment. It is one sentence, or at most
two short sentences. It states the declaration's purpose. Do not put errata,
edge cases, extended behavior, or multiple paragraphs in the summary.

Put behavioral details, qualifications, edge cases, ownership notes, and other
extended discussion in an `@remarks` block. Visually wrapping a remarks paragraph
across several `///` lines is fine.

Document parameters individually using `- parameterName:` entries, normally in
signature order. Prefer parameter-specific documentation to a paragraph that
lumps all parameters together. State what an `out` parameter returns and any
ownership, borrowing, buffer, range, null, or lifetime requirement attached to
that parameter.

Use `@returns` when the meaning of a return value needs explanation. Use
`@example`, `@see`, `@deprecated`, `@category`, and `@overload` only where their
documented metadata role is useful.

Surround references to declarations, members, enum values, parameters, or other
code symbols with square brackets. Do not use Markdown backticks for code
references in Camp doc comments.

Preferred form:

```camp
/// Copies source text into the supplied buffer.
/// @remarks When the destination buffer is insufficient, the return value is
/// [OperationStatus.BUFFER_TOO_SMALL] and does not write beyond the destination.
/// - destination: The buffer where the text is copied.
/// - required: Returns the complete byte count, including when [destination] is too small.
/// - span: The optional source range to copy; the complete source text is copied when omitted.
/// @returns [OperationStatus.OK] on success, or a status describing why the text could not be copied.
OperationStatus copyText(
	char[] destination,
	out uint required,
	TextSpan? span = default);
```

Avoid this form:

```camp
/// Copies source text. The buffer might be too small, in which case it returns
/// `BUFFER_TOO_SMALL`, required receives the size, span is optional, no bytes are
/// written past the destination, and there are several other details callers
/// should understand before using this method.
```

### 7.2 Internal documentation and implementation comments

Non-public declarations do not require blanket doc comments. Add a doc comment
when an internal API has a contract that its callers can easily misuse.

Use sparse ordinary comments in nontrivial implementation code to explain:

- ownership and lifetime invariants;
- ID, generation, and snapshot scope;
- binary-format or ABI constraints;
- overflow and hostile-input assumptions;
- incremental dependency or invalidation rules;
- deterministic ordering requirements;
- target/configuration boundaries; and
- why a non-obvious implementation was chosen.

Do not comment assignments, loops, or branches whose purpose is already clear
from names and structure.

Example:

```camp
// Symbol IDs are valid only in this snapshot. Cross-snapshot correlation uses
// declaration keys; never persist this ID in a package cache.
```

## 8. Camp type and API conventions

### 8.1 IDs, structs, classes, and enums

- Represent compiler and Waystone entity IDs as newtypes over 32-bit carriers.
- Use `nuint` for genuinely address-sized counts or byte sizes, not as a default
  entity-ID type.
- Use a normal struct for small transparent copyable descriptors.
- Use `fixed struct` only when copying the value by value must be prohibited.
- Use `escaped class` for a heap-only owner that should not require repeated
  escaped pointer annotations.
- Do not expose a universal handle or public retain/release protocol in the Camp
  compiler API.
- Omit an enum carrier unless packing, serialization, or a foreign ABI requires
  a specific size.

### 8.2 Parameters and results

- Use `const T*` or a const array view for ordinary read-only aggregate input.
- Use `in T` when generic transport semantics justify it; do not apply it as a
  general substitute for a const pointer.
- Use `out T` for caller-provided result storage.
- Treat `T[]` as a view whose backing ownership and lifetime are documented
  separately.
- Use `prep` only for small, predictably sized results where default stack
  storage is appropriate.
- Return large results through an allocator-owned object, caller buffer with
  required length, iterator, stream, or artifact sink.
- Use the narrowest callable form that works: `fn` without capture, `delegate`
  with reusable context, and `once` for single-consumption continuation shapes.

Do not manually lower arrays, optionals, delegates, interfaces, prepared
returns, or async state into ABI helper fields in ordinary source code. That is
compiler work.

### 8.3 Construction, allocation, and cleanup

Constructors do not throw. If construction can encounter an ordinary failure,
use a factory/result shape or create an object whose status can be queried as
defined by the API.

Tie retained allocations to an explicit owner and allocator policy. An escaped
owner that keeps caller-funded allocations also captures that allocator, for
example with a constructor parameter such as `within this.allocator`. Its
destruction API activates the captured allocator and does not ask the caller to
provide the allocator again. This keeps allocation and eventual destruction in
the same domain even when the object outlives the creating call.

Pair every allocation or native handle with deterministic destruction, cleanup,
or an appropriate `finally` action. Do not store a scoped view in escaped state.

`within` may modify a parameter declaration, or it may introduce an expression
or statement allocation context. It is not an argument modifier. Invoke an
allocator-aware operation by applying the context to the call:

```camp
Result result = within (allocator) performWork(input);
```

When `allocator` is already the method's `within` parameter, it is the active
context and is forwarded implicitly to allocator-aware calls, `new`, and
`delete`. Do not redundantly repeat `within (allocator)`. When code must activate
a retained or genuinely alternate allocator for several operations, prefer a
single statement block:

```camp
within (this.allocator)
{
	delete this.buffer;
	delete this.index;
}
```

Do not write the alpha-accepted legacy form
`performWork(input, within allocator)`. That form has no canonical Camp
semantics, must not appear in beta source, and must be rejected by the beta
compiler.

An allocator-aware library operation must keep every allocation made on behalf
of the call in the caller-supplied context. This includes returned objects,
temporary buffers, child operations, generated delegate state, and matching
cleanup. Do not silently substitute `default` or another allocator. Doing so
hides allocations from tracking allocators, prevents reliable arena and bounded
allocator use, and can conceal leaks from the Camp test runner. Allocating in
one context and deleting in another is a correctness and memory-safety defect.

`within (default)` is not an escape hatch for `#within explicit`, an explicit
default-within policy, missing allocator plumbing, or inconvenient cleanup.
Library code may use it only when the facility is intentionally unconcerned
with caller allocation policy and the reason is documented at the use site.
Executable entry points and narrowly scoped platform facilities are common
examples; an allocator-aware library method is not. If a library genuinely
needs a separate allocation domain, make that domain part of its documented API
or owned state and test both domains explicitly.

Selective internal reference counting is permitted for coarse immutable backing
cores when independently owned façades share them. It is not exposed as the
ordinary public ownership protocol.

## 9. Errors, diagnostics, and control flow

Invalid source, missing dependencies, unavailable targets, cancellation, stale
snapshots or stops, traps, and resource limits are expected compiler outcomes.
Return status-bearing results, diagnostics, or execution events for them.

Use checked `thrown` errors sparingly for exceptional seams. Every caller must
handle or propagate them. Do not use thrown errors as the ordinary diagnostic
pipeline, and do not hide failures in sentinel values unless the API is an
intentional `tryX` shape with explicit output parameters.

Prefer early validation returns over deeply nested control flow. Preserve the
original diagnostic source and related spans. Do not reduce structured failures
to formatted text inside the compiler core.

## 10. Data structures, determinism, and resource use

- Prefer compact arrays, tables, arenas, and owner-scoped 32-bit indexes over one
  allocation or object per token, node, symbol, row, or instruction.
- Use borrowed immutable views over mapped or buffered data where safe.
- Allocate temporary parser, binder, flow, lowering, metadata, and WIR state in
  phase or partition arenas with an explicit release point.
- Partition expensive work by document, body, type group, dependency SCC, or
  another documented key. Do not require every body's detailed analysis to
  coexist in memory.
- Check offset, length, count, multiplication, alignment, and conversion overflow
  before reading or allocating from untrusted source, metadata, package, or WIR
  input.
- Put explicit limits on recursion, nesting, diagnostics, retained snapshots,
  output size, and other attacker- or project-controlled growth.
- Normalize ordering before emitting diagnostics, metadata, WIR, manifests, or
  cache identities.
- Do not rely on 64-bit pointers, enormous address spaces, or gigabytes of RAM.

## 11. Configuration, targets, and interop

Use Camp `requires` and `configured()` semantics. Do not introduce C-style
conditional-preprocessor source. Imported Waystone facts and specs are consumed
through the compiler's target façade; ordinary frontend code does not contain a
private target table or concrete target implementation.

Keep foreign declarations private and narrow. Preserve original foreign header
spellings when writing private native bindings. Use `@symbol` only for a real
foreign or intrinsic symbol contract, not to rename ordinary Camp declarations.
Keep raw pointers, native handles, callspecs, typespecs, and platform constants
inside the boundary layer and translate them to semantic Camp types promptly.

Portable package WIR remains target agnostic. Do not make producer-host order,
paths, facts, widths, layouts, or native library choices part of portable output.

## 12. Tests

Camp tests are top-level functions marked `@test`:

```camp
namespace Camp;

@test
void additionReturnsSum(thrown Assertion*)
{
	assert(2 + 3 == 5);
}
```

Use descriptive lower-camel test names. Do not put tests in static methods,
instance methods, local functions, or lambdas. When a test needs the active
allocator, place `within allocator` before the final `thrown Assertion*` slot.

Tests should verify exact structured behavior:

- diagnostic code, severity, primary span, related spans, and arguments;
- syntax, semantic, metadata, or WIR structure where that is the contract;
- ownership and cleanup, including tracked-allocation leaks;
- cancellation and atomic publication boundaries;
- deterministic results under reordered inputs or worker counts;
- concrete resource ceilings for constrained tests; and
- applicable platform/target results.

Use one coherent behavior per test. Dense table-driven tests are preferred when
many format or grammar inputs share one invariant. Randomized/property tests
record a reproducible seed. Golden files are appropriate when the complete
representation is the behavior under test; do not use a golden merely to avoid
asserting meaningful fields.

Platform-specific stdlib and Waystone target paths require Windows, Linux, and
macOS evidence. Generic paths normally run on the implementation platform while
iterating and receive the cross-platform insurance required by their segment.

## 13. Build files and generated state

Name each module build file after its module. Keep direct dependencies explicit
and order build-file entries consistently with lower-level dependencies before
the module's own source and tests where the build format requires ordering.

Do not embed absolute local paths, hostnames, accounts, credentials, or private
machine settings in source or `.campbuild` files. Machine-local configuration
belongs in ignored `beta/local/`. Scratch, spills, generated fixtures, and
temporary artifacts belong in ignored `tmp/`; reusable generated state belongs
in `cache/`; deliverables belong in project `bin/`; publication staging belongs
in `pub/`.

## 14. Review checklist

Before committing new Camp code, verify:

- the file and namespace match the owning project/module;
- naming, formatting, and declaration order follow this guide;
- every called API exists in current documentation, metadata, or source;
- visibility is no broader than necessary;
- every `internal` declaration has an identified cross-file consumer, and
  helpers remain file-private when co-location makes that possible;
- every public/exported declaration has a concise summary and appropriate
  remarks, parameter entries, return documentation, and square-bracket code
  references;
- property-compatible names are used only for true properties;
- no unjustified enum carrier or `fixed struct` was introduced;
- IDs remain 32-bit and address-sized types are used only for address-sized data;
- array views, pointers, callbacks, interfaces, async state, and borrowed results
  have valid lifetimes;
- constructors do not throw and routine failures use structured results;
- allocations and native resources have deterministic cleanup in the same
  allocation domain;
- allocator-aware library paths contain no undocumented `within (default)` or
  alternate allocator and no `within` argument modifiers;
- large outputs do not use stack-default prepared returns;
- generic code declares every capability it uses;
- target and interop details remain at their boundary;
- output ordering and resource limits are explicit;
- tests cover the changed behavior at the required platform/resource level; and
- no machine-private or generated content is tracked.
