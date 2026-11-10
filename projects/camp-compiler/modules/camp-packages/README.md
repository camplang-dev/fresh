# Camp Packages

`camp-packages` resolves immutable source-project and WIR dependency inputs.
Ordinary resolution is read-only: it verifies the portable lock, WIR SHA-256,
language/runtime compatibility, and complete Camp metadata before exposing any
declaration. Public metadata is imported lazily by stable declaration key.
Generated declarations are imported only when their serialized expansion
contract permits Camp lookup. Configuration-aware source-name and flattened
callable-identity queries reconstruct the same public expanded declaration
surface from `camp.api`, including inactive, inaccessible, ABI-only, and
ambiguous-name outcomes. Package views retain origin, addressability,
collision-domain, and recipe facts for dependency diagnostics and binding.

Receiver and owner-qualified static extensions are queried by their serialized
target type and member name rather than as unqualified declarations. This
preserves extension visibility, availability, and ambiguity outcomes while
keeping ordinary source-name lookup free of extension-only members.

Discovery, acquisition, restore, and lock mutation remain explicit host actions;
this module does not perform them as a side effect of build or editor queries.

Direct static references: `camp-core`, `camp-build`, `camp-syntax`,
`camp-symbols`, `camp-target`, `camp-semantics`, `camp-expansion`,
`camp-metadata`, and `wstn-core`. Source and package inputs are normalized to the same public
declaration and diagnostic projection before a consumer can query them.
