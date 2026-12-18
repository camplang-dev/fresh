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
  complete. A library's one canonical `NAME.h` is at the C-tree root. It is generated from the original portable
  closure and every source-eligible target, so its bytes depend on source and flags rather than target, mode or profile.
  Define `NAME_STATIC` for a static C consumer; Windows imports are the default. Uppercase the name, replace non-ASCII
  letters/digits with `_`, prefix `_` for a leading digit, then append `_STATIC`. The header and build instructions
  name the exact flag. Verified static providers automatically define it in the implementation tree.
  This canonical header placement and `<NAME>_STATIC` convention are temporary until after the B10N gate.
- `campNativeVerifyTree` checks that a directory still holds the tree a digest
  names. Its default checks file contents; `verifyContents = false` checks the
  manifest and required file presence. The CLI uses that mode unless `--verify`
  was requested, and writes the completion stamp only after generation finishes.
- `campNativeReadLibraryConfiguration` reconstructs an artifact-only image's
  fixed symbolic project formulas in an owned configuration. It preserves the
  declaring/configuring provenance used for artifact names, accepts target atom
  names without settling their values, and takes no consumer overrides. Formula
  storage is measured from the metadata and uses the existing configuration limits.
- `campNativeSelectConfigurationValues` fills imported atom values from a named
  target for native artifact placement, without running a toolchain or changing
  the recorded symbolic configuration.
- `campNativeStreamLibraryDependencies` reads selected WIR-module imports from
  code and its target/project facts, without repeating content verification. It omits native C imports and
  retains module names, logical link names and imported interface identities,
  including repeated imports for the caller to deduplicate. This code closure
  comes from WIR imports rather than an optional Camp API dependency table.
- `campNativeCheckLibrary` checks publication bytes against the current source closure and exact target,
  project flags, artifact kind and toolchain identity before linking. It independently selects the complete Camp
  interface, checks each export's stable producer declaration and canonical signature, and compares the actual
  C symbol from the generator's naming pass. It writes no files and starts no toolchain process.
- `campNativeDescribeLibrary` generates matching companion and manifest sidecars from that current source and
  the actual built files. It uses the same identity checks before returning the owned sidecars; the publisher
  commits the manifest after its files and companion. It does not invoke the toolchain or publish files itself.
  Codeless producers keep their requested static/shared artifact and publish zero export rows. Windows requires
  an import library only when ABI exports need it; zero-export libraries retain every other identity check.
  The current companion and manifest arrangement is temporary until after the B10N gate.
- `campNativeOpenLibrary` performs the current-source compatibility check and owns the companion and actual
  C export associations. A `CampNativeImage` can select this descriptor instead of portable definitions during
  generation and linking. Its link input comes from the manifest's role, including no import input for an empty
  Windows DLL; its publication fingerprint joins the consumer tree's cache key. Keep the descriptor alive through
  both calls. Public bridge types contain no Waystone descriptors.
- `campNativeDescribeLibraryInputs` and `campNativeCheckLibraryInputs` encode and check the independent producer
  input record, including the relative canonical-header path. A valid changed input key requests a rebuild. With
  the same key, manifest/path changes are refused; header contents are checked when verification is requested.
  The canonical record has its own checksum; its size is
  measured for the actual path. The publication layer writes it before committing the manifest.
- `campNativeReuseLibrary` reads a publication before any C-tree generation can replace it. No publication or a
  valid changed input key requests a build; unchanged inputs require the record, header, manifest, companion and
  every named native file to exist. Set `CampNativeLibraryCheckRequest.verify` to check content hashes and WIR;
  ordinary use trusts the producer's stored identities. A missing input record requests a build.
  Native manifest v3 stores the WIR header identities for source and companion. Compiler-owned derived v2
  publications can request regeneration with `rebuildObsoletePublication`; external v2 publications are refused.
  With a record present, missing outputs and explicitly checked damaged outputs are refused with the publication path
  and an explicit producer-build recovery instruction. A successful reuse returns an owned provider.
  Publications made with a known compiler identity also record the stored WIR identity and module name of every
  source dependency. An exact compiler/image match skips previously checked export signatures; target, settled
  configuration, toolchain, manifest and required file presence remain checked. Legacy records,
  unknown compiler identities and changed images take the complete source/export check. The optional rows extend
  the Camp-owned input record.
- `campNativeRecheckLibrary` checks a held publication before a link or archive child. Its exact manifest fingerprint
  and matching compiler/image proof retain the provider and naming plan. An invocation cache retains immutable
  publication bytes and successful content checks, so another consumer does not repeat them. Required file presence,
  target and configuration checks remain. Missing publications are refused during a consumer's link.
- `campNativeSelectLibraryEnvironment` evaluates the producer's resolved flag graph against the selected catalog
  target and captures the discovered C compiler's version and debug/release profile. It owns the enabled project
  atom names; target facts stay inside the bridge. Its compiler version query compiles no source and runs no program.
  An optional `CampNativeToolchainCache` owns selections for one invocation with immutable host environment inputs,
  separately from each project's flag graph. Exact targets and debug/release profiles have distinct entries. Keep the
  cache alive through its environments and builds; create a new one after changing environment inputs. A selected
  environment can be passed to `campNativeBuildTree`, so compilation and publication use the same tools and captured
  child environment. No selection is persisted, and standalone callers retain independent discovery by default.
- `campNativePublishLibrary` stages the native files, input record and generated sidecars beside their destinations,
  retains replaced files for rollback, and commits the manifest last. I/O failure or a cancellation poll restores
  prior outputs. The manifest binds the existing C-tree header by relative path and digest; no copy is published
  in a binary directory. A recovery path is reported if restoration or post-commit backup cleanup cannot finish.
  A non-cache publication also removes an older input record transactionally, restoring it on cancellation.
- `campNativeBuildTree` compiles and links the executable of a tree for a catalog target (the host's by default) with
  that target's C toolchain. Each provider directory of the tree becomes a static library and the entry sources link
  them. The tree is only read; objects, logs and libraries go to a work directory, and a failed build leaves no file at the
  output path. A missing toolchain, a target that cannot take the program and a failing tool are separate statuses.
  Its request distinguishes C import providers from raw object, archive and import-library linker inputs.
  A verified Camp library uses a raw input, so C-import symbol filtering does not discard its implementation.
  A Camp static archive contains only its entry image; dependency archives remain separate. The optional
  `validateLink` callback rechecks caller-owned publications after C compilation, immediately before every linker
  or archiver child. A refusal returns `LIBRARY_REFUSED` without starting that child.
  Export availability and import
  ABI are checked before C compilation; unqualified externs must have one provider (or use the C driver's libraries).
  On Windows, inspection maps DLL resources without running their entry points and checks the selected machine.
- `campNativeRunProgram` runs a built program with this process's streams and returns its exit code.
- `campNativeResolveTargetName` reads a native target name (`clang-macos-x64`, `gcc-linux-x64`, `msvc-windows-x64`) into the
  catalog platform it builds for, or says that a plain platform name names no compiler and gives the name to use.
  `campNativeCompilerTargetName` and `campNativeHostCompilerTargetName` go the other way, for folders and messages. Every
  other call here takes the platform (`macos-x64`, with `_VARIANT` suffixes), as the catalog names it.

On Windows the native default (`--target host`) follows the MSVC developer
environment: `VSCMD_ARG_TGT_ARCH`, then `Platform` if the first is blank,
then OS bitness. Both explicit `msvc-windows-x86` and `msvc-windows-x64` builds are
available. A matching environment is reused; otherwise Waystone locates and
runs `vcvarsall.bat` for the requested architecture and applies the captured
settings only to compiler/linker children. Camp passes `CAMP_VCVARSALL`,
`CAMP_VSINSTALLDIR` and `CAMP_VSWHERE` to the toolchain search for this invocation.
A missing or mismatched setup
fails before C compilation with the requested architecture and a remedy.
The interpreter continues using the physical host ABI.

Direct static references: `camp-core`, `camp-build`, `camp-syntax`, `camp-symbols`, `camp-semantics`, `camp-metadata`,
`wstn-core`, `wstn-read`, `wstn-verify`, `wstn-emit`,
`wstn-target`, `wstn-materialize`, `wstn-companion`, `wstn-toolchain` and `wstn-aot`.
The syntax, symbols, semantics and emitter references also support the existing bridge unit test's small
producer fixture. It checks a valid publication and refusals for changed exports, files, configuration,
toolchain identity and missing source-export associations without invoking a native toolchain.
The CLI's existing target/profile host check exercises real static/shared publication, their exact sidecars,
target-dependent flags, destination refusal, and cancellation after a native-file replacement with prior bytes restored.
