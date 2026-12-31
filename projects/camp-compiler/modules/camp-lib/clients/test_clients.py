"""Check the Camp and Waystone shared libraries with native C and Camp clients.

Usage: python3 test_clients.py CAMP_EXECUTABLE CAMP_ARTIFACT_DIR WAYSTONE_ARTIFACT_DIR [--stdlib PATH]
Run after building the Release libraries on a Unix host. By default, use the
standard-library image from the compiler's installation.
"""
import argparse
from contextlib import ExitStack
import fcntl
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from check_waystone_exports import check_exports


def compile_client(source, executable, dist, rpath):
    subprocess.run(
        [os.environ.get("CC", "cc"), "-std=c99", "-pedantic-errors", "-Wall", "-Wextra",
         "-Werror", "-I", dist, "-L", dist, rpath, source, "-lcamp", "-lwaystone",
         "-o", executable],
        check=True,
    )


def check_debugger(root, dist, rpath, env):
    selected = root / "debug_test"
    client = dist / "debug-test"
    compile_client(selected / "client.c", client, dist, rpath)
    result = subprocess.run([client], cwd=selected, env=env, check=True, capture_output=True, text=True)
    if ("passed: Fixture::chosen" not in result.stdout or "> passed: child" not in result.stdout
            or "camp-test-record:" in result.stdout):
        raise RuntimeError(f"Selected debugger test did not report a passing child: {result.stdout}")
    expressions = root / "debug_expression"
    for name in ("expression", "expression-rebind"):
        client = dist / name
        compile_client(expressions / f"{name}.c", client, dist, rpath)
        subprocess.run([client, "project/app.campbuild"], cwd=expressions, env=env, check=True)
    print("Selected-test and mixed-generation debugger clients passed.")


def check_native_cache(root, dist, rpath, campc, client_env):
    cache_root = root / "native_cache"
    output = cache_root / "out"
    output.mkdir()
    client = dist / "native-cache"
    compile_client(cache_root / "client.c", client, dist, rpath)
    env = client_env.copy()
    env.pop("CAMP_TEST_REFRESH_NATIVE_OBJECTS", None)
    cache = output / ".cache"

    def objects():
        return {file: file.stat().st_mtime_ns for file in cache.rglob("*.o")}

    subprocess.run([client], cwd=cache_root, env=env, check=True)
    first = objects()
    if len(first) < 2 or not any(cache.rglob("*.wstn-object")):
        raise RuntimeError("The cold request did not publish native object receipts.")
    subprocess.run([client], cwd=cache_root, env=env, check=True)
    if objects() != first:
        raise RuntimeError("An unchanged request recompiled its native objects.")

    locks = list(cache.glob("*/lock"))
    if not locks:
        raise RuntimeError("The cold request did not create native cache locks.")
    with ExitStack() as owners:
        for lock in locks:
            owner = owners.enter_context(lock.open("rb"))
            fcntl.flock(owner, fcntl.LOCK_EX | fcntl.LOCK_NB)
        subprocess.run([client], cwd=cache_root, env=env, check=True)
        if objects() != first:
            raise RuntimeError("A request changed cached objects while another process held the cache lock.")
        if any(output.glob(".camp-native-*")):
            raise RuntimeError("A request left its private staging files after using a busy cache.")

    refresh_env = {**env, "CAMP_TEST_REFRESH_NATIVE_OBJECTS": "1"}
    subprocess.run([client], cwd=cache_root, env=refresh_env, check=True)
    updated = objects()
    if updated.keys() != first.keys() or any(updated[file] <= first[file] for file in first):
        raise RuntimeError("The forced rebuild did not replace every native object.")
    with subprocess.Popen([client], cwd=cache_root, env=env) as first_process:
        with subprocess.Popen([client], cwd=cache_root, env=env) as second_process:
            statuses = (first_process.wait(), second_process.wait())
    if statuses != (0, 0) or any(output.glob(".camp-native-*.*")):
        raise RuntimeError(f"Concurrent cache reuse did not complete cleanly: {statuses}")
    if subprocess.run([output / "native app"], cwd=cache_root, env=env).returncode != 37:
        raise RuntimeError("The retained native executable returned the wrong result.")

    shutil.copytree(dist, cache_root / "dist", ignore=shutil.ignore_patterns(
        "debug-test", "expression", "expression-rebind", "native-cache"))
    camp_client = cache_root / "dist" / "camp-client"
    subprocess.run(
        [campc, "build", "client.campbuild", "--target", "host", "--profile", "RELEASE",
         "-o", camp_client],
        cwd=cache_root, env=env, check=True,
    )
    subprocess.run([camp_client], cwd=cache_root, env=env, check=True)
    print("Cold, warm, busy-cache, forced and concurrent checks and the manifest-only Camp client passed.")


def check_project_run(root, dist, rpath, campc, env):
    project = root / "project_run"
    project_dist = project / "dist"
    shutil.copytree(dist, project_dist)
    client = project_dist / "project-run-c99"
    compile_client(project / "client.c", client, project_dist, rpath)
    subprocess.run([campc, "metadata", "emit", "--output", "metadata-cli.wir", "metadata.camp"],
                   cwd=project, env=env, check=True)
    subprocess.run([client], cwd=project, env=env, check=True)

    client = project_dist / "project-run"
    subprocess.run(
        [campc, "build", "project-run.campbuild", "--target", "host", "--profile", "RELEASE",
         "-o", client],
        cwd=project, env=env, check=True,
    )
    for manifest, mode, output in (
        ("arguments.campbuild", "arguments", "program exit 2, log 2"),
        ("void-main.campbuild", "void", "program exit 0, log 17"),
        ("bad.campbuild", "invalid", "compiler diagnostics retained"),
    ):
        result = subprocess.run([client, manifest, mode], cwd=project, env=env, check=True,
                                capture_output=True, text=True)
        if result.stdout.splitlines() != [output]:
            raise RuntimeError(f"Unexpected output for {manifest}: {result.stdout!r}")
    print("The manifest-only Camp client passed all interpreted project checks.")


def check_native_abi(root, campc, env):
    delegates = root / "c_abi_delegates"
    subprocess.run([delegates / "run.sh", campc], cwd=delegates, env=env, check=True)
    imports = delegates / "import_consumer"
    subprocess.run([campc, "run", "app.campbuild", "--target", "host"],
                   cwd=imports, env=env, check=True)
    layout = root / "aggregate_layout"
    subprocess.run([layout / "run.sh", campc], cwd=layout, env=env, check=True)
    print("C99 delegate and aggregate layout, native delegate imports, and the Camp aggregate client passed.")


def check_foreign_class(root, campc, env):
    project = root / "foreign_class"
    subprocess.run([os.environ.get("CC", "cc"), "-std=c99", "-pedantic-errors", "-Wall", "-Wextra", "-c", "foreign.c"],
                   cwd=project, env=env, check=True)
    subprocess.run(["ar", "rcs", "libforeign.a", "foreign.o"], cwd=project, env=env, check=True)
    result = subprocess.run([campc, "run", "app.campbuild", "--target", "host"], cwd=project, env=env, check=True,
                            capture_output=True, text=True)
    expected = (project / "expected.txt").read_text().splitlines()
    if result.stdout.splitlines() != expected:
        raise RuntimeError(f"Unexpected output of the classes over a C class: {result.stdout!r}")
    print("Classes over a C class are created and destroyed through its native operations.")


def check_test_suite(root, dist, campc, env):
    project = root / "test_suite"
    project_dist = project / "dist"
    shutil.copytree(dist, project_dist)
    client = project_dist / "test-suite-client"
    subprocess.run([campc, "build", "client.campbuild", "--target", "host", "--profile", "RELEASE", "-o", client],
                   cwd=project, env=env, check=True)
    subprocess.run([client], cwd=project, env=env, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campc", type=Path)
    parser.add_argument("camp_artifacts", type=Path)
    parser.add_argument("waystone_artifacts", type=Path)
    parser.add_argument("--stdlib", type=Path, help="matching standard-library image for an uninstalled compiler")
    args = parser.parse_args()
    campc = args.campc.resolve()
    install = Path(os.environ["CAMP_HOME"]) if os.environ.get("CAMP_HOME") else campc.parent.parent
    stdlib = args.stdlib if args.stdlib is not None else install / "lib" / "std" / "std.wir"
    if not stdlib.is_file():
        parser.error(f"standard-library image not found at {stdlib}. Pass --stdlib with the compiler's std.wir.")
    suffix, rpath = (".dylib", "@loader_path") if sys.platform == "darwin" else (".so", "$ORIGIN")
    fixtures = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory(prefix="camp-library-tests-") as temporary:
        root = Path(temporary)
        dist = root / "dist"
        dist.mkdir()
        std = root / "lib" / "std"
        std.mkdir(parents=True)
        shutil.copy2(stdlib, std / "std.wir")
        env = {**os.environ, "CAMP_HOME": str(root)}
        for folder in ("debug_test", "debug_expression", "native_cache", "project_run",
                       "c_abi_delegates", "aggregate_layout", "test_suite", "foreign_class"):
            shutil.copytree(fixtures / folder, root / folder)
        for name, path in (("camp", args.camp_artifacts), ("waystone", args.waystone_artifacts)):
            for file in (f"{name}.h", f"{name}.shared.wir", f"{name}.shared.manifest", f"lib{name}{suffix}"):
                shutil.copy2(path / file, dist)
        check_exports(dist / f"libwaystone{suffix}")
        rpath_flag = f"-Wl,-rpath,{rpath}"
        check_project_run(root, dist, rpath_flag, campc, env)
        check_debugger(root, dist, rpath_flag, env)
        check_native_cache(root, dist, rpath_flag, campc, env)
        check_native_abi(root, campc, env)
        check_foreign_class(root, campc, env)
        check_test_suite(root, dist, campc, env)


if __name__ == "__main__":
    main()
