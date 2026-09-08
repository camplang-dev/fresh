# Camp Target Façade

`camp-target` is the compiler's narrow read-only boundary to Waystone target
catalogs. It builds a catalog from Waystone built-ins and explicitly supplied
extension paths, then exposes bounded descriptors and selected target contexts
without copying Waystone behavior or backend tables.

The module owns no target definitions, layout rules, ABI rules, or extension
loading policy. Those remain in `wstn-target`. Compiler frontend modules consume
the copied target descriptors through this façade. When a compiler-owned bridge
needs the selected Waystone context, `borrowResolvedTargetWaystoneContext`
returns a non-owning opaque `nuint` that is valid only while the resolved target
remains live.

`beginTargetCatalogFixtureForTest` is a portable compiler-internal test seam.
It is production-compiled because a static dependent test module cannot import
an API guarded by `requires (TEST_MODULE)`; it registers no host image or
platform-specific behavior.

Run its focused Camp tests with the pinned bootstrap tool:

```sh
"$CAMP_BOOTSTRAP_TOOL" test camp-target.campbuild
```
