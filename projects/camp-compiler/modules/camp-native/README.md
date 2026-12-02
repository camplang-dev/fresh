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
- `campNativeBuildTree` compiles and links the executable of a tree for a catalog target (the host's by default) with
  that target's C toolchain. Each provider directory of the tree becomes a static library and the entry sources link
  them. The tree is only read; objects, logs and libraries go to a work directory, and a failed build leaves no file at the
  output path. A missing toolchain, a target that cannot take the program and a failing tool are separate statuses.
- `campNativeRunProgram` runs a built program with this process's streams and returns its exit code.

Direct static references: `camp-core`, `wstn-core`, `wstn-verify`,
`wstn-target`, `wstn-toolchain` and `wstn-aot`.
