# Installs beta from a fresh clone: builds the Release `campc` into bin\campc.exe and installs the standard
# library into lib\std, both below the repository root. Afterwards `bin\campc.exe` needs no environment
# variable: it finds `lib\std` beside its own `bin` directory.
#
# usage: tools\install.ps1 [-Bootstrap PATH]
#
# The bootstrap Release `campc` that builds beta is the first of these that is given:
#   1. the -Bootstrap argument;
#   2. the CAMP_BOOTSTRAP_TOOL environment variable;
#   3. `campc` on the path.
# It must report at least the minimum version recorded in tools\README.md ("Minimum bootstrap version").
param([string] $Bootstrap = '')
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$compilerBin = Join-Path $repoRoot 'projects/camp-compiler/bin'

# The minimum version, read from the one place that records it.
$readme = (Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'tools/README.md')) -replace '\s+', ' '
if ($readme -notmatch 'The minimum version is *`([^`]*)`') { throw 'install: cannot read the minimum bootstrap version from tools/README.md' }
$minimum = $Matches[1]

function Stop-Install([string] $Message, [bool] $ShowSearch) {
	[Console]::Error.WriteLine($Message)
	if ($ShowSearch) {
		$onPath = Get-Command campc -ErrorAction SilentlyContinue
		[Console]::Error.WriteLine('install: a bootstrap Release campc is needed to build beta. It is looked for in this order:')
		[Console]::Error.WriteLine('  1. the -Bootstrap argument:  ' + $(if ($Bootstrap) { $Bootstrap } else { 'not given' }))
		[Console]::Error.WriteLine('  2. CAMP_BOOTSTRAP_TOOL:      ' + $(if ($env:CAMP_BOOTSTRAP_TOOL) { $env:CAMP_BOOTSTRAP_TOOL } else { 'not set' }))
		[Console]::Error.WriteLine('  3. campc on the path:        ' + $(if ($onPath) { $onPath.Source } else { 'not found' }))
		[Console]::Error.WriteLine("The minimum version is $minimum.")
		[Console]::Error.WriteLine('usage: tools\install.ps1 [-Bootstrap PATH]')
	}
	exit 1
}

# --- find the bootstrap ---
$tool = ''
if ($Bootstrap) { $tool = $Bootstrap }
elseif ($env:CAMP_BOOTSTRAP_TOOL) { $tool = $env:CAMP_BOOTSTRAP_TOOL }
else {
	$onPath = Get-Command campc -ErrorAction SilentlyContinue
	if ($onPath) { $tool = $onPath.Source }
}
if (-not $tool) { Stop-Install '' $true }
if (-not (Test-Path -LiteralPath $tool -PathType Leaf)) { Stop-Install "install: $tool is not an executable file." $true }

# --- check its version ---
$ErrorActionPreference = 'Continue'
$found = ''
try { $found = (& $tool --version 2>$null | Select-Object -First 1) } catch { $found = '' }
$ErrorActionPreference = 'Stop'
if (-not $found -or $found -notmatch '^v\d') { Stop-Install "install: $tool did not report a version for --version (got: $found). It is not a bootstrap campc." $true }
$foundBase = ($found -split '\+')[0].TrimStart('v')
$minimumBase = ($minimum -split '\+')[0].TrimStart('v')
if ($found -ne $minimum) {
	if ($foundBase -eq $minimumBase) {
		[Console]::Error.WriteLine("install: note: $tool reports $found; the minimum is $minimum. The two builds of one version cannot be ordered, so it is accepted.")
	} else {
		$foundNumbers = [version](($foundBase -split '-')[0])
		$minimumNumbers = [version](($minimumBase -split '-')[0])
		if ($foundNumbers -lt $minimumNumbers) { Stop-Install "install: $tool reports $found, which is older than the minimum $minimum." $true }
	}
}
Write-Output "install: bootstrap $tool ($found)"

# --- build the Release campc ---
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-cli')
try { & $tool build camp-cli.campbuild --profile RELEASE; if ($LASTEXITCODE -ne 0) { throw "install: the Release build failed (exit $LASTEXITCODE)" } } finally { Pop-Location }
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/campc')
try { & $tool build campc.campbuild --profile RELEASE; if ($LASTEXITCODE -ne 0) { throw "install: the Release build failed (exit $LASTEXITCODE)" } } finally { Pop-Location }
$artifact = Get-ChildItem -LiteralPath $compilerBin -Directory |
	Where-Object { $_.Name -like '*_RELEASE' } |
	ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq 'campc.exe' -or $_.Name -eq 'campc' } } |
	Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if ($null -eq $artifact) { throw "install: the Release build did not produce a campc under $compilerBin" }
$name = $artifact.Name
New-Item -ItemType Directory -Force -Path (Join-Path $repoRoot 'bin') | Out-Null
Copy-Item -LiteralPath $artifact.FullName -Destination (Join-Path $repoRoot "bin/$name") -Force
# The installed compiler's identity for the build fingerprint is the commit it was built from, stamped beside it.
& (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler $artifact.FullName
Copy-Item -LiteralPath (Join-Path $artifact.DirectoryName 'campc.stamp') -Destination (Join-Path $repoRoot 'bin/campc.stamp') -Force
Write-Output "install: $(Join-Path $repoRoot "bin/$name")"

# --- install the standard library ---
# Sources, with the build files that name them, and the library built to one portable `std.wir`. The library is
# installed beside bin, where campc looks for it. The `.wir` names no target: the same file installs on every host.
$library = Join-Path $repoRoot 'projects/std-lib'
$staging = Join-Path $repoRoot 'lib/std.installing'
if (Test-Path -LiteralPath $staging) { Remove-Item -Recurse -Force -LiteralPath $staging }
New-Item -ItemType Directory -Force -Path $staging | Out-Null
foreach ($file in 'std-lib.campbuild', 'std-beta.campbuild', 'std-sync.stamp') { Copy-Item -LiteralPath (Join-Path $library $file) -Destination $staging }
foreach ($directory in 'src', 'tests') { Copy-Item -Recurse -LiteralPath (Join-Path $library $directory) -Destination $staging }
$savedHomeForLibrary = $env:CAMP_HOME
$env:CAMP_HOME = $null
Push-Location $staging
try {
	& (Join-Path $repoRoot "bin/$name") build std-lib.campbuild -o std.wir
	if ($LASTEXITCODE -ne 0) { throw "install: the installed campc could not build the standard library to std.wir (exit $LASTEXITCODE)" }
} finally {
	Pop-Location
	$env:CAMP_HOME = $savedHomeForLibrary
}
$installed = Join-Path $repoRoot 'lib/std'
if (Test-Path -LiteralPath $installed) { Remove-Item -Recurse -Force -LiteralPath $installed }
Move-Item -LiteralPath $staging -Destination $installed
Write-Output "install: $installed"

# --- check the result with no environment variable ---
$smoke = Join-Path ([System.IO.Path]::GetTempPath()) ('beta-install-' + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $smoke | Out-Null
$savedHome = $env:CAMP_HOME
$env:CAMP_HOME = $null
try {
	Set-Content -LiteralPath (Join-Path $smoke 'hello.campbuild') -Value "--artifact exec`n--name hello`nhello.camp`n" -NoNewline
	Set-Content -LiteralPath (Join-Path $smoke 'hello.camp') -Value "export int main()`n{`n`tConsole.writeLine(`"HELLO WORLD`");`n`treturn 0;`n}`n" -NoNewline
	$ErrorActionPreference = 'Continue'
	$output = & (Join-Path $repoRoot "bin/$name") run (Join-Path $smoke 'hello.campbuild') 2>&1 | Out-String
	$ErrorActionPreference = 'Stop'
	if ($output -notmatch 'HELLO WORLD') { throw "install: the installed campc did not run Hello World; run it by hand to see why: bin\$name run <project>.campbuild" }
} finally {
	$env:CAMP_HOME = $savedHome
	Remove-Item -Recurse -Force -LiteralPath $smoke -ErrorAction SilentlyContinue
}
Write-Output 'install: Hello World ran with no environment variables'
