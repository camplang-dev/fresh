# Milestones

| Milestone | Revision | Lasting outcome | Qualification |
|---|---|---|---|
| B1 gate | `7f327ff` | Independent beta repository, imported product history, closed bootstrap world, and root orchestration | macOS, Windows, Linux |
| B5.1 | `d6f17ea` | Camp core IDs, spans, statuses, profiles, and API conventions | Camp module tests; provisional ABI checks retired in `ac048da` |
| B5.2 | `490fee4` | Bounded service, workspace, and immutable snapshot ownership | Camp module tests |
| B5.3 | `0930636` | Normalized source providers, immutable text, streaming extraction, and ordered edits | Camp module tests |
| B5.4 | `bb5eb5b` | Shared argument parsing and deterministic closed `.campbuild` module graphs | Camp module tests |
| B5.6 | `a9241f6` | Full-fidelity lexical records, source trivia, and reusable re-lexing checkpoints | Intel Mac: 512 KiB corpus in 5.43 s, 85.3 MB max RSS; tracked lexer tables below 32 MiB |
| B5 gate | `a52d39a` | Public syntax/service API, closed `.campbuild` loading, conditional projection, and thin `campc parse` client | macOS, Windows, Linux; generated-C caller; 8-document project in 0.28 s and 4.8 MB max RSS on Intel Mac |
| B6.2 | `aa82be1` | Source-bound Camp type identity, aliases, target layouts, conditional members, storage/copy rules, and source-located diagnostics | 6 focused Camp `@test`s on macOS; target behavior previously qualified on macOS, Windows, and Linux |
| B6.3 | `b003449` | Callable signatures, selector overloads, generic inference, conversions, property validation, and source-linked ABI expansion | `campc test` for target (2/2), semantics (10/10), and expansion (1/1) on macOS, Windows, and Linux with bootstrap `f187d15` |
| B6.4 | `f6609ab` | Demand-bound bodies, flow/lifetime diagnostics, target-materialized inline constants, and symbolic availability proof | Intel macOS: `campc test` syntax 28/28 and semantics 22/22; exact-span negative fixtures and all committed target contexts passed |
| B6.5 | `c457ef5` | Checked errors, callable error-contract preservation, API-shape diagnostics, and no-throw invalid-program service behavior | Intel macOS: `campc test camp-semantics.campbuild` 25/25 and `campc test camp-service.campbuild` 16/16; stable checked-error/API diagnostics and consumer invalid-source status path covered |
| B6.6 | `7a589e8` | Pre-computation query probes, separate input/result fingerprints, real semantic reuse, exact invalidation traces, and validated disposable cache records | Intel macOS: `campc test camp-workspace.campbuild` 15/15 and `campc test camp-service.campbuild` 16/16; 64 real-source and 96 graph-model deterministic edits matched clean analysis after every edit |
| B6.7 | `f74d721` | Memory-tiered semantic partition caches, deterministic bounded scheduling, reconstructible eviction, cancellation, and partition-local diagnostics | Intel macOS: workspace 18/18 and service 16/16; 128 MiB compilation-only policy peaked at 42.5 MiB RSS in 0.29 s; one/four-worker results matched and ThreadSanitizer reported no race |
| B6.8 | `d599ec9` | Versioned Camp-owned `camp.api` semantic metadata and separate `camp.wir-map` WIR associations, emitted as complete metadata-only or executable WIR | Intel macOS: camp-metadata 7/7 twice, camp-semantics 25/25, and wstn-metadata 14/14; target condition, source snapshot, mapped lookup, corruption, and generated-helper exclusion coverage |
| B6.9 | `0c55d0e` | Read-only direct source/WIR dependency resolution, portable locks and compatibility checks, lazy public import, stable-key API conformance, and requested JSON projections | Intel macOS: camp-build 11/11, wstn-metadata 14/14, camp-metadata 13/13, camp-packages 2/2, camp-workspace 19/19, and camp-service 16/16; 75/75 affected tests passed |
| B6.10 | `822a2db` | Snapshot-bound semantic analysis, metadata buffer projection, source/WIR API comparison, bounded cache totals, and streamed dependency traces through the compiler service and thin CLI | Intel macOS: `campc test` camp-service 17/17, camp-cli 13/13, camp-metadata 13/13, and camp-symbols 6/6 with bootstrap `be1a79d`; focused API/CLI parity covers summaries, diagnostics, WIR, bounded JSON, conformance, cache, and trace |
| B6 gate | `2248693` | Complete target-aware semantic, incremental, metadata/package, runtime/debug, and compiler-service midpoint | Compiler modules: macOS/Linux 144/144, Windows 142/142 (two POSIX-only); 1,472 target-aware clean/incremental edits; alpha corpus two equal and one reviewed checked-error difference; 3.10 s/35.0 MB cache-profile baseline |

Canonical plan checkboxes and commits carrying `Beta-Stage` trailers remain the
authoritative stage-completion record.
