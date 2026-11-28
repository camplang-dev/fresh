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

## The v1 contract model (B10P.1)

`journals/PACKAGE_CONTRACT_DESIGN.md` fixes the package contract. This module holds the part of it that needs no file or
network: the strict `versions.ini` catalog reader and version selection (highest unyanked match, yanked versions only for
an exact locked restore), name, identity, version and hash validation, replay and changed-hash detection by catalog serial,
the restore plan (cache, download, offline, withdrawn or changed archives), the independent Camp, API-schema and WIR-format
contract check, the credential rule (a source's token variable `CAMP_SOURCE_TOKEN_<NAME>`, HTTP 401 and 403 as a missing
credential, acceptable source locations), the authoring `package.ini` check that refuses any key outside its set, and the
package command words. Each is a pure function over values the caller already read; B10P.2 and B10P.3 call them from
`restore` and `package`, so the commands and the tests share one rule.
