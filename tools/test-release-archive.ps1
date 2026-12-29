# The Windows twin of test-release-archive.sh: checks one release .zip as a downloader gets it. It verifies the SHA-256
# file beside the archive, unpacks it into a temporary folder and, with no environment variable, runs `campc --version`,
# checks that `campc` can report its own crash, runs Hello World from WIR and as a native program, and smokes camp-lsp and camp-dap. Every check runs, and each failure
# is reported.
#
#   tools\test-release-archive.ps1 ARCHIVE.zip
param([Parameter(Mandatory = $true)] [string] $Archive)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Archive = (Resolve-Path -LiteralPath $Archive).Path
$package = [System.IO.Path]::GetFileNameWithoutExtension($Archive)
$env:CAMP_HOME = $null

$script:failures = 0
function Write-Failure([string] $Message) { [Console]::Error.WriteLine("test-release-archive: $Message"); $script:failures++ }

if (-not (Test-Path -LiteralPath "$Archive.sha256")) { throw "test-release-archive: no $Archive.sha256" }
$expected = ((Get-Content -LiteralPath "$Archive.sha256" -TotalCount 1) -split ' ')[0]
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Archive).Hash.ToLowerInvariant() -ne $expected) { throw 'test-release-archive: the archive does not match its .sha256 file' }

$work = Join-Path ([System.IO.Path]::GetTempPath()) "camp-archive-$([System.IO.Path]::GetRandomFileName())"
New-Item -ItemType Directory -Path $work | Out-Null
try {
	Expand-Archive -LiteralPath $Archive -DestinationPath $work
	$root = Join-Path $work $package
	if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw "test-release-archive: the archive does not hold one folder named $package" }
	foreach ($file in 'bin\campc.exe', 'bin\camp-lsp.exe', 'bin\camp-dap.exe', 'bin\campc.stamp', 'bin\camp.dll', 'bin\waystone.dll', 'lib\std\std.wir',
			'VERSION', 'LICENSE', 'TRADEMARKS.md', 'README.md', 'extras\addpath.cmd', 'extras\editors\README.md', 'extras\editors\vscode\vscode-camp.vsix') {
		if (-not (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) { Write-Failure "missing $file" }
	}
	$campc = Join-Path $root 'bin\campc.exe'
	$lines = @(Get-Content -LiteralPath (Join-Path $root 'VERSION'))
	$wanted = "v$($lines[0] -replace '^v', '')+$($lines[1])"

	# A release is built by itself, so its own tools report where they crash. The report is in a program's entry code.
	if (-not [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($campc)).Contains('the program crashed: ')) {
		Write-Failure 'campc has no crash report of its own: it was not built by itself'
	}

	$hello = Join-Path $work 'hello'
	New-Item -ItemType Directory -Path $hello | Out-Null
	Set-Content -LiteralPath (Join-Path $hello 'hello.campbuild') -Value "--artifact exec`n--name hello`nhello.camp`n" -NoNewline
	Set-Content -LiteralPath (Join-Path $hello 'hello.camp') -Value "export int main()`n{`n`tConsole.writeLine(`"HELLO WORLD`");`n`treturn 0;`n}`n" -NoNewline

	$ErrorActionPreference = 'Continue'
	$reported = (& $campc --version 2>&1 | Out-String).Trim()
	if ($reported -ne $wanted) { Write-Failure "campc --version printed '$reported', expected '$wanted'" }
	Push-Location $hello
	try {
		foreach ($target in 'wir', 'host') {
			$options = if ($target -eq 'wir') { @() } else { @('--target', $target) }
			$printed = (& $campc run hello.campbuild @options 2>&1 | ForEach-Object { "$_" } | Out-String)
			if ($LASTEXITCODE -ne 0 -or $printed -notmatch 'HELLO WORLD') { Write-Failure "campc run ($target) exited $LASTEXITCODE and printed: $printed" }
		}
	} finally { Pop-Location }
	foreach ($smoke in @(@{ Script = 'smoke-lsp.ps1'; Parameter = @{ Server = Join-Path $root 'bin\camp-lsp.exe' } },
			@{ Script = 'smoke-dap.ps1'; Parameter = @{ Adapter = Join-Path $root 'bin\camp-dap.exe' } })) {
		$arguments = $smoke.Parameter
		# A smoke script throws when it fails; it sets no exit code.
		try { & (Join-Path $PSScriptRoot $smoke.Script) @arguments } catch { Write-Failure "$($smoke.Script) failed: $_" }
	}
} finally {
	Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue
}
if ($script:failures -ne 0) { [Console]::Error.WriteLine("test-release-archive: $script:failures check(s) failed for $package"); exit 1 }
Write-Output "test-release-archive: $package passed"
