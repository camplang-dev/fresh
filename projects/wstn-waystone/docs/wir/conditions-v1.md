# WIR Conditional Entity Attachments v1

WIR condition attachments associate the predicate DAG defined in
[predicates-v1.md](predicates-v1.md) with language-neutral executable,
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
| 16 | 4 | zero, except for a module requirement (below), where it is the string ID of the entity's description |

One entity has at most one attachment. An entity with no record is
unconditional. Predicate ID zero is therefore not stored. IDs remain 32-bit on
all hosts.

The v1 domains are type/layout alternative, field/slot, constant, data, global,
initializer, function, block, edge, import, export, native symbol, constraint,
ABI bridge, metadata record, debug root, evaluation root, module requirement,
and calling-convention arm. `owner ID` is used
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
layouts. A future format may add a dense form only through a compatibility
decision.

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

## Entity identities and binding

The entity ID of each domain is the ID its own table gives the record: a type ID, a field ID, a
constant-expression ID (`constant`), a rodata ID (`data`), a global ID, a function ID, an import ID,
an export ID, a constraint ID. An `initializer` attachment names the constant-expression ID of one
typed initializer step. An inactive step does not write its destination and continues with the next
step; it does not require the value or function it would store. A global starts zero. Portable C guards the corresponding
static initializer entry, with a zero initializer when no step is active. Every one of those has
owner zero. Two domains name a place in code
rather than a table record, and their owner is the function ID:

| Domain | Entity ID |
|---|---|
| block | the function-relative pc of the block's first instruction, plus one |
| edge | the function-relative pc of the branch instruction, plus one |

A block runs from its first instruction through its first branch, jump, switch, trap or return,
and stops early before an instruction that a branch of the same function targets. An inactive
block contributes no target-instruction check (atomic availability, 64-bit arithmetic).

Binding evaluates every attachment once and records the inactive ones in the bound module
(`boundEntityActive`). An inactive type, field, constant or constraint is not bound: an inactive
field takes no space in its aggregate's layout, and an inactive constant is not evaluated, so an
evaluation error in it is not reported. A fact an attachment needs but the selected assignment
lacks is reported (`PREDICATE_UNKNOWN_FACT`) rather than read as false. The runtime does not
allocate an inactive global or rodata record.

## Calling-convention arms

Calling-convention arms use kind 19. The owner is the function TypeId and the
entity is the one-based arm ordinal. Only guarded arms carry an attachment.
An arm list selects the first true guard before ABI comparison. The final arm
is the fallback and has no attachment.

## Module requirements

A module requirement is a condition on the whole module rather than on one entity: the image may be bound
only where the predicate holds. The domain is `MODULE_REQUIREMENT` (kind 18, owner zero). Its entity IDs are
positions in the module's list, from one:

| Entity ID | Meaning |
|---|---|
| 1 | the module requirement as a whole |
| 2 and later | the contributions to it, in the producer's order |

A contribution is one condition of a use that the source language accepted without proof, so that the whole
requirement is the conjunction of the contributions and the producer's written conditions. A producer that
has no contributions writes entity 1 alone, and a module whose requirement is always true writes none.

The reserved word of a module requirement record holds the string ID of its description, or zero. The
description is text for a person: the requirement as written for entity 1, and for a contribution the source
position of the use that needs it followed by the condition. The binder reports it unchanged and reads
nothing else from it. No other domain has a description: the word stays zero.

Binding evaluates every module requirement record once, with the rest of the attachments. A record whose
predicate is false rejects the image: the bind error `MODULE_REQUIREMENT_UNSATISFIED` names the module and
the description of entity 1 and of each contribution that is false, so that a build that failed because of
one use names the use. A fact the selected assignment lacks is `PREDICATE_UNKNOWN_FACT`, as for any other
attachment. A module requirement is evaluated in execution and by both AOT backends, because they bind first.
Binding runs for every image of a program, so every module requirement of the image graph is checked. The
requirement is never selected away by another attachment: an image that fails it is not partly bound.

The diagnostic number is 89. Each report carries the entity in its location value (1 for the whole requirement, later
values for a contribution). `describeWirModuleRequirementFailure` (`wstn-bind`) writes `requires (REQUIREMENT)` and, when
contributions are false, `; false: ` and their descriptions from the image's string table; the embedder adds the module
name, which the image does not carry. `linkWirRuntimeModules` fails such a link with the status `REQUIREMENT_UNSATISFIED`
and that text in the link detail. An image bound with conditions not applied (an already-pruned one) is not checked.

## Bound-width integer arms

A `BOUND_ARM` type record (specification section 9.2.1) carries a type condition (kind 1, owner 0) holding its predicate. The binder takes the first arm of a `BOUND_INT` list whose condition is active, so the arms of one list are ordered alternatives and not exclusive predicates; the last arm has no attachment. The reference rule does not apply to the link from a head to its arms.

## Bound struct arms

A `BOUND_STRUCT_ARM` type record (specification section 9.2.2) carries a type condition (kind 1, owner 0) holding its predicate, and the binder takes the first arm of a `BOUND_STRUCT` list whose condition is active, as it does for a bound-width integer. The struct an arm names is bound whether or not its arm is active: only the head's choice depends on the condition.

The effective condition of an arm is its own condition together with the negation of the condition of every arm before it; the last arm has no condition of its own, so it requires every earlier condition to be false. With conditions `F` then `G`, the second arm requires `!F && G` and the last `!F && !G`. A block that reads, writes or addresses a field (`ADDR_FIELD`, `LOAD_FIELD`, `STORE_FIELD` and their wide forms) of one arm through a register typed by the bound struct or a pointer to it must hold only where the arm's effective condition holds: the verifier proves that the predicate attached to the block (none for a block without an attachment) implies each literal of the effective condition, treating the facts as independent. A block under `G` alone does not prove the second arm, because `F && G` also satisfies it and selects the first arm; the verifier reports `BOUND_ARM_UNPROVEN` for it. A proof over more than 12 distinct facts is reported as `PREDICATE_RESOURCE_LIMIT`. A register typed by the arm's own struct names an ordinary field and needs no proof.

## `BR.BOUND`

`BR.BOUND` (`ASBX`: `a` is zero and unused, `sbx` is the displacement of the taken target) is a
branch whose outcome is fixed by binding. It names its condition through the edge attached to it:
the branch is taken when the edge is active, including when the edge has no attachment (then it is
an unconditional jump), and falls through when the edge is inactive. The interpreter performs one
lookup in the bound module's inactive-entity table; an AOT backend removes the untaken path. The AOT backends (`compileWirToNativeC`, `compileWirToX64Assembly`) bind a portable image under the facts of their options (`selectedFacts`, with `applyConditions` set): an inactive block is not emitted, an active `BR.BOUND` is a jump and an inactive one is nothing. A bound struct or integer takes the layout of its first active arm in both paths.

## WIRS and compatibility

Lossless WIRS represents `PREDICATES` and `CONDITIONS` using ordinary canonical
section records, so unknown language schemas and all entity domains round-trip
without special source-language syntax. Readers unaware of either required
section/feature reject the image rather than silently selecting alternatives.

## Builder ownership and resource limits

`WirConditionBuilder` owns a growable attachment table. Pass the same `within Allocator*`
to `add` and `release`, and call `release` when finished, including after an allocation failure.
`write` returns separately owned encoded bytes; releasing the builder does not invalidate them.
Failed growth or output allocation returns `RESOURCE_LIMIT`; malformed or duplicate identities
remain separate errors. The record format stays 20 bytes per attachment.

Readers check the image's attachment count against the section byte length. There is no fixed
4,096-attachment limit. A caller may provide an explicit resource bound to
`validateWirConditionTable`; its default accepts the count represented by the bytes.
`createWirEntitySelector` allocates its ordering index for that count through the caller's allocator.
Release that index with `WirEntitySelector.release` in the same allocation context. The image and
fact assignments remain borrowed; copying a selector does not transfer ownership of its index.
