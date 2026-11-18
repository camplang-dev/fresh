# B0. Self-Hosting Implementation Index and Completion Ledger

Status: canonical execution checklist  
Architecture: `1-self-hosting-program-plan.md`,
`2-waystone-product-plan.md`, and
`3-camp-compiler-architecture-plan.md`

## 1. How to use this ledger

Segments and stages execute in numeric order unless the active segment
explicitly permits safe parallel work. B8N, inserted by owner decision on
2026-11-15, runs after B8 and before B9. Before starting a stage:

1. read the entire stage and its segment gate;
2. confirm every prerequisite stage is checked here;
3. record the intended tests and resource/platform lanes; and
4. keep changes within `beta/` and the permitted agent-owned remote locations.

To finish a stage:

1. run every required targeted, regression, resource, and platform test;
2. preserve paths to logs, fixtures, artifacts, and measurements;
3. check every completion criterion in the segment document;
4. perform at least one commit with trailer `Beta-Stage: Bn.s`; and
5. only then check the corresponding stage below.

Segment completion additionally requires its full gate, three-platform suite
where the segment declares one, README/comment review, debt/refactoring ledger,
and a clean criterion-accounting report. An unchecked stage or criterion is not
implicitly deferred. Use the canonical `NO_LONGER_RELEVANT`, `SUBSUMED`, or
`APPROVED_OMISSION` records when a reviewed plan change genuinely requires one.

Completed stages retain their historical complexity/reasoning labels. Every
unfinished-stage table instead has four relative 1–10 estimate columns:

- `V` (Volume): lines of implementation/test code, from very few to among the
  most in the program;
- `D` (Difficulty): algorithmic/implementation difficulty, from straightforward
  intermediate work to work requiring an experienced compiler/product architect;
- `A` (Agentic): how little of the work is direct code/test writing, where 1 is
  almost entirely code writing and 10 is dominated by analysis, environment,
  integration, and test-fix-test-fix loops; and
- `C` (Criticality): cost of correcting a flawed design later, from cheap to
  among the most expensive in the program.

For example, `Vol 4`, `Dif 10`, `Agent 2`, and `Crit 7` mean volume 4/10,
difficulty 10/10, agentic 2/10, and criticality 7/10. Scores compare stages
within this program, not software work generally, and do not imply elapsed-time
guarantees.

## 2. Progress balance

| Segment | Planned work share | Cumulative | Principal result |
|---|---:|---:|---|
| B1 | 6% | 6% | Safe beta repository, imported history, bootstrap/test tooling |
| B2 | 9% | 15% | Production WIR container and metadata tables |
| B3 | 10% | 25% | Portable predicates and extensible target/materialization system |
| B4 | 10% | 35% | Persistent interpreter foundation and complete semantic WIRS |
| B5 | 11% | 46% | Camp service core, syntax, build, and snapshots |
| B6 | 12% | 58% | Camp semantics/incremental engine plus runtime/debug readiness |
| B7 | 9% | 67% | Complete interpreted Camp lowering, portable WIR, build, and run |
| B8 | 7% | 74% | Beta test runner and the shared C-free stdlib compiled and tested by beta |
| B8N | — | — | Waystone interpreter executes WIR as the host does (inserted 2026-11-15; outside the original shares) |
| B9 | 8% | 82% | Composed WIR/package graphs and LSP day-to-day readiness |
| B10 | 13% | 95% | Package publication, advanced execution, AOT, and public clients |
| B11 | 5% | 100% | Self-hosting, product releases, recovery, and authority cutover |

The midpoint lies between B5 and B6: the planned cumulative work moves from 46%
to 58%, rather than postponing most compiler complexity to the final segments.

### 2.1 Primary module ownership by segment

Modules are created only when the segment gives them real source, tests, and a
dependency role; this map does not authorize empty scaffolding.

| Segment | Principal implementation homes |
|---|---|
| B1 | root/project tools and READMEs; first required `wstn-*` and `camp-*` bootstrap modules |
| B2 | `wstn-core`, `wstn-read`, `wstn-write`, `wstn-verify`, `wstn-metadata`, `wstn-wirs`, `wstn-cli` |
| B3 | `wstn-target`, `wstn-bind`, concrete `wstn-target-*` packages |
| B4 | `wstn-runtime`, `wstn-wirs`, `wstn-cli` |
| B5 | `camp-core`, `camp-syntax`, `camp-build`, `camp-workspace`, initial `camp-service`, `camp-cli` |
| B6 | `camp-symbols`, `camp-semantics`, `camp-expansion`, `camp-metadata`, `camp-packages`, `camp-workspace`; `wstn-runtime`, `wstn-debug` readiness |
| B7 | `camp-symbols`, `camp-expansion`, `camp-semantics`, `camp-metadata`, `camp-lowering`, `camp-wir`, `camp-service`, `camp-cli`; minimum surviving stdlib console/string slice; `LOG`-opcode additions to `wstn-core`, `wstn-verify`, `wstn-wirs`, `wstn-runtime`, `wstn-cli`, `wstn-tool`, `wstn-pack`, `wstn-aot` (Stages B7.15-B7.19) |
| B8 | `camp-test`, `camp-build`, `camp-semantics`, `camp-lowering`, `camp-service`, `camp-cli`; synchronized `std-lib` and its beta build file; root synchronization tools |
| B8N | `wstn-runtime`, `wstn-target`, `wstn-target-avr`, `wstn-target-flat64`, `wstn-cli`; runtime API callers in `camp-wir`, `camp-service`, `camp-cli` |
| B9 | `camp-packages`, `camp-workspace`, `camp-wir`, `camp-service`, `camp-cli`, `camp-lsp`, `ext-ansiterm`, `ext-argparser`, `ext-json` |
| B10 | package publication services; `camp-debug`, `camp-dap`, `wstn-aot`, `wstn-object`, `wstn-pack`, concrete target packages, `camp-publish`, static Waystone runtime artifacts, and foreign-client samples |
| B11 | `wstn-c99`, product release tools/docs, bootstrap and release manifests |

### 2.2 Canonical criterion traceability

This table is a navigation aid, not a substitute for the criterion ledger
created in B1.2. That ledger maps every individual criterion ID to evidence and
is the authority for closure.

| Canonical criterion family | Implementation segments |
|---|---|
| Program `ENG.*` | every segment gate; final audit B11.8–B11.9 |
| Program `P0.*` | B1 |
| Program `P1.*` | B2–B4, completed/productized in B9 and B11 |
| Program `P2.*` | B5–B6 and resource qualification B10 |
| Program `P3.*` | B7–B8 and executable WIR composition B9 |
| Program `P4.*` | day-to-day LSP/client closure B9; publication/native/public clients B10 |
| Program `P5.*` | B11 |
| Program `PF.*` | cumulative B1–B11; closure B11.8–B11.10 |
| Waystone `WIR.*`, `META.*` | B2 |
| Waystone `COND.*`, `TGT.*` | B3 |
| Waystone `RUN.*` | foundation B4, completed before lowering in B6; host-memory model B8N |
| Waystone `ATOM.*` | B4, stdlib consumption B8, AOT conformance B10 |
| Waystone `LOG.*` | B7 (Stages B7.15-B7.19) |
| Waystone `AOT.*` | B10 |
| Waystone `TOOL.*` | B2, semantic WIRS/CLI B4, polished/frozen B11.1 and release smoke B11.6 |
| Waystone `C99.*` | B11.1 |
| Waystone `REL.*` | B11.2, B11.6–B11.7 |
| Waystone `QUAL.*`, `WG*.*`, `WF.*` | B1–B4/B10 segment gates and B11.1–B11.9 |
| Compiler `SYN.*` | B5 |
| Compiler `SEM.*`, `INC.*` | B6 |
| Compiler `META-C.*` | B6, native companions/mismatch checks B9 |
| Compiler `WIR-C.*`, `EXEC.*` | B7, stdlib/test execution B8, composed WIR B9 |
| Compiler `LOGC.*` | B7 (Stages B7.20-B7.22) |
| Compiler `DBG.*` | B6 Waystone substrate, Camp projection/DAP B10 |
| Compiler `API.*`, `FFI.*` | foundations B5–B9, freeze/foreign clients B10 |
| Compiler `FRONT.*` | CLI foundations B7–B9, LSP B9, remaining clients B10 |
| Compiler `STDC.*` | source rewrite in the bootstrap's library before B8; beta compilation and qualification B8; WASI execution B10.13; AOT/interpreter parity B10 |
| Compiler `PKG.*` | B6, executable/package consumption B9, publication B10 |
| Compiler `ROB.*`, `COMPAT.*` | introduced in B2–B7, exercised B8–B9, hardened/frozen B10 |
| Compiler `ENG-C.*`, `CG*.*` | each applicable gate; final audit B11.8–B11.9 |
| Compiler `BOOT.*` | B11.3–B11.5 and B11.7–B11.10 |
| Compiler `CF.*` | cumulative B1–B11; closure B11.8–B11.10 |

## 3. Segment and stage checklist

### B1 — Beta repository and bootstrap control

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B1.1 | Initialize beta repository, safety boundaries, ignores, and root guidance | L | low |
| [x] | B1.2 | Install canonical criterion ledger and plan validation | M | medium |
| [x] | B1.3 | Rehearse history-preserving Waystone and Ext migration | H | high |
| [x] | B1.4 | Import Waystone history and establish independent product provenance | H | medium |
| [x] | B1.5 | Scaffold real project/module graph and dependency validation | M | low |
| [x] | B1.6 | Seed the closed beta stdlib and sponsored Ext world | H | medium |
| [x] | B1.7 | Pin and wrap the alpha bootstrap compiler as an external tool | L | low |
| [x] | B1.8 | Implement root build/test/validate/clean orchestration | H | medium |
| [x] | B1.9 | Establish macOS, Windows, and WSL/Linux test lanes | H | medium |
| [x] | B1.10 | Capture baseline, implement initial refactors, and close repository gate | M | high |

- [x] **B1 segment gate complete**

### B2 — WIR container and metadata-table foundation

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B2.1 | Freeze WIR versions, features, 32-bit IDs, and compatibility fixtures | H | high |
| [x] | B2.2 | Implement deterministic bounded/streaming WIR writer | H | high |
| [x] | B2.3 | Implement mapped and buffered immutable WIR reader | H | medium |
| [x] | B2.4 | Harden structural verifier and hostile-input limits | H | high |
| [x] | B2.5 | Implement standard metadata-set/schema/table encoding | VH | high |
| [x] | B2.6 | Implement typed references, indexes, and zero-copy table queries | H | high |
| [x] | B2.7 | Preserve unknown sets and support metadata-only WIR | M | low |
| [x] | B2.8 | Implement generic streaming JSON metadata export | M | low |
| [x] | B2.9 | Make WIRS lossless for WIR and metadata tables | H | medium |
| [x] | B2.10 | Ship initial Waystone CLI workflow and close three-platform format gate | H | medium |

- [x] **B2 segment gate complete**

### B3 — Predicates, target catalog, extensions, and materialization

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B3.1 | Specify and encode Boolean fact/predicate DAGs | H | high |
| [x] | B3.2 | Attach predicates to every conditional WIR entity category | VH | high |
| [x] | B3.3 | Implement target catalog builder, frozen catalog, and selected context | VH | high |
| [x] | B3.4 | Implement trusted extension ABI, loader, and process lifetime | H | medium |
| [x] | B3.5 | Implement deterministic aggregation/conflict rules within legacy memory | VH | high |
| [x] | B3.6 | Register built-in facts, targets, variants, and support statuses | H | medium |
| [x] | B3.7 | Implement type/call specs, conversions, and qualifier queries | VH | high |
| [x] | B3.8 | Implement selection, layout, reachability, and inactive import pruning | VH | high |
| [x] | B3.9 | Add materialization profiles, fragments, caches, and provenance | H | medium |
| [x] | B3.10 | Run target/extension matrix and close materialization gate | H | high |

- [x] **B3 segment gate complete**

### B4 — Persistent interpreter foundation and semantic WIRS

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B4.1 | Define persistent runtime ownership and instance lifetimes | H | medium |
| [x] | B4.2 | Implement verified loading, linking, and initialization | H | medium |
| [x] | B4.3 | Execute core opcodes with checked deterministic traps | VH | high |
| [x] | B4.4 | Implement target-driven FFI, imports, exports, and callbacks | VH | high |
| [x] | B4.5 | Implement baseline atomic WIR operations end to end | H | high |
| [x] | B4.6 | Define semantic MASM-inspired WIRS grammar, declarations, and types | H | high |
| [x] | B4.7 | Add WIRS data, storage, initialization, and string syntax | H | medium |
| [x] | B4.8 | Cover every released WIR opcode and descriptor in semantic WIRS | VH | high |
| [x] | B4.9 | Cover conditions, imports, debug records, and metadata in WIRS | VH | high |
| [x] | B4.10 | Prove canonical round trip and ship usable CLI/manual/examples | VH | high |

- [x] **B4 segment gate complete**

### B5 — Camp service core, syntax, build, and snapshots

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B5.1 | Establish Camp core module and natural ABI conventions | H | medium |
| [x] | B5.2 | Implement service/workspace/snapshot ownership and budgets | VH | high |
| [x] | B5.3 | Implement source providers, immutable text, and versioned edits | M | medium |
| [x] | B5.4 | Implement `.campbuild` and deterministic module graph | H | medium |
| [x] | B5.5 | Load target vocabulary and symbolic `-d`/`-c` formulas | VH | high |
| [x] | B5.6 | Implement full-fidelity lexer and incremental checkpoints | H | medium |
| [x] | B5.7 | Implement conditional source projection | H | high |
| [x] | B5.8 | Implement recovering full-fidelity parser and syntax trees | VH | high |
| [x] | B5.9 | Implement diagnostics, cancellation, and syntax API | M | low |
| [x] | B5.10 | Validate syntax/service API across Camp and generated C, then close gate | H | high |

- [x] **B5 segment gate complete**

### B6 — Semantics, incremental compilation, packages, and runtime readiness

The compiler observability/API composition is intentionally B6.10, before the
language-neutral Waystone runtime/debug sequence. B6.15 closes that runtime
sequence; B6.16 independently closes the semantic/incremental work.

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B6.1 | Build symbol, scope, and declaration indexes | H | medium |
| [x] | B6.2 | Bind types, aliases, layouts, and conditional members | VH | high |
| [x] | B6.3 | Bind signatures, overloads, conversions, and properties | VH | high |
| [x] | B6.4 | Bind bodies, flow/constants, and prove availability contracts | VH | high |
| [x] | B6.5 | Enforce checked errors and exported API language-shape rules | H | medium |
| [x] | B6.6 | Implement incremental dependencies, fingerprints, and invalidation | VH | high |
| [x] | B6.7 | Implement memory-tiered partitioned analysis and concurrency | VH | high |
| [x] | B6.8 | Define and emit complete `camp.api`/`camp.wir-map` metadata and docs | VH | high |
| [x] | B6.9 | Consume source/WIR packages, locks, projections, and conformance | VH | high |
| [x] | B6.10 | Expose semantic, metadata, conformance, cache-stat, and dependency-trace API/CLI surfaces | H | high |
| [x] | B6.11 | Implement Waystone cooperative cancellation and bounded resources | H | medium |
| [x] | B6.12 | Add Waystone breakpoints, stepping, pause requests, and stop leases | VH | high |
| [x] | B6.13 | Add physical stack/value/raw/checked-state inspection | H | high |
| [x] | B6.14 | Add compatible replacement and bounded observability | H | high |
| [x] | B6.15 | Run three-platform runtime/debug gate and close runtime-readiness review | VH | high |
| [x] | B6.16 | Run semantic/incremental/source-vs-metadata corpus and close midpoint gate | VH | high |

- [x] **B6 segment gate complete**

### B7 — Complete Camp lowering, interpreted execution, and portable WIR

Completed stages retain their historical estimate columns:

| Done | Stage | Work | Complexity | Reasoning |
|---|---|---|---|---|
| [x] | B7.1 | Correct visible declaration expansion, lookup, collisions, and API reconstruction | VH | high |
| [x] | B7.2 | Define lowering IR/provenance and execute the first scalar WIR slice | VH | high |
| [x] | B7.3 | Ship basic `campc build` and `campc run` over that vertical slice | H | medium |
| [x] | B7.4 | Complete core value, control, memory, access, and call lowering | VH | high |

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [x] | B7.5 | Lower aggregate/object storage, layouts, preparation, and lifecycle | 7 | 8 | 3 | 9 |
| [x] | B7.6 | Lower interfaces, dispatch, callable values, expansions, and runtime types | 7 | 9 | 3 | 9 |
| [x] | B7.7 | Emit conditional WIR and add conditional build arguments plus incomplete dependency/native CLI options | 8 | 9 | 4 | 10 |
| [x] | B7.8 | Lower ordinary externs and generic FFI; implement interpreted shared-library imports | 6 | 8 | 3 | 9 |
| [x] | B7.9 | Complete the working compile/materialize/build/run slice with real Hello World | 6 | 7 | 5 | 9 |
| [x] | B7.10 | Lower erased generics, capabilities, and representation-carrier bodies | 8 | 10 | 3 | 10 |
| [x] | B7.11 | Lower checked errors and all exceptional/control-transfer cleanup | 6 | 9 | 4 | 9 |
| [x] | B7.12 | Lower lambdas and closures | 6 | 8 | 2 | 8 |
| [x] | B7.13 | Lower synchronous iterators and generators | 7 | 9 | 3 | 9 |
| [x] | B7.14 | Lower async methods and `postpone` | 9 | 10 | 4 | 10 |
| [x] | B7.15 | Add the `LOG` opcode, `WirLogKind`, and verifier/WIRS for one scalar kind end to end | 4 | 8 | 3 | 10 |
| [x] | B7.16 | Extend `LOG` verifier/WIRS coverage to the remaining six kinds | 6 | 6 | 3 | 8 |
| [x] | B7.17 | Implement checked-memory `LOG` rendering, the host sink, and best-effort failure semantics | 6 | 10 | 4 | 10 |
| [x] | B7.18 | Complete `LOG` for the remaining kinds and thread the sink through every execution path | 6 | 9 | 5 | 9 |
| [x] | B7.19 | Wire `LOG` into the Waystone CLI, package, and AOT consumers | 5 | 6 | 5 | 7 |
| [x] | B7.20 | Recognize the Camp logging intrinsic family | 4 | 8 | 3 | 9 |
| [x] | B7.21 | Lower logging intrinsics to explicit WIR with no import/callsite artifacts | 4 | 8 | 3 | 9 |
| [x] | B7.22 | Expose `ExecutionLogSink` capture through `camp-service` and `campc` | 5 | 8 | 5 | 8 |
| [x] | B7.23 | Close the complete-language execution and portable-WIR gate | 3 | 8 | 9 | 10 |

- [x] **B7 segment gate complete**

### B8 — Camp testing and the shared standard library

The C-free standard-library rewrite is done in the bootstrap's repository
before B8 starts. B8 synchronizes that source and makes beta compile and test
it. WASI execution of the library is owned by B10.13.

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [x] | B8.1 | Adopt the prepared bootstrap release and re-baseline beta | 1 | 4 | 9 | 7 |
| [x] | B8.2 | Add standard-library synchronization and the beta build file | 3 | 4 | 6 | 8 |
| [x] | B8.3 | Recognize and lower the two reserved atomic intrinsic families | 4 | 8 | 3 | 9 |
| [x] | B8.4 | Compile the shared standard library to portable WIR | 5 | 8 | 7 | 9 |
| [x] | B8.5 | Bind native providers, reference `std` implicitly, and run the real console | 5 | 7 | 5 | 9 |
| [x] | B8.6 | Implement Camp test discovery and execution | 7 | 7 | 4 | 9 |
| [x] | B8.7 | Complete `campc test` parity, including factory tests | 7 | 7 | 5 | 8 |
| [x] | B8.8 | Pass the standard-library suite on the implementation host | 4 | 8 | 9 | 9 |
| [x] | B8.9 | Qualify the library and runner on Windows, Linux, and macOS | 2 | 7 | 10 | 9 |
| [x] | B8.11 | Close the segment gate and refactoring review | 2 | 7 | 9 | 10 |

Owner decision 2026-11-15: four library tests that need native execution were
deferred to B8N.9 (the B8 plan's "Deferred to B8N.9" list); B8N.9 completed
all four, so no library test is deferred at the B8 gate. Package WIR
for the library (formerly B8.8a) is B9.1a. Owner decision 2026-11-17:
the musl and WASI target levels (formerly B8.10) are B10.12.

- [x] **B8 segment gate complete**

### B8N — Waystone native execution

Inserted by owner decision on 2026-11-15. The interpreter uses host memory,
host addresses, generated native call stubs and trampolines, and one
interpreter lock for native threads.

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [x] | B8N.1 | Amend plan 2, the runtime docs, and the spec; inventory the runtime | 2 | 6 | 8 | 9 |
| [x] | B8N.2 | Back interpreter storage with host memory | 6 | 8 | 5 | 10 |
| [x] | B8N.3 | Access host memory directly | 4 | 6 | 4 | 9 |
| [x] | B8N.4 | Generate native call stubs for any supported signature | 6 | 9 | 5 | 9 |
| [x] | B8N.5 | Generate callback trampolines and unify function addresses | 5 | 9 | 5 | 9 |
| [x] | B8N.6 | Run native threads under one interpreter lock | 5 | 8 | 6 | 8 |
| [x] | B8N.7 | Inspect, evaluate, and log over host memory | 3 | 6 | 5 | 7 |
| [x] | B8N.8 | Interpret only the host target | 2 | 4 | 5 | 6 |
| [x] | B8N.8a | Allocate `new` and `delete` from the heap in lowering | 5 | 7 | 6 | 10 |
| [x] | B8N.8b | Emit string literals as static data | 3 | 5 | 7 | 8 |
| [x] | B8N.8c | Stop escaped values pointing into a frame | 5 | 9 | 5 | 10 |
| [x] | B8N.8d | Release frame storage on return | 2 | 5 | 7 | 9 |
| [x] | B8N.9 | Qualify on three hosts, close B8's deferred items and the gate | 2 | 7 | 10 | 9 |

- [x] **B8N segment gate complete**

### B9 — Composable WIR, packages, and LSP day-to-day readiness

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [ ] | B9.1 | Freeze executable WIR composition roles and identities | 3 | 8 | 7 | 10 |
| [ ] | B9.1a | Compile the shared standard library to package WIR (from B8.8a) | 8 | 9 | 5 | 9 |
| [ ] | B9.2 | Consume compiled WIR through direct project references | 7 | 9 | 4 | 10 |
| [ ] | B9.3 | Complete package-reference WIR selection and restore integration | 6 | 8 | 5 | 9 |
| [ ] | B9.4 | Implement multi-WIR interpreter materialization and dependency closure | 8 | 9 | 4 | 10 |
| [ ] | B9.5 | Complete build/run/test over mixed source/WIR dependency graphs | 5 | 7 | 5 | 8 |
| [ ] | B9.6 | Complete sponsored Ext projects as portable packages | 7 | 7 | 3 | 7 |
| [ ] | B9.7 | Inventory bootstrap LSP parity and close compiler-query gaps | 3 | 8 | 8 | 9 |
| [ ] | B9.8 | Implement LSP transport, lifecycle, synchronization, and diagnostics | 6 | 7 | 4 | 8 |
| [ ] | B9.9 | Implement LSP navigation and editing intelligence | 9 | 8 | 3 | 9 |
| [ ] | B9.10 | Harden LSP multi-root/package/stale/cancellation/resource behavior | 6 | 8 | 5 | 8 |
| [ ] | B9.11 | Close LSP parity and the day-to-day development gate | 3 | 7 | 9 | 10 |

- [ ] **B9 segment gate complete**

### B10 — Package publication, advanced execution, native artifacts, and public clients

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [ ] | B10.1 | Decide and freeze package publication scope and vocabulary | 2 | 8 | 9 | 9 |
| [ ] | B10.2 | Implement portable package packing, publishing, acquisition, and recovery | 8 | 8 | 5 | 9 |
| [ ] | B10.3 | Implement coverage and bounded execution tracing | 6 | 7 | 4 | 7 |
| [ ] | B10.4 | Implement Camp source debugging and typed inspection | 8 | 9 | 5 | 9 |
| [ ] | B10.5 | Implement read-only evaluation and compatible edit-run | 6 | 9 | 5 | 9 |
| [ ] | B10.6 | Implement the DAP adapter | 5 | 6 | 4 | 7 |
| [ ] | B10.7 | Freeze extension-owned AOT request/plan/result contracts | 4 | 10 | 8 | 10 |
| [ ] | B10.8 | Implement shared native lowering/legalization and interpreter conformance | 10 | 10 | 5 | 10 |
| [ ] | B10.9 | Implement COFF objects and Windows linking | 8 | 9 | 10 | 9 |
| [ ] | B10.10 | Implement ELF32/ELF64 objects and Linux linking | 8 | 9 | 9 | 9 |
| [ ] | B10.11 | Implement Mach-O x64/arm64 objects and macOS linking | 8 | 9 | 9 | 9 |
| [ ] | B10.12 | Prove the musl and WASI target levels | 3 | 7 | 9 | 8 |
| [ ] | B10.13 | Implement WASI artifact support | 6 | 8 | 7 | 8 |
| [ ] | B10.14 | Complete native multi-input closure, libraries, companions, and manifests | 8 | 9 | 6 | 9 |
| [ ] | B10.15 | Complete Camp native build/publication and no-C packaging | 8 | 9 | 7 | 10 |
| [ ] | B10.16 | Generate C declarations and qualify static Waystone embedding | 7 | 8 | 7 | 9 |
| [ ] | B10.17 | Complete the GC-friendly C# wrapper | 6 | 7 | 5 | 7 |
| [ ] | B10.18 | Complete the basic legacy IDE and legacy resource profiles | 7 | 8 | 9 | 8 |
| [ ] | B10.19 | Finish the production CLI and freeze the v1 compiler API/ABI | 6 | 9 | 8 | 10 |
| [ ] | B10.20 | Harden concurrency, cancellation, hostile input, and artifact atomicity | 7 | 9 | 10 | 10 |
| [ ] | B10.21 | Close the advanced-product matrix and refactoring gate | 3 | 8 | 10 | 10 |

- [ ] **B10 segment gate complete**

### B11 — Self-hosting, independent releases, and authority cutover

| Done | Stage | Work | Vol | Dif | Agent | Crit |
|---|---|---|---:|---:|---:|---:|
| [ ] | B11.1 | Polish WIRS and complete Waystone C99/product graduation beyond Camp | 8 | 8 | 9 | 8 |
| [ ] | B11.2 | Establish GitHub CI and independent release infrastructure | 6 | 7 | 9 | 9 |
| [ ] | B11.3 | Build beta compiler stage 1 with pinned alpha | 4 | 7 | 9 | 10 |
| [ ] | B11.4 | Produce self-hosted compiler stage 2 | 5 | 10 | 10 | 10 |
| [ ] | B11.5 | Produce stage 3 and prove convergence/reproducibility | 4 | 9 | 10 | 10 |
| [ ] | B11.6 | Package six Waystone archives and Camp deliverables/installers | 7 | 7 | 9 | 9 |
| [ ] | B11.7 | Qualify releases and rehearse trusted recovery | 3 | 8 | 10 | 10 |
| [ ] | B11.8 | Close every canonical criterion and protocol record | 2 | 8 | 10 | 10 |
| [ ] | B11.9 | Close architecture, resources, docs, and technical debt | 4 | 9 | 10 | 10 |
| [ ] | B11.10 | Approve authority flip and publish products independently | 2 | 8 | 10 | 10 |

- [ ] **B11 segment gate complete**

## 4. Program completion

- [ ] Every stage criterion in B1–B11 has a closure record and evidence.
- [ ] Every stage and segment gate above is checked in order.
- [ ] The canonical three-plan criterion report has no open or duplicate ID.
- [ ] Camp and Waystone independent release/recovery exercises have passed.
- [ ] The recorded authority-cutover approval is complete.
