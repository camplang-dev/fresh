# Target specifications, conversions, and FFI plans

Type specifications, call specifications, qualifiers, and conversions belong to
the extension that declares them. A source compiler enumerates spellings from a
frozen `TargetCatalog`; it asks a selected `TargetContext` for concrete behavior
and does not reproduce a target rule table.

## Declaration and selection model

Each type or call specification has a declaration record containing its atom,
compatibility key, prerequisite fact, and use-shape flags. A known spelling can
therefore be inapplicable on a selected target without becoming unknown.
Behavior records carry an extension-owned plan key and a selector fact. A
specific matching record wins over a record marked `TARGET_BEHAVIOR_FALLBACK`.

Conversion availability is separate from selected representation. Its record
names source and destination specs, value-or-pointer operand shape,
prerequisite fact, and classification. A conversion-behavior record supplies
its runtime plan and whether it is a no-op. A query whose operand shape differs
from the declaration is malformed rather than silently reclassified.
This separation lets `_near` to `_far` require only `OS_WINDOWS` while selecting
a distinct Windows X16 plan and a representation-preserving x86/x64 plan.

Qualifier records independently require or forbid const and volatile pointer
qualification. Queries report exact statuses for unknown, inapplicable,
malformed, const-required, volatile-required, const-forbidden, and
volatile-forbidden uses.

## Built-in Windows specifications

The built-in extension declares `_near`, `_far`, and `_huge`, plus `_cdecl`,
`_stdcall`, and `_pascal`. Every declaration has `OS_WINDOWS` as its sole
availability prerequisite.

- The pointer specs have distinct representation keys on Windows X16.
- The same specs and all their conversion plans are no-ops on Windows x86/x64.
- `_near` to `_far` and `_far` to `_huge` are implicit.
- `_far` to `_near` and `_huge` to `_near` are unsafe.
- `_huge` to `_far` is explicit and `_near` to `_huge` is forbidden.
- Call plans report calling convention, stack cleanup, argument order, symbol
  decoration, and an opaque runtime invocation key.

These classifications are target data rather than Camp language rules. An
extension may declare different specs and classifications using the same record
model.

## Runtime hooks

`TargetContext.runtimeConversion` and `TargetContext.invokeFfi` route an
applicable rule to the provider identity retained in that rule. Requests contain
only native pointers, byte counts, a function address for FFI, and the selected
plan key. Results contain byte counts and extension-defined status detail.
Neither interface exposes a Camp type, symbol, overload, or syntax concept.

Forbidden or inapplicable rules never reach a callback. Missing hooks and
unimplemented backends return structured operation statuses instead of throwing.
