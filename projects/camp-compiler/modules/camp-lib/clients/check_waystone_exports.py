"""Compare the installed Waystone library's native exports with the public list.

Usage: python3 check_waystone_exports.py WAYSTONE_LIBRARY
On Windows, use a Visual Studio Developer Command Prompt for dumpbin.
"""
import argparse
from collections import Counter
from pathlib import Path
import re
import subprocess


def check_exports(library):
    suffix = library.suffix.lower()
    if suffix == ".dll":
        output = subprocess.check_output(["dumpbin", "/exports", str(library)], text=True)
        rows = re.finditer(
            r"^[ \t]*\d+[ \t]+[0-9a-f]+[ \t]+[0-9a-f]{8,16}(?:[ \t]+(\S+))?",
            output,
            re.IGNORECASE | re.MULTILINE,
        )
        exports = [row.group(1) or "<ordinal only>" for row in rows]
        count = re.search(r"^[ \t]*(\d+)[ \t]+number of functions\b", output, re.MULTILINE)
        if count and len(exports) != int(count.group(1)):
            raise ValueError(f"Could not account for every export in {library}.")
    elif suffix in (".dylib", ".so"):
        flags = ["-gUj"] if suffix == ".dylib" else ["-Dj", "--defined-only"]
        output = subprocess.check_output(["nm", *flags, str(library)], text=True)
        exports = [line.removeprefix("_") if suffix == ".dylib" else line
                   for line in output.splitlines() if line]
    else:
        raise ValueError(f"Unsupported Waystone library extension: {library}")

    expected = Path(__file__).with_name("waystone-exports.txt").read_text().splitlines()
    wanted = Counter(expected)
    actual = Counter(exports)
    missing = sorted((wanted - actual).elements())
    unexpected = sorted((actual - wanted).elements())
    if missing or unexpected:
        raise ValueError(f"Waystone exports differ. Missing {missing}. Unexpected {unexpected}.")
    print(f"Waystone exports match all {len(expected)} public names.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("library", type=Path)
    args = parser.parse_args()
    try:
        check_exports(args.library.resolve())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
