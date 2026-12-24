#!/usr/bin/env python3
"""Assembles camp-TAG-c99.tar.gz, the C source package of the toolchain, and its SHA-256 file.

    tools/package-c-source.py --campc bin/campc --version v0.1.0 --output-dir DIR

The package holds the C trees that `campc build --target c99` writes for campc, camp-lsp and camp-dap, with each
provider that they share stored once, the standard library's sources, and a Makefile and build.bat on top that build the
three tools and lib/std/std.wir with only a C compiler. tools/test-c-source.sh and .ps1 check the result.
"""
import argparse
import gzip
import hashlib
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = (("campc", "campc"), ("camp-lsp-main", "camp-lsp"), ("camp-dap-main", "camp-dap"))
# Files with which campc decides whether it can reuse a tree. A build from the package doesn't read them.
REUSE_FILES = ("stamp", "tree.manifest")


def fail(message):
    sys.exit("package-c-source: " + message)


def run(arguments, directory, **options):
    result = subprocess.run(arguments, cwd=directory, **options)
    if result.returncode != 0:
        fail("%s failed (exit %d)" % (" ".join(arguments), result.returncode))
    return result


def git(*arguments):
    return run(["git", "-C", REPO] + list(arguments), REPO, stdout=subprocess.PIPE).stdout.decode("utf-8").strip()


def files_below(folder, skipped_folders=()):
    """The files below `folder` as sorted `/`-separated relative paths."""
    found = []
    for directory, folders, files in os.walk(folder):
        folders[:] = [name for name in folders if name not in skipped_folders]
        for name in files:
            found.append(os.path.relpath(os.path.join(directory, name), folder).replace(os.sep, "/"))
    return sorted(found)


def text_digest(folder):
    digest = hashlib.sha256()
    for name in files_below(folder, ("build",)):
        if name in REUSE_FILES:
            continue
        with open(os.path.join(folder, name), "rb") as stream:
            digest.update(name.encode("utf-8") + b"\0" + hashlib.sha256(stream.read()).digest())
    return digest.hexdigest()


def copy_tree(source, target, skipped_folders):
    for name in files_below(source, skipped_folders):
        if name in REUSE_FILES:
            continue
        destination = os.path.join(target, name)
        os.makedirs(os.path.dirname(destination), exist_ok=True)
        shutil.copyfile(os.path.join(source, name), destination)


def repoint(path, shared):
    """Rewrites the names `providers/NN` of a tool's build file to the shared folder's `../providers/MM`."""
    with open(path, "rb") as stream:
        text = stream.read()

    def replace(found):
        separator = found.group(1)
        return b".." + separator + b"providers" + separator + shared[found.group(2).decode("ascii")].encode("ascii")

    with open(path, "wb") as stream:
        stream.write(re.sub(rb"(?<![\w./\\])providers([/\\])([0-9]+)(?![0-9])", replace, text))


MAKEFILE = """# Builds the Camp toolchain from generated C: GNU make 3.81 or later and a C compiler.
# CC, AR, OPT, CFLAGS, LDFLAGS, LDLIBS and TARGET reach each tool's own Makefile.
all:
\t$(MAKE) -C campc
\t$(MAKE) -C camp-lsp
\t$(MAKE) -C camp-dap
\tmkdir -p bin lib/std
\tcp campc/build/campc camp-lsp/build/camp-lsp camp-dap/build/camp-dap bin/
\tprintf '%s %s %s\\n' @COMMIT@ "$$(wc -c < bin/campc | tr -d ' ')" @RELEASE@ > bin/campc.stamp
\tcd std-lib && unset CAMP_HOME && ../bin/campc build std-lib.campbuild -o ../lib/std/std.wir

clean:
\t$(MAKE) -C campc clean
\t$(MAKE) -C camp-lsp clean
\t$(MAKE) -C camp-dap clean
\trm -rf bin lib
"""

BUILD_BAT = """@echo off
rem Builds the Camp toolchain from generated C. Run it from a Visual Studio developer prompt.
setlocal
pushd "%~dp0"
call campc\\build.bat %* || goto failed
call camp-lsp\\build.bat %* || goto failed
call camp-dap\\build.bat %* || goto failed
if not exist bin mkdir bin
if not exist lib\\std mkdir lib\\std
copy /y campc\\build\\campc.exe bin\\ >nul || goto failed
copy /y camp-lsp\\build\\camp-lsp.exe bin\\ >nul || goto failed
copy /y camp-dap\\build\\camp-dap.exe bin\\ >nul || goto failed
for %%A in (bin\\campc.exe) do >bin\\campc.stamp echo @COMMIT@ %%~zA @RELEASE@
set "CAMP_HOME="
cd std-lib || goto failed
..\\bin\\campc.exe build std-lib.campbuild -o ..\\lib\\std\\std.wir || goto failed
popd
exit /b 0
:failed
popd
exit /b 1
"""

README = """# Camp @VERSION@, C source

The generated C of the Camp toolchain: `campc`, `camp-lsp`, `camp-dap` and the libraries they use. It was generated from
commit @COMMIT@ of the Camp repository. A C compiler is all you need.

- Linux and macOS: run `make` (GNU make 3.81 or later, with GCC or Clang). `make -j8` builds faster.
- Windows: run `build.bat` from a Visual Studio developer prompt.

The result has the layout of a release: `bin/` holds the three tools and `lib/std/std.wir` the standard library, which
`campc` finds beside its own `bin` folder. `BUILDING.md` in the Camp repository says how to build a clone with it.

Camp is licensed under the MIT License; see `LICENSE`. `TRADEMARKS.md` says how Camp's names and logo may be used.
Programs compiled with Camp are not considered derivative works
of Camp merely because they were compiled with Camp, linked with the Camp standard library/runtime, or contain
compiler-generated support code.
"""


def write_text(path, text, line_end="\n"):
    with open(path, "w", encoding="utf-8", newline=line_end) as stream:
        stream.write(text)


def assemble(trees, stage, version, commit):
    """Lays the three trees out below `stage`, sharing the providers whose files are the same."""
    by_digest = {}
    for name, tree in trees:
        shared = {}
        providers = os.path.join(tree, "providers")
        for number in sorted(os.listdir(providers)):
            source = os.path.join(providers, number)
            digest = text_digest(source)
            if digest not in by_digest:
                by_digest[digest] = "%02d" % (len(by_digest) + 1)
                copy_tree(source, os.path.join(stage, "providers", by_digest[digest]), ("build",))
            shared[number] = by_digest[digest]
        target = os.path.join(stage, name)
        copy_tree(tree, target, ("build", "providers"))
        for build_file in ("Makefile", "build.bat"):
            repoint(os.path.join(target, build_file), shared)
    copy_tree(os.path.join(REPO, "projects", "std-lib"), os.path.join(stage, "std-lib"), ("bin", "cache", "tmp", "pub"))
    for name in ("LICENSE", "TRADEMARKS.md"):
        shutil.copyfile(os.path.join(REPO, name), os.path.join(stage, name))
    release = version[1:]

    def fill(text):
        return text.replace("@VERSION@", version).replace("@RELEASE@", release).replace("@COMMIT@", commit)

    write_text(os.path.join(stage, "Makefile"), fill(MAKEFILE))
    write_text(os.path.join(stage, "build.bat"), fill(BUILD_BAT), "\r\n")
    write_text(os.path.join(stage, "README.md"), fill(README))
    write_text(os.path.join(stage, "VERSION"), "%s\n%s\nc99\n" % (version, commit))
    return len(by_digest)


def write_archive(work, package, archive, time):
    """Writes the same bytes for the same files: sorted entries, the commit's time and no owner."""
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for name in files_below(os.path.join(work, package)):
            with open(os.path.join(work, package, name), "rb") as stream:
                content = stream.read()
            entry = tarfile.TarInfo(package + "/" + name)
            entry.size = len(content)
            entry.mtime = time
            entry.mode = 0o644
            tar.addfile(entry, io.BytesIO(content))
    with open(archive, "wb") as stream:
        with gzip.GzipFile(filename="", mode="wb", fileobj=stream, mtime=time) as compressed:
            compressed.write(buffer.getvalue())


def main():
    parser = argparse.ArgumentParser(description="Assemble the C source package of the toolchain.")
    parser.add_argument("--campc", required=True, help="the compiler that writes the C trees, built from this commit")
    parser.add_argument("--version", required=True, help="the release's tag, such as v0.1.0")
    parser.add_argument("--output-dir", required=True)
    options = parser.parse_args()
    if not re.match(r"^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$", options.version):
        fail("--version must be the release's tag, such as v0.1.0")
    campc = os.path.abspath(options.campc)
    if not os.path.isfile(campc):
        fail("no compiler at " + campc)
    if git("status", "--porcelain", "--", "projects", "tools"):
        fail("the tree has uncommitted changes under projects/ or tools/")
    commit = git("rev-parse", "HEAD")
    environment = dict(os.environ)
    environment.pop("CAMP_HOME", None)

    modules = os.path.join(REPO, "projects", "camp-compiler", "modules")
    trees = []
    for module, name in TOOLS:
        print("package-c-source: C tree of " + name, flush=True)
        run([campc, "build", module + ".campbuild", "--target", "c99", "--profile", "RELEASE"],
            os.path.join(modules, module), env=environment)
        trees.append((name, os.path.join(REPO, "projects", "camp-compiler", "bin", "c99", name)))

    package = "camp-%s-c99" % options.version
    work = os.path.join(REPO, "tmp", "package-c-source")
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(os.path.join(work, package))
    providers = assemble(trees, os.path.join(work, package), options.version, commit)
    os.makedirs(options.output_dir, exist_ok=True)
    archive = os.path.join(os.path.abspath(options.output_dir), package + ".tar.gz")
    write_archive(work, package, archive, int(git("log", "-1", "--format=%ct")))
    with open(archive, "rb") as stream:
        digest = hashlib.sha256(stream.read()).hexdigest()
    write_text(archive + ".sha256", "%s  %s\n" % (digest, os.path.basename(archive)))
    shutil.rmtree(work)
    print("package-c-source: %s (%d providers, %d bytes)" % (archive, providers, os.path.getsize(archive)))


if __name__ == "__main__":
    main()
