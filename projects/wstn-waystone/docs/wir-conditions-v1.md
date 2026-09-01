# WIR Conditional Entity Attachments v1

WIR condition attachments associate the predicate DAG defined in
[wir-predicates-v1.md](wir-predicates-v1.md) with language-neutral executable,
metadata, layout, binding, reachability, and debug entities. They preserve every
alternative in portable WIR; they do not select a producer-host target.

## Sparse association encoding

Section kind 29 `CONDITIONS` contains 20-byte, four-byte-aligned records. The
section requires feature 5 `CONDITIONS`. Each record is:

| Offset | Width | Meaning |
|---:|---:|---|
| 0 | 2 | condition entity kind |
| 2 | 2 | flags, zero in v1 |
| 4 | 4 | owner ID, or zero for a global identity domain |
| 8 | 4 | nonzero entity/local ID |
| 12 | 4 | nonzero predicate ID |
| 16 | 4 | reserved zero |

One entity has at most one attachment. An entity with no record is
unconditional. Predicate ID zero is therefore not stored. IDs remain 32-bit on
all hosts.

The v1 domains are type/layout alternative, field/slot, constant, data, global,
initializer, function, block, edge, import, export, native symbol, constraint,
ABI bridge, metadata record, debug root, and evaluation root. `owner ID` is used
for identities local to another record: for example, a block or edge is owned by
a function and a metadata record is owned by its table. Globally identified
records use owner zero.

The association section is authoritative rather than a condition field added to
every entity record. Measured v1 fixtures produce:

| Fixture | Total entities | Conditioned | Direct 4-byte fields | Sparse 20-byte records |
|---|---:|---:|---:|---:|
| small library | 1,024 | 64 | 4,096 | 1,280 |
| medium module | 12,288 | 1,024 | 49,152 | 20,480 |
| stress module | 65,536 | 4,096 | 262,144 | 81,920 |

The break-even point is 20 percent conditioned entities. Portable libraries are
expected to remain below it, and the sparse form avoids widening old record
layouts. The committed size fixture makes these assumptions explicit; a future
format may add a dense form only through a compatibility decision.

## Validation and selection

Portable structural verification validates both sections, every predicate ID,
entity-domain spelling, reserved field, count/size relation, and duplicate
identity. It retains metadata attachments independently of executable
reachability. A metadata-only consumer can therefore recover the exact source
predicate without loading or selecting executable records.

Target selection evaluates the shared pool once. An inactive entity contributes
no binding, layout, import, reachability, debug, or evaluation obligation.
Inactive unresolved imports are ignored. The same record is diagnosed when its
predicate selects it. Unknown facts are not treated as false.

For a reference from entity `S` to entity `T`, selection requires either `S` to
be inactive or `T` to be active. The reference validator returns the source and
target entity IDs with an inactive-target result. Unknown facts, malformed
condition data, and resource exhaustion are separate results. Source languages
may impose stronger declaration rules without changing this WIR rule.

## WIRS and compatibility

Lossless WIRS represents `PREDICATES` and `CONDITIONS` using ordinary canonical
section records, so unknown language schemas and all entity domains round-trip
without special source-language syntax. Readers unaware of either required
section/feature reject the image rather than silently selecting alternatives.
