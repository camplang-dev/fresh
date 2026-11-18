# Beta codebase: performance, technical debt and recommendations

## Status at `4e053951`

Added when the review moved into the repository (2026-11-18). The findings below are as written on 2026-11-16 and
are not rewritten; this table says what the tree looked like at `4e053951`, the commit that closed segment B8. The
packages are carried out as stages H0 to H12 of `H-codebase-health.md`, which is the plan and the place for their
status from here on.

| Package | Status |
|---|---|
| 0 | Partly done: `tools/probe-limits.sh` checks depth, not time. H0 adds `tools/probe-performance.sh` and `tools/compare-outputs.sh` |
| 1 | Not started |
| 2 | Not started |
| 3 | Not started; tix d69f open |
| 4 | About half done by tix 3ea6 (`3600c37b`, `c7444cc4`): names moved out of the signature, parameter, attribute, local, capture and constant records into per-owner stores. Type records, `getType` copies and character comparison remain |
| 5 | Not started; tix a19e in review |
| 6 | Not started; tix 9aac open |
| 7 | Not started |
| 8 | Chain walkers iterative for postfix, conditional and operator chains (3ea6); the rest not started |
| 9 | Not started; tix 845e and 5136 in review |
| 10 | Not started; tix 1f16 in review |
| 11 | tix dc97 done (`7daa5228`); e967 open; decision pending |
| 12 | Not started |


Written 2026-11-16 by the B8 orchestrator, at the owner's request. It covers the
beta tree at commit `b5703242` (B8N.8d), plus the agent's uncommitted B8N.9 work
where a file I read happened to be modified.

The recommendations assume segments B8 and B8N are finished first. Nothing here
is a request to change code during BETA-021.

This is a design review. It does not hunt for bugs or for divergence from the
semantics documents.

## 1. Summary

The beta tree is about 196,000 lines of Camp outside tests and goldens: 16
compiler modules (about 141,000 lines, of which `camp-semantics` is 65,000), 22
Waystone modules (about 42,000), the standard library and three Ext packages.

The module graph is clean and acyclic, and the outer shapes are sound: compact
syntax tables, a hashed symbol index, a verified WIR pipeline, an interpreter
that does not recurse on the host stack. The problems are inside the modules.
Eight of them matter most, in this order.

1. **The interpreter looks up tables by linear scan on its hottest
   instructions.** A `LOAD`, `STORE`, `LDI16`, `SEXT`, `ZEXT`, call or return
   scans the whole function table of the module to find the type of one
   register. Interpreted speed therefore falls as the program grows. This is the
   cheapest large win in the tree (section 3.1).
2. **Semantic analysis recomputes instead of binding once.** The type of an
   expression is derived from the syntax every time something asks for it, with
   no stored result during the walk. Each body is also analysed twice and bound
   a third time for lowering (section 3.2).
3. **Names are stored inline as 256-byte buffers in every record, and the
   records are passed by value.** A signature record is about 1.4 KB and a type
   record about 0.85 KB. There are 1,865 by-value reads of a type record. This
   costs time, memory and stack, and it is the debt that grows fastest with
   every new feature (section 3.3).
4. **The binders ask the syntax tree questions as text.** About 300 call sites
   test whether a node "has the token `new`" by comparing source characters,
   and nodes are found again by their source span (section 3.4).
5. **Core lookups are linear.** Type by symbol, structural type interning,
   locals by name, documents by ID, functions in WIR emission (section 3.5).
6. **There is no shared container.** Every table has its own hand-written
   growth function, and many per-body tables are fixed arrays with a silent
   capacity (section 3.6).
7. **There are two compile drivers, and a test build compiles the project
   twice.** The test harness is Camp source assembled from string literals
   inside the compiler (section 3.7).
8. **Several files and functions are too large to change safely**, and the
   semantic layer has absorbed work the architecture plan assigns to lowering
   (section 3.8).

Section 5 turns these into twelve work packages. The first three are small,
contained and measurable. The fourth and fifth are the foundation the rest
stand on.

## 2. Method and confidence

I read source; I ran nothing. The agent's B8N.9 qualification was running on
this machine while I worked, so I took no timings and built no probes. Every
performance statement below is a reading of the code, not a measurement.
Section 5 says which ones to measure first.

How far the reading went, by module:

| Depth | Modules |
|---|---|
| Read the central files in full or in large part | `camp-syntax` (tree), `camp-semantics` (data model, body binder driver, expression typing, type system, body analysis), `camp-service` (compile driver), `wstn-runtime` (dispatch loop and its helpers) |
| Sampled: structure, state records, lookup functions, counts by search | `camp-lowering`, `camp-wir`, `camp-symbols`, `camp-cli`, `wstn-bind`, `wstn-read`, `wstn-emit` |
| Characterised only: sizes, entry points, longest functions | `camp-metadata`, `camp-build`, `camp-packages`, `camp-workspace`, `camp-expansion`, `camp-target`, `camp-target-waystone`, `camp-testsuite`, `wstn-c99`, `wstn-wirs`, `wstn-target`, `wstn-verify`, `wstn-materialize`, `wstn-aot`, `wstn-pack`, `wstn-metadata`, `wstn-cli`, `wstn-tool`, `wstn-lib`, `std-lib`, the Ext packages |

Do not read the absence of a finding in the third row as a clean result.

Record sizes are my count of the declared fields, not `sizeof` output. Counts
of call sites come from text searches and are close, not exact.

Two earlier records cover ground I do not repeat:

- `beta/journals/COMPILER_SCALE_AND_INCREMENTAL_FINDINGS.md` (2026-11-10):
  recursion along list-shaped constructs, stack use on Windows, the missing
  incremental parse, and nine recommendations. All nine still stand. Its
  recommendation 2 (indexed operand access) is partly done: values now carry an
  operand range.
- The performance session of 2026-11-04 (commits `93bb9385` to `147256b6`),
  which removed whole-tree scans, token scans from zero, and descriptor-copying
  signature scans. The patterns it removed are the same family as sections 3.2
  to 3.5; it fixed the worst instances and left the structure.

## 3. Cross-cutting findings

### 3.1 The interpreter's hot path

File: `wstn-waystone/modules/wstn-runtime/src/wir_runtime.camp`, function
`executeRuntimeFrame` (991 lines, the longest function in the tree).

**Linear scans per instruction.** Three helpers find a register's type by
scanning every function record of the module until the function ID matches:
`runtimeFunctionRegisterSize`, `hydrateRuntimeFloatRegister` and
`writeRuntimeFloatRegister`. Each also calls `image.findSection` twice, which
is itself a scan of the section table. The dispatch loop calls them from 25
places:

| Instruction | Scans per execution |
|---|---|
| `LOAD`, `LOAD_GLOBAL` | 2 (size, then float hydration) |
| `STORE`, `STORE_GLOBAL`, `SEXT` | 1 |
| `ZEXT` | 2 |
| `LDI16`, `LOAD_BC`, `LOAD_LOCAL`, `LOAD_FIELD`, `LOAD_X`, `INT_TO_PTR` | 1 |
| every float operation | 1 |
| every call | 1 per argument, 1 for the result, plus the three below |

The cost of one `LOAD` is proportional to the position of the running function
in the function table. A test of a small program does not show it. A program
with ten thousand functions pays ten thousand record comparisons per load in
its last function. This is the property that will hurt when the compiler runs
itself or its own test suites through Waystone.

**More scans on the call path.** Each call also runs:

- `findBoundImportRef`, a scan of every import, to learn whether the callee is
  native;
- `findRuntimeFunctionSignature` (through `copyAggregateParameters`), a scan
  of every function signature;
- for `SWITCH`, `findSwitchBranchForExecution`, a scan of every switch case of
  every function in the module.

The module already has the right idea elsewhere: `findBoundTypeRef`,
`findBoundFieldIndex`, `findWirCallsite` and `findRuntimeFunctionVersion` try
the ID as a position first and scan only as a fallback. The helpers above have
no such fast path.

**Frame cost.** `WirRuntimeExecutionFrame` holds six fixed 256-entry arrays
(registers, float registers, initialised flags, three stack-mark tables), about
7.6 KB. Every call clears a whole frame (`*frame = default`), whatever the
callee's register count. `executeFunctionCore` allocates an array of up to
1,024 frames, about 7.8 MB, on every entry into the interpreter.

**Per-instruction overhead before dispatch.** Each instruction pays two writes
to the context, a call to `shouldStopRuntimeExecution`, two 64-bit modulo
operations on the instruction counter, two debugger checks, a profile counter,
and a four-way comparison for wide opcodes. Operand reads call
`isRuntimeRegisterUninitialized` even when checking is off.

**Dispatch and memory access.** Dispatch is a chain of 78 `else if (opcode ==
...)` tests, not a `switch`. Whether the C compiler turns that into a jump
table depends on the back end; it should not be left to chance.
`readRuntimeScalar` and `writeRuntimeScalar` move a value one byte at a time in
a loop, and `copyRuntimeBytes` copies objects one byte at a time.

None of this needs a WIR format change. All of it is inside one module.

### 3.2 Semantic analysis recomputes instead of binding once

Files: `camp_body_bind.camp` (9,553 lines), `camp_expression_bind.camp` (3,129),
`camp_executable_bind.camp` (11,976), and the driver
`camp-service/src/camp_service_compilation.camp`.

**No stored result during the walk.** `describeSemanticExpression` takes a
syntax node and returns its type and value category. It is a pure recursive
function: describing a parenthesised expression, a unary expression, a cast, an
assignment or a call describes the operands again from scratch, including
overload resolution for a nested call. It has about 85 call sites: 56 in the
body binder, 12 in itself and its helpers, the rest in the lambda, lifetime,
constant and common-type code.

**The driver is a flat loop, not a tree walk.** `bindSemanticBodyNodes` visits
every node of the body in index order and calls `describeSemanticExpression` on
each expression node. So an expression is described once for itself and once
more for every enclosing expression. The `validateSemantic...` functions that
run on each node then describe its children again. The cost for one body is at
least the number of nodes times the nesting depth, times a constant that grows
with every new validator.

**Nested calls may be worse than that.** The helper that types a call's
arguments (`expressionCallArgumentTypes`) has 12 call sites, three of them in
the two functions that describe a call. If two run for the same call, the cost
of `f(g(h(x)))` doubles with each level. I did not trace which combine on one
path. This is the first thing to measure (section 5, package 0).

**Each body is analysed twice and walked a third time.**

1. `compilationBindBodies` creates a `SemanticBodyAnalysis`, binds every
   authored body into it to collect diagnostics, and deletes it.
2. `compilationLayOutIterators` creates a fresh one. Lowering then demands
   bodies, and `bindSemanticExecutableBody` calls `bindSemanticBody` again for
   each, repeating all of step 1 for every body that is lowered.
3. `bindSemanticExecutableBody` then walks the same syntax a third time to
   build the executable model.

A generator or async body is bound once per generated role (factory, `next`,
`destroy`, adapter, entry, resume, complete), each from the same source body.

**Twelve steps per body.** `bindSemanticBodyCore` runs twelve steps in turn
(locals, lambda captures, the node loop, postpones, lambda evidence, untargeted
arrays, shadow cleanup, lifetimes, constructor fields, base use, dependencies,
return check), and the node loop ends with five more. I read the first four;
they each scan the body. Each step rediscovers facts an earlier one had.

**Lowering can restart from zero.** When a body fails to lower because its
requirement is false for the target, `compilationLowerProgram` marks it omitted
and lowers the whole module again. The loop is bounded by the signature count.
A library with many platform-specific declarations can pay many whole-module
lowerings.

The design this points to is the usual one: bind each expression once,
bottom-up, into a table indexed by syntax node; make every validator and the
executable binder read that table. The table already half exists
(`SemanticBodyAnalysis.expressions`, with a hash index); it is filled as a
by-product and read only by the executable binder.

### 3.3 Names as inline buffers; large records by value

File: `camp_signature_types.camp`, `camp_semantic_types.camp`,
`camp_body_types.camp`, `camp_executable_types.camp`.

There is no name table in the compiler. A name is copied into a
`fixed char[256]` field of whatever record mentions it:

| Record | Inline text | Approximate size |
|---|---|---|
| `SemanticSignatureDescriptor` | five 256-byte names and a 16-byte call spec | 1.4 KB |
| `SemanticParameterDescriptor` | name, default text, source-capture argument | 0.85 KB |
| `SemanticTypeDescriptor` | name, type spec, call spec | 0.85 KB |
| `SemanticAttributeDescriptor` | name, argument text | 0.55 KB |
| `SemanticLocalRecord` | name | 0.3 KB |
| `SemanticExecutableValueDescriptor` | none, but 32 generic type arguments inline | 0.3 KB or more |

The consequences compound:

- **Copies.** `types.getType(id)` returns the 0.85 KB record by value, and it
  has 1,865 call sites, most of them reading one field (`.kind`).
  `signatures.getSignature(id)` returns 1.4 KB by value (333 sites), and about
  250 parameters are a `SemanticSignatureDescriptor` by value, among them one of
  `describeSemanticExpression`, which is recursive.
- **Stack.** The journal of 2026-11-10 traced the Windows Debug stack overflow
  (ticket 3ea6) to about 100 `fixed char[...]` buffers in recursive binder
  frames. Search finds about 210 such buffers in `camp-semantics` today, 55 of
  them in the body binder.
- **Memory.** A new `SemanticSignatureSet` allocates room for 256 signatures,
  1,024 parameters and 512 attributes before it reads any source: about 1.7 MB
  by my count. One run of the golden suite makes about a thousand compilations.
- **Cache behaviour.** `findStructural` and `findBySymbol` walk the type table
  reading one small field per 0.85 KB record.
- **Truncation.** Text longer than the buffer cannot be stored. Ticket 366c
  (attribute argument capped at 96 characters) is one instance; raising the
  capacity to 256 fixed that case and made every record larger.
- **Comparison.** Names are compared character by character everywhere,
  because there is no ID to compare.

This is the item whose cost rises fastest. Every new feature adds call sites
that copy these records and new fields that widen them.

### 3.4 Syntax queried by text and by span

**Token text instead of syntax facts.** The binders decide what a node is by
searching its source text. `bodyNodeHasToken(tree, node, "new")` scans every
token inside the node's span and compares characters. The body binder alone
has 151 such tests, the executable binder 61, expression typing 27, lifetimes
25. A single unary expression is tested for `-`, `!`, `^`, `+`, `~`, `&` and
`*` in turn, each a fresh scan.

Two costs follow. The scan is proportional to the size of the node, so a test
on a large expression or a block is not constant time. And the test is
imprecise: it reports a token anywhere inside the span, including inside a
nested argument or lambda, so correctness depends on each caller knowing that
the token cannot occur deeper. That is a standing source of misunderstandings.
Ticket 9aac (constant evaluation and attribute validation re-lex source text)
is the same habit.

The parser knows the operator, the keyword and the role of each child when it
builds the node. That knowledge is discarded and rediscovered.

**Spans as identity.** Semantic records keep source spans, not syntax IDs, and
find their node again by search: `findSemanticBodyNode(tree, signature.span,
name)`, `bodyNodeAtSpan(tree, span, kind)`. Two nodes can share a span (a
wrapper and its only child), which is why these helpers also take a kind or a
name to disambiguate. An incremental parser, which the architecture plan
requires, cannot be built on span identity: every span after an edit moves.

**Kind tests as chains.** The compiler and Waystone sources have 27 `switch`
statements in total.
Dispatch on a node kind, a value kind or an opcode is almost always a chain of
`if`/`else if`, up to 78 arms.

### 3.5 Linear lookups in core tables

| Lookup | Where | Cost per call |
|---|---|---|
| Type of a declaration (`findBySymbol`, 206 sites) | type system | all types |
| Existing pointer, array, qualified or callable type (`findStructural`) | type system; runs on every `&x`, slice, cast | all types, with text comparison of specs |
| `getPrimitive(kind)`, `getVoid()` | type system | scan until found |
| Local by name (`expressionFindLocal`) | every name expression | all locals of the body, text comparison over 0.3 KB records |
| Syntax tree of a document (`bodySourceTree`) | every body | all documents |
| Lowered function by ID | WIR emission | all functions (ticket d69f, open) |
| Whole-body scans for one fact (address taken, operand owner) | lowering, 65 loop sites | all values or operands of the body |
| Function, signature, import, switch | interpreter (section 3.1) | all records of the module |

Each is cheap on a 100-line golden. On a whole-program compile of the compiler
itself the type table and signature table hold tens of thousands of entries,
and these scans run inside the per-expression path of section 3.2.

### 3.6 No shared container; fixed capacities

**Hand-written growth.** Every table has its own `reserveX` or
`ensureXCapacity`: allocate, copy element by element, delete, cast. I counted
more than 50 such functions across `camp-syntax`, `camp-semantics`,
`camp-lowering`, `camp-service`, `camp-metadata` and `wstn-emit`. They differ
in small ways. Some grow several parallel arrays at once and return on the
first failed allocation without releasing the earlier ones
(`SemanticSignatureSet.reserveSignatures` is one). The standard library has
`List`, `HashMap` and `HashSet`; the compiler core does not use them.

**Parallel arrays.** Related facts are kept as separate arrays indexed
together (`cleanupNodes`, `cleanupValues`, `cleanupFlags`,
`cleanupEvaluated`), where one array of a small struct would keep them in step
by construction.

**Fixed arrays with silent capacities.** Per-body state holds fixed arrays
whose sizes are limits on valid programs:

| State | Fixed tables |
|---|---|
| `SemanticBodyBindState` | 512 targeted arrays, 16 pending lambda locals |
| `SemanticExecutableBindState` | 16 handlers, 32 cleanups, 256 yield sites, 128 spilled values |
| `ScalarLoweringState` | 256 vtable classes |
| `ScalarBodyState` | 32 return pointer addresses, 16 copy-back arguments, 32 capabilities, 16 spilled owners |

Ticket a19e (in review) replaced some lowering and project tables with
input-sized ones. These remain. A program that exceeds one gets a resource
diagnostic at best.

**Build-graph limits are close.** `BUILD_MAX_MODULES` is 96 and
`BUILD_MAX_PROJECTS` is 32. The beta tree is 42 modules today, and `camp-wir`
alone references 16.

### 3.7 Drivers, test builds and whole-program compilation

**Two drivers.** `compileProjectOnce` (`camp_service_compilation.camp`) and
`analyzeCompilerSnapshot` (`camp_service_semantics.camp`) each run parse,
symbol index, types, constants, signatures, expansion and bodies, in separately
written code. The incremental store in `camp-workspace` serves only the second.
A phase added to one must be added to the other by hand.

**A test build runs the front half twice.** `compileProject` in test mode
parses and binds every declaration once to discover tests, generates a
harness, and then compiles everything again from the start with the harness
added.

**The harness is source text in string literals.**
`camp_service_test_harness.camp` assembles Camp source with
`builder.line("...")`, including a tracking allocator. That code is not
checked until a test build parses it, and it reports results by logging a
marker and a fixed sequence of values that the runner reads back in order.
Ticket 5136 (in review) moved the factory-test wrapper out of source rewriting;
the harness itself is still text.

**Build files are edited as text in the CLI.** `camp_cli_build.camp` flattens
build files into one character list and decides whether to add the standard
library by matching the strings `--nostdlib` and `std-lib.campbuild` line by
line. `camp-build` already parses these files into a model.

**The symbol index is built twice** per compile, the second time after
iterator states are predeclared.

**Everything is one compilation.** Every source of every referenced module is
parsed and bound in one type system and one signature set. The module
boundaries in the build graph do not yet reduce work. Segment B9 (composable
WIR packages) is the planned answer; the linear lookups of section 3.5 set how
much it matters until then.

### 3.8 Oversized units and blurred layers

**Files.** `camp_executable_bind.camp` is 11,976 lines and `camp_body_bind.camp`
9,553. `wir_c99.camp` is 6,226, `camp_signature_bind.camp` 5,331,
`wir_runtime.camp` 4,854, `camp_wir_emit.camp` 3,948,
`camp_service_compilation.camp` 3,508. Ticket 845e (in review) addressed the
monoliths; these are the sizes after it.

**Functions over 400 lines:** `executeRuntimeFrame` (991),
`emitCampSourceMetadataWir` (778), `compilerDiagnosticEntry` (546),
`campWirEmitInstruction` (504), `lowerScalarStatement` (485),
`semanticExecutableAppendCall` (436), `scalarLowerConstruction` (422),
`parseC99AssignmentExpression` (408), `expressionPostfixBindMemberAccess`
(402).

**Layering.** The architecture plan gives `camp-lowering` the async and
iterator implementations and gives `camp-expansion` the visible declarations.
In the tree, the state machines for generators and async functions are built
inside the semantic executable binder (`semanticGeneratorLowerFactory`,
`semanticAsyncLowerEntry`, `semanticAsyncLowerResume`), along with cleanup
ordering and lambda capture seeding. `camp-expansion` calls back into that
binder to lay out iterator states. The executable binder is therefore a binder,
a desugarer and part of lowering at once, which is why it is the largest file.

**Diagnostics pass through three hand-kept layers.** Each module has its own
code enumeration (259 body codes, 202 signature codes, 68 type codes, 28
lowering codes). The service maps them to 540 `CompilerDiagnosticCode` values
in functions that are long `if` chains (`compilationBodyDiagnosticCode` is
about 220 lines), and a 546-line function maps those to catalogue entries. A
new diagnostic touches four files.

**Planned modules that do not exist.** `camp-execution`, `camp-debug`,
`camp-publish` and `camp-test` are in the plan's module table. Their work
currently lives in `camp-service`, `camp-wir` and `camp-cli`.

## 4. Module by module

"Hot path" means a cost on the per-expression, per-instruction or per-body
path. "Debt" means design that will cost more to change later.

### 4.1 Compiler

| Module | Lines | Hot-path concerns | Debt | Priority |
|---|---|---|---|---|
| `camp-core` | 162 | none | Too small: no name table, no shared container, no arena. The plan lists "common tables" here | high, as the home of packages 4 and 5 |
| `camp-syntax` | 7,269 | `wrapNode` reverse edge scan (short in practice); `firstNodeBeyondDepth` is nodes times depth, bounded by 320 | Nodes carry absolute token positions and their own IDs, so subtrees cannot be shared between trees; `reparse` is a full parse. Operator and keyword facts are not recorded on nodes. Chain and depth caps stand in for iterative parsing | medium |
| `camp-symbols` | 2,413 | none found after the 2026-11-04 work | Index is rebuilt whole, twice per compile | low |
| `camp-build` | 3,597 | none | Hard limits of 96 modules, 32 projects, 256 references per module | low, but raise the limits before self-hosting |
| `camp-target`, `camp-target-waystone` | 1,568 | none | none found | none |
| `camp-semantics` | 64,802 | sections 3.2 to 3.5: recomputed expression types, by-value records, text probes, linear type and local lookups | The centre of the debt: inline names, two binders over the same syntax, desugaring inside the binder, 216 fixed text buffers, fixed per-body tables | highest |
| `camp-expansion` | 3,405 | calls the executable binder to lay out iterators | Circular in spirit with semantics (3.8); `ABI_*_CAPACITY` tables | medium |
| `camp-lowering` | 23,038 | 65 whole-body scan loops; module-wide retry in the driver | One recursive group of about 216 mutually recursive functions (journal, section 7); fixed per-body tables; chain recursion | high |
| `camp-wir` | 5,196 | function lookup by scan (d69f) | 504-line instruction emitter; format limits reported as "unsupported lowering" (12c5) | medium |
| `camp-metadata` | 8,464 | not examined | 778-line emit function; a Camp source printer and speller (2,048 lines) that must track every syntax addition | medium |
| `camp-packages` | 1,166 | not examined | 96-dependency limit | low |
| `camp-workspace` | 2,814 | not examined | Serves only the analysis driver; one retained generation | medium, with package 9 |
| `camp-service` | 10,594 | double compile in test mode; bodies bound twice | Two drivers; harness as string literals; three-layer diagnostic mapping; holds execution and test work the plan puts in other modules | high |
| `camp-cli` | 4,971 | none | Build files handled as text beside `camp-build`'s model | low |
| `camp-testsuite` | 1,690 of harness | each golden is a full compile | none found in the harness | low |

### 4.2 Waystone

| Module | Lines | Hot-path concerns | Debt | Priority |
|---|---|---|---|---|
| `wstn-runtime` | 10,547 | section 3.1 | 991-line dispatch function; image bytes re-read where the loader could have decoded once | highest for execution speed |
| `wstn-bind` | 1,141 | `findBoundImportRef` is a scan on every call; type and field lookups have a fast path | none found | with package 1 |
| `wstn-read` | 686 | `findSection` is a scan used inside hot helpers | none found | with package 1 |
| `wstn-emit` | 1,788 | none found | twelve copies of the growth function | low |
| `wstn-verify`, `wstn-materialize` | 2,053 | not examined; they run once per compile | ticket 8318 (in review) addresses a per-instruction cost in materialisation | low |
| `wstn-c99` | 7,505 | not examined | A single-pass C compiler: the parser emits WIR as it parses, with no tree. One 6,226-line file. Tickets e967 and dc97 are symptoms of having no place to revisit a decision | decide its future (package 11) |
| `wstn-wirs` | 4,946 | not examined | none found | none |
| `wstn-target` and targets | 4,819 | not examined | none found | none |
| `wstn-aot`, `wstn-pack`, `wstn-metadata`, `wstn-cli`, `wstn-tool`, `wstn-lib`, shims | about 8,000 | not examined | `disassemble` is an empty module directory | none |

### 4.3 Libraries

`std-lib` (8,897 lines) and the Ext packages were not reviewed for design. One
fact matters to the recommendations: `HashMap` stores the hash per slot and
chains by bucket, which is suitable for the compiler's own tables if package 5
chooses to use the library containers.

## 5. Recommendations

Twelve work packages, in the order I would do them. Each should be its own
ticket set with the owner's approval. Packages 1 to 3 need no design decision
and can start as soon as B8N closes. Packages 4 and 5 are the foundation: doing
6 to 9 before them means doing those twice.

### Package 0: measure first

Before any change, build the probes that tell which findings are real costs.
This is recommendation 8 of the 2026-11-10 journal, extended.

- Promote the journal's Appendix A harness into `tools/`.
- Add nesting shapes: `f(f(f(...)))` at depths 4, 8, 12 and 16; nested
  parentheses; nested member calls. If time doubles per level, section 3.2's
  worst case is confirmed.
- Add an interpreter benchmark: the same tight loop placed as the first and as
  the last function of a module with 10, 1,000 and 10,000 functions.
- Record instructions per second and compile time per shape, on all three
  hosts.

Done when the numbers are in a journal entry and the probes run as a gate.

### Package 1: interpreter tables

Scope: `wstn-runtime`, with small additions to `wstn-bind` and `wstn-read`. No
format change.

- At load time, build per function: the register type, size and execution
  class arrays; the parameter types; a flag for "callee is an import"; the
  switch table. Index them by function position.
- Cache the section views on the loaded module; remove `findSection` from
  every per-instruction helper.
- Replace byte-loop scalar reads and writes with width-specific ones, and
  object copies with the platform block copy.
- Size a frame by its function's register count; stop clearing 7.6 KB per
  call; allocate the frame stack once per thread, not per entry.
- Hoist the per-instruction checks: one countdown for the yield and limit
  checks, and a separate loop body when no debugger is attached.
- Dispatch with a `switch`.

Done when the benchmark of package 0 shows the same speed for the first and
last function of a 10,000-function module.

Why first: it is contained, it has no design risk, and every test suite and
every self-hosting milestone runs through this loop.

### Package 2: bind each body once per compile

Scope: `camp-service` driver, small changes in `camp-semantics`.

- Keep the `SemanticBodyAnalysis` that `compilationBindBodies` fills and hand
  it to iterator layout and lowering, so no body is analysed twice.
- Replace the whole-module lowering retry with per-body omission: skip a body
  whose requirement is false before lowering it, or continue past it.
- Build the symbol index once.

Done when a counter of `bindSemanticBodyCore` calls equals the number of
bodies, and a module with many false-requirement declarations lowers once.

### Package 3: indexes for the core lookups

Scope: `camp-semantics`, `camp-wir`.

- A symbol-to-type array and a hash for structural types in the type system;
  primitive and `void` IDs stored as fields.
- A document-to-tree array.
- Local lookup by scope: a per-body name hash or a scope chain.
- Close ticket d69f (function lookup in WIR emission and lowering).

Done when compile time for the journal's "structs", "locals" and "funcs"
shapes is linear to 20,000 items.

### Package 4: a name table and reference access to records

Scope: `camp-core` and every compiler module. The largest mechanical change.

- Add an interning name table to `camp-core`: a 32-bit `NameId`, one copy of
  the bytes, equality by ID.
- Replace the `fixed char[...]` name fields in signature, parameter, type,
  attribute and local records with `NameId`. Keep long text (defaults,
  attribute arguments) in a text arena with start and length.
- Give the type system and signature set accessors that do not copy:
  `typeKind(id)`, `typeRef(id)`, a pointer or `in` view of a signature. Change
  the 256 by-value `SemanticSignatureDescriptor` parameters to references.

Stage it so each step builds and passes: accessors first and migrate the hot
sites; then names; then parameters.

Done when no semantic record has an inline text buffer, `getType` by value is
gone from the binders, and the Windows Debug suites of ticket 3ea6 pass at the
64-level nesting limit.

Why now: 1,865 call sites today. Every feature added before this package adds
more.

### Package 5: one growable table, and no fixed per-body tables

Scope: all compiler modules and `wstn-emit`.

- Choose one container: the library `List<T>`, or a compiler-local table type
  if arena allocation or 32-bit indices require it. Decide once.
- Replace the hand-written growth functions with it.
- Turn the fixed per-body arrays of section 3.6 into tables sized from the
  body, and parallel arrays into arrays of structs.
- Raise or remove `BUILD_MAX_MODULES` and `BUILD_MAX_PROJECTS`.

Done when a search for `ensure...Capacity` and `reserve...` growth bodies
finds only the container, and the journal's resource-limit shapes (1,000
cleanups, 400 regions) compile.

### Package 6: syntax facts on nodes

Scope: `camp-syntax`, then the binders.

- Record on each node what the parser already knows: operator kind for unary,
  binary and assignment nodes; allocation form for construction (`new`,
  `stackalloc`, neither); keyword for keyword statements; flags such as
  `await`, `configured`, `postpone`.
- Give semantic records syntax IDs instead of spans for finding their nodes.
- Replace the roughly 300 token-text tests, a file at a time. Close ticket
  9aac with it.
- Use `switch` for kind dispatch as files are touched.

Done when `bodyNodeHasToken` and its relatives have no callers in the binders.

This also removes an obstacle to the incremental parse of the journal's
recommendation 7.

### Package 7: a bound expression table

Scope: `camp-semantics`. Depends on packages 4 and 6.

- Bind expressions once per body, children before parents, into the
  expression table keyed by syntax node.
- Make every validator, the lifetime pass, lambda capture analysis and the
  executable binder read the table. `describeSemanticExpression` becomes the
  function that fills it, called once per node.
- Fold the twelve per-body passes into the fewest walks that keep the
  diagnostics and their order.

Done when the nesting probes of package 0 are linear, and no goldens change.

This is the highest-risk package, because diagnostic order and the handling of
`auto` locals typed late (lambda results) depend on today's order of passes.
The golden suite is the safety net; it must be green and unchanged before and
after each step.

### Package 8: desugaring out of the binder

Scope: `camp-semantics`, `camp-expansion`, `camp-lowering`. Depends on 7.

- Move generator, async, cleanup and lambda-context construction out of
  `camp_executable_bind.camp` into a stage that rewrites the bound model, in
  the module the architecture plan names for it.
- Bind a generator or async source body once and derive the roles from that
  one result.
- Split what remains by construct. Make the journal's chain walkers iterative
  as each file is touched (its recommendations 1 and 3).

Done when the executable binder contains no state-machine construction and no
file in `camp-semantics` exceeds a size the owner sets.

### Package 9: one driver, one test compile

Scope: `camp-service`, `camp-workspace`.

- One phase list used by both analysis and compilation, with the incremental
  store behind both.
- Discover tests from the first compilation's signatures and add the harness
  without parsing and binding the project again.
- Keep the harness as real Camp source in the repository, compiled and tested
  like any module, or build it in lowering as ticket 5136 did for factory
  wrappers.
- Return test results through a typed channel, not an ordered log sequence.
- Move execution, test and publish code into the modules the plan names, or
  amend the plan's table to match the tree.

Done when `campc test` parses and binds each source once.

### Package 10: one diagnostic table

- One source of truth per diagnostic: code, severity, message, arguments.
  Generate the enumerations and the mapping from it; commit the generator
  (ticket 1f16).
- Replace the mapping `if` chains with table lookups.

Done when adding a diagnostic is one entry in one file.

### Package 11: decide what `wstn-c99` is for

A single-pass C compiler without a tree cannot grow much further; tickets e967
and dc97 show the limit. Decide between giving it a tree and a second pass, and
freezing it at the subset the shims and qualification need. This is a product
decision for the owner, not an engineering one.

### Package 12: build files as a model in the CLI

Replace the text flattening in `camp_cli_build.camp` with calls on the
`camp-build` model, including the implicit standard-library reference. Small,
and it removes a second reading of the build-file grammar.

## 6. What costs more the longer it waits

| Item | Why it grows |
|---|---|
| Package 4 (names and by-value records) | Every new feature adds call sites and fields. 1,865 type reads today |
| Package 6 (text probes) | Every new syntax form adds probes, and each probe can be confused by the next form |
| Package 7 (bound table) | Every new validator adds a recomputation and a dependence on pass order |
| Package 8 (desugaring in the binder) | Every async, iterator or lambda fix lands in the largest file |
| Package 5 (containers, fixed tables) | Every new table copies the growth function; every new per-body fact adds a silent limit |
| Package 9 (two drivers) | Every phase is written twice |

Packages 1, 2, 3, 10, 11 and 12 do not get harder with time. They are ordered
early because they are cheap or because other work runs on top of them.

## 7. What is sound and should be kept

- The module graph: explicit static references, no cycles, Waystone entering
  only where the plan says.
- The syntax tree's compact tables, packed child edges, start-order index and
  body index.
- The symbol index after the 2026-11-04 work: record hashes and per-name
  chains.
- The explicit dependency work list in the body binder, which keeps a long
  call chain off the host stack.
- The WIR pipeline's shape: emit, read back, verify, materialise, bind.
- The position-first lookups in `wstn-bind`, `wstn-read` and the function
  version table. Package 1 extends that idea to the tables that lack it.
- The interpreter's frame array: program calls do not recurse on the host
  stack.
- The golden suite. It is what makes packages 4 to 8 possible at all: each can
  be staged with the suite unchanged as the acceptance test.

## 8. Related tickets

| Ticket | State | Relation |
|---|---|---|
| 3ea6 | open | Windows stack overflow; package 4 removes the cause |
| d69f | open | linear function lookup; package 3 |
| 9aac | open | re-lexing in constant evaluation; package 6 |
| 12c5 | open | format limits reported as unsupported lowering; `camp-wir` |
| 366c | open | attribute text capped; package 4 |
| 845e | review | monolithic binders and `compileProject`; packages 7 to 9 go further |
| a19e | review | fixed caps to input-sized tables; package 5 finishes it |
| 5136 | review | factory wrapper built in lowering; package 9 does the same for the harness |
| 1f16 | review | diagnostic table generator; package 10 |
| e520 | review | register allocation; no further recommendation here |
| e967, dc97 | open | C99 front end; package 11 |

No ticket exists for packages 0, 1, 2, 4, 5, 6, 7, 8 or 12. I have filed none;
that is the owner's decision.
