"""Check the debugger, native cache, and interpreted projects with built Camp and Waystone artifacts.

Usage: python3 test_clients.py CAMP_EXECUTABLE CAMP_ARTIFACT_DIR WAYSTONE_ARTIFACT_DIR
Run after building the Release libraries and compiler on a Unix host.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def compile_client(source, executable, dist, rpath):
    subprocess.run(
        [os.environ.get("CC", "cc"), "-std=c99", "-pedantic-errors", "-Wall", "-Wextra",
         "-Werror", "-I", dist, "-L", dist, rpath, source, "-lcamp", "-lwaystone",
         "-o", executable],
        check=True,
    )


def check_debugger(root, dist, rpath):
    selected = root / "debug_test"
    client = dist / "debug-test"
    compile_client(selected / "client.c", client, dist, rpath)
    result = subprocess.run([client], cwd=selected, check=True, capture_output=True, text=True)
    if "camp-test-child:2" not in result.stdout or "camp-test-record:1passed" not in result.stdout:
        raise RuntimeError(f"Selected debugger test did not report a passing child: {result.stdout}")
    expressions = root / "debug_expression"
    for name in ("expression", "expression-rebind"):
        client = dist / name
        compile_client(expressions / f"{name}.c", client, dist, rpath)
        subprocess.run([client, "project/app.campbuild"], cwd=expressions, check=True)
    print("Selected-test and mixed-generation debugger clients passed.")


def check_native_cache(root, dist, rpath, campc):
    cache_root = root / "native_cache"
    output = cache_root / "out"
    output.mkdir()
    client = dist / "native-cache"
    compile_client(cache_root / "client.c", client, dist, rpath)
    env = os.environ.copy()
    env.pop("CAMP_TEST_REFRESH_NATIVE_OBJECTS", None)
    cache = output / ".camp-native-cache"

    def objects():
        return {file: file.stat().st_mtime_ns for file in cache.rglob("*.o")}

    subprocess.run([client], cwd=cache_root, env=env, check=True)
    first = objects()
    if len(first) < 2 or not any(cache.rglob("*.wstn-object")):
        raise RuntimeError("The cold request did not publish native object receipts.")
    subprocess.run([client], cwd=cache_root, env=env, check=True)
    if objects() != first:
        raise RuntimeError("An unchanged request recompiled its native objects.")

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
    if subprocess.run([output / "native app"], cwd=cache_root).returncode != 37:
        raise RuntimeError("The retained native executable returned the wrong result.")

    shutil.copytree(dist, cache_root / "dist", ignore=shutil.ignore_patterns(
        "debug-test", "expression", "expression-rebind", "native-cache"))
    camp_client = cache_root / "dist" / "camp-client"
    subprocess.run(
        [campc, "build", "client.campbuild", "--target", "host", "--profile", "RELEASE",
         "-o", camp_client],
        cwd=cache_root, check=True,
    )
    subprocess.run([camp_client], cwd=cache_root, check=True)
    print("Cold, warm, forced and concurrent cache checks and the manifest-only Camp client passed.")


def check_project_run(root, dist, rpath, campc):
    project = root / "project_run"
    project_dist = project / "dist"
    shutil.copytree(dist, project_dist)
    client = project_dist / "project-run-c99"
    compile_client(project / "client.c", client, project_dist, rpath)
    subprocess.run([client], cwd=project, check=True)

    client = project_dist / "project-run"
    subprocess.run(
        [campc, "build", "project-run.campbuild", "--target", "host", "--profile", "RELEASE",
         "-o", client],
        cwd=project, check=True,
    )
    for manifest, mode, output in (
        ("arguments.campbuild", "arguments", "program exit 2, log 2"),
        ("void-main.campbuild", "void", "program exit 0, log 17"),
        ("bad.campbuild", "invalid", "compiler diagnostics retained"),
    ):
        result = subprocess.run([client, manifest, mode], cwd=project, check=True,
                                capture_output=True, text=True)
        if result.stdout.splitlines() != [output]:
            raise RuntimeError(f"Unexpected output for {manifest}: {result.stdout!r}")
    print("The manifest-only Camp client passed all interpreted project checks.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campc", type=Path)
    parser.add_argument("camp_artifacts", type=Path)
    parser.add_argument("waystone_artifacts", type=Path)
    args = parser.parse_args()
    suffix, rpath = (".dylib", "@loader_path") if sys.platform == "darwin" else (".so", "$ORIGIN")
    fixtures = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory(prefix="camp-library-tests-") as temporary:
        root = Path(temporary)
        dist = root / "dist"
        dist.mkdir()
        for folder in ("debug_test", "debug_expression", "native_cache", "project_run"):
            shutil.copytree(fixtures / folder, root / folder)
        for name, path in (("camp", args.camp_artifacts), ("waystone", args.waystone_artifacts)):
            for file in (f"{name}.h", f"{name}.shared.wir", f"{name}.shared.manifest", f"lib{name}{suffix}"):
                shutil.copy2(path / file, dist)
        rpath_flag = f"-Wl,-rpath,{rpath}"
        campc = args.campc.resolve()
        check_project_run(root, dist, rpath_flag, campc)
        check_debugger(root, dist, rpath_flag)
        check_native_cache(root, dist, rpath_flag, campc)


if __name__ == "__main__":
    main()
