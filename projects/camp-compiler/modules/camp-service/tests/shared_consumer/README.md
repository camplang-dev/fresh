# Shared service consumer

This independent Camp test project references `camp-service` as a native
shared library. It verifies exported service construction, transient
build-input compilation and execution, intrinsic log delivery, and compiler
diagnostics through the shared boundary. It is excluded from the production
module manifest; the CLI and other compiler modules retain static references.

From the beta repository root, run:

```sh
../dev/bin/campc test projects/camp-compiler/modules/camp-service/tests/shared_consumer/shared-consumer.campbuild --filter 'sharedService*'
```

The caller supplies the entire logical build/source universe in memory. No
fixture requires a host path or package restore.

On Linux, the bootstrap compiler's built-in `gcc-linux-x64` target currently
cannot link static dependencies containing exported data into a shared object
(BUG-175). The fixture includes a derived target that adds `-fPIC` to static
compilation. To exercise this boundary without changing an installed runtime,
create an isolated runtime root containing its normal `lib/`, `base.campbuild`,
and target definitions, copy `targets/gcc-linux-x64-pic.ini` into its `targets/`,
then run this test with `CAMP_HOME` set to that root and
`--target gcc-linux-x64-pic`. Keep the runtime's cache separate so standard
target artifacts cannot be mistaken for PIC artifacts. This workaround proves
shared consumption but does not resolve BUG-175 for the built-in target.

For example, from the beta repository root on Linux:

```sh
runtime_root=/path/to/bootstrap
pic_runtime=$(mktemp -d)
cp -a "$runtime_root/targets" "$pic_runtime/targets"
cp "$runtime_root/base.campbuild" "$pic_runtime/base.campbuild"
ln -s "$runtime_root/lib" "$pic_runtime/lib"
cp projects/camp-compiler/modules/camp-service/tests/shared_consumer/targets/gcc-linux-x64-pic.ini "$pic_runtime/targets/"
CAMP_HOME="$pic_runtime" "$runtime_root/bin/campc" test projects/camp-compiler/modules/camp-service/tests/shared_consumer/shared-consumer.campbuild --target gcc-linux-x64-pic
```
