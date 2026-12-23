# camp-core

This module owns the compiler's core vocabulary: 32-bit owner-scoped IDs, UTF-8
source spans and locations, common operation/diagnostic/profile enums, and the
explicit [CampAllocator] standard-library re-export reserved for future
exported compiler APIs.

The declarations are deliberately transparent where callers need their values:
IDs are `uint` newtypes and source descriptors use normal structs with no
pointer-width-dependent fields. The generated external view emits
[CampAllocator] when a later exported signature uses it. Service/workspace
ownership, source storage, and syntax data live in `camp-lib`,
`camp-workspace` and `camp-syntax`.

Run the focused module tests with the pinned compiler (`TESTING.md` section 7):

```sh
"$CAMP_BOOTSTRAP_TOOL" test camp-core.campbuild --target host
```

The module deliberately does not freeze a native ABI during bootstrap. Its
maintained coverage is the Camp `@test` suite; native compatibility testing is
introduced only when a supported public ABI is deliberately versioned.
