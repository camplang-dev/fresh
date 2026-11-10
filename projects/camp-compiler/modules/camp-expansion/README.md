# Camp ABI expansion

This internal compiler module projects validated Camp source signatures into
compiler-owned ABI declarations and components. Its query API keeps source and
expanded views separate and retains origin chains for generated records.

`buildAbiExpansion` builds the immutable `AbiExpansion` after signature binding
and before executable bodies are bound. It returns three views: the authored
declarations, the expanded Camp declarations a program can address, and the
expanded ABI declarations with their flattened components (arrays, optionals,
callable carriers, erased `T` or `void<V>` results and compiler-supplied
parameters). Every generated record keeps an origin chain back to the authored
declaration and carries the source requirement it inherits.

## Source layout

- `camp_abi_expand.camp`, `camp_abi_expansion_model.camp` and
  `camp_abi_expansion_types.camp`: the entry point, the snapshot and the IDs.
- `camp_abi_components.camp`: flattened parameter and result components.
- `camp_expansion_seed.camp` and `camp_expansion_semantics.camp`: the seeds a
  declaration contributes and their binding into expanded declarations.
- `camp_expansion_lifecycle.camp`, `camp_expansion_interfaces.camp`,
  `camp_expansion_iterators.camp`, `camp_expansion_lambdas.camp`: generated
  helpers for create/init/destroy, defaulted interface methods, generator and
  async states, and lambda and `postpone` hidden callables.
- `camp_expansion_names.camp`: generated names and inherited requirements.

A generated async frame is implementation: only lowering reaches it, and it
never crosses a dependency boundary. A generator state is rebuilt from the
generator by every consumer.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-target`, and `camp-semantics`. Run its tests with
`campc test camp-expansion.campbuild`.
