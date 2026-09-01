# wstn-target

`wstn-target` owns Waystone's target-catalog lifecycle. It depends only on
`wstn-core` and provides the mutable builder, immutable catalog snapshots, and
selected immutable contexts used by later binding, runtime, and AOT modules.

The builder starts with the statically linked built-in extension identity. B3.3
adds generic fact/target registration and immutable ownership; later B3 stages
add the extension ABI, deterministic aggregation, built-in target matrix, spec
queries, and materialization.

See `../../docs/target-catalog-lifecycle.md` for ownership and thread-safety
rules. Generated tests and binaries remain in the ignored `bin/` directory.
