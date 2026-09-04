# Baseline atomic operations

Waystone v1 exposes `ATOMIC.XCHG` and `ATOMIC.CMPXCHG` as portable WIR
instructions. Both operate on naturally aligned `nint`, `nuint`, or ordinary
pointer storage, return the old value, and provide sequentially consistent
ordering.

The binary forms are ABC instructions:

```text
ATOMIC.XCHG    result, address, value
ATOMIC.CMPXCHG expected_and_result, address, value
```

The compare-exchange form reads the expected value from its first register and
then replaces that register with the old destination value. A producer that
needs distinct expected and result registers emits a preceding `MOV`.

Verification requires matching value types and an ordinary data pointer to the
same value type. Target binding additionally requires natural size and
alignment and the target's `HAS_ATOMIC` capability. Binding validates the
selected active function set, or every remaining function in an already-pruned
image, so an unavailable atomic operation is legal only outside the selected
executable graph.

The interpreter checks dynamic alignment and serializes updates internally.
This supports a target's 32- or 64-bit natural width independently of the
compiler host's pointer width. The lock is an interpreter implementation detail;
there is no helper function or import identity in portable WIR.

Targets without `HAS_INT64` still bind 64-bit storage. Loads, stores, moves, and
equality comparisons preserve the complete value as opaque bits. Integer
arithmetic on that execution class is rejected unless the target separately
provides 64-bit arithmetic.
