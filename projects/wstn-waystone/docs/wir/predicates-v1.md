# WIR Boolean Predicates v1

WIR predicates preserve target-independent conditional declarations until a
frozen Waystone target context supplies fact values. Predicate semantics are
language neutral. Camp and executable WIR records use the same predicate IDs;
Waystone does not assign source-language meaning to a predicate attachment.

## Source grammar and precedence

The normative textual grammar is:

```text
predicate := or-expression
or-expression := and-expression ( "||" and-expression )*
and-expression := unary-expression ( "&&" unary-expression )*
unary-expression := "!" unary-expression | primary
primary := "true" | "false" | FACT | "(" predicate ")"
FACT := a nonempty target-catalog atom
```

`!` binds most tightly, followed by `&&`, then `||`. Binary operators associate
left-to-right in source. Grouping overrides precedence. Producers resolve each
fact atom to a nonzero 32-bit `WirFactId` before emitting a `FACT` node.

## Binary representation

Section kind 28 `PREDICATES` contains 12-byte, four-byte-aligned records. IDs are
one-based 32-bit indexes; predicate ID zero is the implicit constant `true` used
for entities without an explicit condition.

| Offset | Width | Meaning |
|---:|---:|---|
| 0 | 1 | opcode |
| 1 | 3 | reserved zero |
| 4 | 4 | first operand or fact ID |
| 8 | 4 | second operand |

Opcodes are 1 `TRUE`, 2 `FALSE`, 3 `FACT`, 4 `NOT`, 5 `AND`, and 6 `OR`.
Constants have zero operands. `FACT` has a nonzero fact ID. Its second operand is
zero for a fact that the selection supplies, or the ID of the predicate that
defines the fact in this image (format 0.14). `NOT` has one nonzero predicate operand and zero second operand. Binary
nodes have two nonzero predicate operands. Every predicate operand must be less
than the current node ID, making the graph topologically ordered and acyclic.
Binary operands appear in ascending ID order.

The v1 canonical builder interns identical records, orders commutative operands,
and applies constant identity/annihilator rules, idempotence, and double
negation. General Boolean minimization is not part of canonicalization. A
producer emits only its canonical builder result; padding and reserved bytes are
zero.

## Defined facts

A `FACT` node with a nonzero second operand is a fact that the image defines,
for example a source language's build option whose value follows from target
facts. The node holds where its definition holds. A consumer takes the
definition and ignores any assignment for the fact ID, so no consumer can read
such a fact as false for want of a value. The definition is an earlier node, and
a proof follows it instead of counting the fact. The node still names the fact,
so a tool can tell which fact the producer asked about.

## Evaluation

Facts evaluate to true, false, or unknown. Malformed input and resource
exhaustion are separate outcomes and never become Boolean values.

| `!` | result |
|---|---|
| true | false |
| false | true |
| unknown | unknown |

| `&&` | false | true | unknown |
|---|---|---|---|
| false | false | false | false |
| true | false | true | unknown |
| unknown | false | unknown | unknown |

| `||` | false | true | unknown |
|---|---|---|---|
| false | false | true | unknown |
| true | true | true | true |
| unknown | unknown | true | unknown |

These tables specify short-circuit results even though the fixed record pool is
evaluated iteratively. For example, `true || UNKNOWN` is true and
`false && UNKNOWN` is false.

Validation rejects invalid opcodes, nonzero reserved bytes, invalid operand
shapes, forward/self references, unsorted binary operands, count/byte-size
mismatch, and a node count above the configured limit. The implementation hard
limit is 4,096 nodes per evaluation in v1. The count is checked before scratch
storage is touched, so a declared 10,000-node pool fails with a resource-limit
result without recursion or input-proportional allocation.

## Compatibility

Images using predicates declare feature 4 `PREDICATES`. Readers that do not
recognize this required section or feature reject the image. The outer WIR
format remains version 0.1; predicate IDs, fact IDs, record operands, counts,
and attachments remain 32-bit on every host memory model.
