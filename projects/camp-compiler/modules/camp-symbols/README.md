# Camp Symbol Index

`camp-symbols` builds the declaration-only, immutable symbol index used by later
semantic and metadata work. It depends only on `camp-core` and `camp-syntax`:
callers supply already-parsed syntax trees, which remain borrowed for the build
call, and the result retains compact copied declaration data rather than syntax
bodies.

The index sorts input documents by logical path before assigning owner-scoped
32-bit symbol IDs. It records namespaces, imports, aliases, type categories,
members, overloads, generic parameters, visibility, and source spans. Lookup
returns structured duplicate, inaccessible, ambiguous, missing, or alias-cycle
diagnostics without requiring a later body-analysis layer.

Each declaration records its availability, the conjunction of the `requires` regions around it. An input may carry its
module's written requirement (`SymbolIndexInput.moduleRequirement`); it joins every declaration of that document, as if
the file began with `requires (...);`, so a consumer sees the requirement a provider's declarations were built under. The availability a declaration records is canonical
(`ConditionalAvailabilityTable.canonicalize()`), so the requirement text of the Camp API view is the simplified one.

Run focused tests with the pinned compiler (`TESTING.md` section 7):

```sh
"$CAMP_BOOTSTRAP_TOOL" test camp-symbols.campbuild --target host
```

The 10,000-declaration indexing fixture is intentionally optional so routine
module tests remain quick. Run it in the same module project for index
scalability or performance work:

```sh
"$CAMP_BOOTSTRAP_TOOL" test camp-symbols.campbuild --target host --configure SYMBOL_INDEX_STRESS
```
