#!/usr/bin/env bash
# Writes the small project the hands-on language server pass uses (the B9.10 checklist of the plan), then builds it once
# with the installed compiler to prove it is sound. It uses bin/campc and the standard library beside it (lib/std/std.wir).
#
#   tools/lsp-pass-project.sh DIR
#
# DIR must be outside the repository checkout and must not exist yet. The project has an app (app/app.campbuild:
# main.camp with documented, std-calling and local-variable code; tests.camp with TEST_MODULE and three tests: one passes,
# one fails, one has a signature the runner cannot call), a library it references (lib/lib.campbuild: a documented function
# and a generator), and a source no build file lists (unlisted/other.camp). The commands to open it and to run its tests
# with JSON results are printed at the end. tools/lsp-pass-project.ps1 is the Windows twin.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
[ $# -eq 1 ] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
campc="$repo_root/bin/campc"
[ -x "$campc" ] || { echo "lsp-pass-project: no compiler at $campc (run tools/build-release.sh)" >&2; exit 2; }
[ -f "$repo_root/lib/std/std.wir" ] || { echo "lsp-pass-project: no standard library at $repo_root/lib/std/std.wir (run tools/build-release.sh)" >&2; exit 2; }

case "$1" in /*) target="$1" ;; *) target="$PWD/$1" ;; esac
[ ! -e "$target" ] || { echo "lsp-pass-project: $target exists; name a folder that does not exist yet" >&2; exit 2; }
parent="$(CDPATH= cd -- "$(dirname -- "$target")" 2> /dev/null && pwd -P)" || { echo "lsp-pass-project: the folder above $target does not exist" >&2; exit 2; }
target="$parent/$(basename -- "$target")"
case "$target/" in "$repo_root"/*) echo "lsp-pass-project: $target is inside the checkout; use a folder outside $repo_root" >&2; exit 2 ;; esac

mkdir -p "$target/app" "$target/lib" "$target/unlisted"

printf -- '--artifact static\n--name lib\nlib.camp\n' > "$target/lib/lib.campbuild"
cat > "$target/lib/lib.camp" << 'EOF'
namespace Lib;

/// Adds two numbers.
/// - left: The first number.
/// - right: The second number.
/// @returns The sum of [left] and [right].
public int add(int left, int right) => left + right;

/// Counts from 1 up to [limit].
public struct iter int countTo(int limit)
{
	for (int number = 1; number <= limit; number++)
		yield number;
}
EOF

printf -- '--artifact exec\n--name app\n--project-reference ../lib/lib.campbuild:static\nmain.camp\ntests.camp\n' > "$target/app/app.campbuild"
cat > "$target/app/main.camp" << 'EOF'
namespace App;

using Lib;

/// Returns the sum of the squares of [first] and [second].
/// - first: The first value.
/// - second: The second value.
internal int sumOfSquares(int first, int second)
{
	int squares = add(first * first, second * second);
	return squares;
}

export int main()
{
	List<int>* numbers = new List<int>() finally delete;
	numbers.add(sumOfSquares(3, 4));
	Console.writeLine("the sum is 25");
	// Ticket 9bd3: a generator of a referenced module in a consumer. Remove the slashes to see whether it is needed.
	// foreach (int number in countTo(3)) numbers.add(number);
	return numbers.getLength() == 1 ? 0 : 1;
}
EOF
cat > "$target/app/tests.camp" << 'EOF'
requires (TEST_MODULE);

namespace App;

@test
void sumOfSquaresIsCorrect(thrown Assertion*)
{
	assert(sumOfSquares(3, 4) == 25);
}

@test
void sumOfSquaresFails(thrown Assertion*)
{
	assert(sumOfSquares(1, 1) == 3);
}

@test
int wrongSignature()
{
	return 0;
}
EOF
cat > "$target/unlisted/other.camp" << 'EOF'
namespace Other;

// No build file lists this file, so the server gives it no diagnostics (checklist step 11).
int value = missing;
EOF

check="$(mktemp -d)"
trap 'rm -rf "$check"' EXIT
if ! env -u CAMP_HOME "$campc" build "$target/app/app.campbuild" -o "$check/app.wir" > "$check/build.out" 2>&1; then
	cat "$check/build.out" >&2
	echo "lsp-pass-project: the project written to $target does not build with $campc" >&2
	exit 1
fi

cat << EOF
Wrote and built the pass project: $target
  app/app.campbuild   main.camp and tests.camp (TEST_MODULE: two runnable tests, one failing, one the runner cannot call)
  lib/lib.campbuild   a documented function (add) and a generator (countTo)
  unlisted/other.camp no build file lists it

Open it in the editor, with camp.server.path (VS Code) or the LSP client (Sublime) set to $repo_root/bin/camp-lsp:
  code $target
  subl $target

Run its tests with JSON results, then run camp.test.importResults with no argument in the editor:
  $campc test $target/app/app.campbuild --test-result-format json
EOF
