# Camp Native Bridge

`camp-native` is the compiler-internal bridge from the frontend to Waystone's
ahead-of-time pipeline (`wstn-aot` and `wstn-toolchain`). The command line may
not reference Waystone modules directly, so `campc` reaches the portable C
delivery tree and the host C toolchain only through this module.

Its surface takes plain data: the `.wir` images of a build (the root first,
then the modules it references, each with its module name), directories and
text. It returns a status and a worded reason. No Waystone type crosses the
boundary.

- `campNativeWriteTree` generates the portable C delivery tree of a set of
  images into a directory, and returns the digest of the tree's manifest. The
  tree is written beside the directory and moved into place only when it is
  complete.
- `campNativeVerifyTree` checks that a directory still holds the tree a digest
  names, so a tree can be reused instead of generated again.

Direct static references: `camp-core`, `wstn-core`, `wstn-verify`,
`wstn-target`, `wstn-toolchain` and `wstn-aot`.
