# B6 semantic readiness

This is the compact maintainer record for the B6 semantic/incremental gate; it
is not a replacement for executable tests or the canonical stage plan.

## Gate debt

No unresolved B6 gate blocker is recorded. Snapshot ownership, probe-before-
compute reuse, target partitioning, eviction/reconstruction, cancellation,
concurrent reads, source/package projections, and bounded diagnostics/traces
are covered by the owning Camp `@test` suites. B7 owns lowering and broad WIR
production; it must not infer additional runtime/lowering guarantees from B6
metadata-only artifacts.

## Baseline

On Intel macOS at beta `3707818` with bootstrap
`d67399ec95a07501e76259b05fd73994ba271e9a`, the B6 cache-profile workload
completed successfully in 3.10 s with 35.0 MB maximum RSS. The maintained
`incrementalAnalysisCacheProfilesBoundAndReconstructSemanticPartitions` test
drives 64 independently reconstructible semantic partitions (five bodies each)
under the configured default policies: compilation-only/BATCH has a 256 MiB
budget, retains one partition, and evicts 63; basic-IDE has a 512 MiB budget,
retains eight and evicts 56. Its latest default-policy run completed in 152.966
ms, kept both caches below their charged-byte budgets, and trimmed BATCH to zero
live cache bytes. Allocation tracking recorded 9,445 allocations and frees,
2,428,444,254 bytes of cumulative allocation traffic, and zero live
allocations. Re-measure when a semantic cache representation, profile policy,
or retained-result ownership changes. `/usr/bin/time -l` is used only for the
OS-owned RSS measurement; the behavioral workload remains the maintained Camp
`@test`.
