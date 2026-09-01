# Planning Authority

The current architecture authority for beta implementation is limited to these
three documents in the parent planning directory:

1. `1-self-hosting-program-plan.md`
2. `2-waystone-product-plan.md`
3. `3-camp-compiler-architecture-plan.md`

The current execution authority is `B0-self-hosting-implementation-index.md`
and `B1-beta-repository-and-bootstrap.md` through
`B11-self-hosting-release-and-cutover.md` in that same directory.

Older proposals, alpha plans, Waystone segment plans, and superseded assessment
documents are historical context only. They must not override the files above.

`tools/validate-plan.sh` records SHA-256 identities for the authoritative files,
regenerates the criterion inventory, and validates the criterion and decision
ledgers. A plan change is incomplete until its inventory/ledger update passes
that validation.
