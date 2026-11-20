# wstn-materialize

`wstn-materialize` evaluates portable WIR conditions against an immutable
`wstn-target` context, freezes reachability roots, prunes inactive graph
records, and records deterministic binding manifests. It depends on
`wstn-core`, `wstn-read`, `wstn-write`, `wstn-verify`, and `wstn-target`; its tests also use
`wstn-emit`.

`materializeWirImage` needs only the image: `deriveWirMaterializationGraph` reads the fact names
from the image's `MATERIALIZATION` section (a portable image's section holds one length-prefixed
fact name per fact, in fact-ID order from one; a host image's holds provenance), takes one node per
function (an exported function, or one a global initializer takes the address of, is a root) and
one dependency for each direct call or address-of in a function and block the selected facts leave
active. `materializeWirModule` still accepts a graph the caller built.

Portable package preservation and nonportable host materialization are separate
artifact roles. A package retains every conditional metadata declaration;
debug, release, and AOT profiles materialize only the selected target graph.

## Versioned profiles

| Profile | Inactive code | Metadata | Debug mappings | Optimization | Output |
|---|---|---|---|---|---|
| `DEBUG_INTERPRETATION_V1` | omitted | selected | retained | light | interpreter |
| `RELEASE_INTERPRETATION_V1` | omitted | selected | omitted | light | interpreter |
| `AOT_PUBLICATION_V1` | omitted | selected | omitted | light | AOT input |

`queryWirMaterializationPolicy` exposes the same policy to tools. A nonzero
`requestedFunction` produces a function fragment containing that function and
its transitive dependencies, without forcing unrelated bodies into memory.

Serialized host images carry the source WIR identity, complete selected
catalog/target/configuration identity, profile, fragment root, and exact cache
key in the required `MATERIALIZATION` section. The header marks these images as
nonportable, so `isPortableWirPackage` rejects them as package dependencies.
Cache identity covers the verified source image, aggregate catalog and retained
extension identities, target and variants, artifact role, profile, and fragment.
