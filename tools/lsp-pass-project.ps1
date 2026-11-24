# The PowerShell twin of lsp-pass-project.sh: writes the small project the hands-on language server pass uses (the B9.10
# checklist of the plan), then builds it once with the installed compiler to prove it is sound. It uses bin\campc.exe and
# the standard library beside it (lib\std\std.wir).
#
#   tools\lsp-pass-project.ps1 DIR
#
# DIR must be outside the repository checkout and must not exist yet. See lsp-pass-project.sh for the project's parts.
param([Parameter(Position = 0)][string] $Directory)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Directory) { [Console]::Error.WriteLine('usage: tools\lsp-pass-project.ps1 DIR (a folder outside the checkout that does not exist yet)'); exit 2 }
$campc = Join-Path $repoRoot 'bin/campc.exe'
if (-not (Test-Path -LiteralPath $campc -PathType Leaf)) { [Console]::Error.WriteLine("lsp-pass-project: no compiler at $campc (run tools\build-release.ps1)"); exit 2 }
if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'lib/std/std.wir') -PathType Leaf)) { [Console]::Error.WriteLine("lsp-pass-project: no standard library beside $campc (run tools\build-release.ps1)"); exit 2 }

$target = [IO.Path]::GetFullPath($Directory)
if (Test-Path -LiteralPath $target) { [Console]::Error.WriteLine("lsp-pass-project: $target exists; name a folder that does not exist yet"); exit 2 }
$above = Split-Path -Parent $target
if (-not $above -or -not (Test-Path -LiteralPath $above -PathType Container)) { [Console]::Error.WriteLine("lsp-pass-project: the folder above $target does not exist"); exit 2 }
$inside = $repoRoot.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
if (($target + [IO.Path]::DirectorySeparatorChar).StartsWith($inside, [StringComparison]::OrdinalIgnoreCase)) { [Console]::Error.WriteLine("lsp-pass-project: $target is inside the checkout; use a folder outside $repoRoot"); exit 2 }

New-Item -ItemType Directory -Force -Path (Join-Path $target 'app'), (Join-Path $target 'lib'), (Join-Path $target 'unlisted') | Out-Null
function Write-Source($relative, $text) { [IO.File]::WriteAllText((Join-Path $target $relative), $text.Replace("`r`n", "`n").TrimEnd() + "`n") }

Write-Source 'lib/lib.campbuild' "--artifact static`n--name lib`nlib.camp"
Write-Source 'lib/lib.camp' @'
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
'@
Write-Source 'app/app.campbuild' "--artifact exec`n--name app`n--project-reference ../lib/lib.campbuild:static`nmain.camp`ntests.camp"
Write-Source 'app/main.camp' @'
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
'@
Write-Source 'app/tests.camp' @'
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
'@
Write-Source 'unlisted/other.camp' @'
namespace Other;

// No build file lists this file, so the server gives it no diagnostics (checklist step 11).
int value = missing;
'@

$check = Join-Path ([IO.Path]::GetTempPath()) ("lsp-pass-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $check | Out-Null
try {
	$env:CAMP_HOME = $null
	$built = & $campc build (Join-Path $target 'app/app.campbuild') -o (Join-Path $check 'app.wir') 2>&1
	if ($LASTEXITCODE -ne 0) {
		$built | ForEach-Object { [Console]::Error.WriteLine($_) }
		[Console]::Error.WriteLine("lsp-pass-project: the project written to $target does not build with $campc")
		exit 1
	}
} finally {
	Remove-Item -Recurse -Force -LiteralPath $check -ErrorAction SilentlyContinue
}

Write-Output @"
Wrote and built the pass project: $target
  app\app.campbuild   main.camp and tests.camp (TEST_MODULE: two runnable tests, one failing, one the runner cannot call)
  lib\lib.campbuild   a documented function (add) and a generator (countTo)
  unlisted\other.camp no build file lists it

Open it in the editor, with camp.server.path (VS Code) or the LSP client (Sublime) set to $(Join-Path $repoRoot 'bin/camp-lsp.exe'):
  code $target
  subl $target

Run its tests with JSON results, then run camp.test.importResults with no argument in the editor:
  $campc test $(Join-Path $target 'app/app.campbuild') --test-result-format json
"@
