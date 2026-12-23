# Installs beta from a fresh clone: finds and checks the bootstrap compiler, then runs build-release.ps1, which builds the
# Release `campc` into bin\campc.exe and the standard library image into lib\std\std.wir, both below the repository
# root. Afterwards `bin\campc.exe` needs no environment variable: it finds `lib\std\std.wir` beside its own `bin` directory.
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
if (-not $found -or $found -notmatch '^v?\d') { Stop-Install "install: $tool did not report a version for --version (got: $found). It is not a bootstrap campc." $true }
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

# --- build and install ---
# build-release.ps1 builds the Release campc and the standard library image, checks them, and installs bin\campc.exe,
# bin\campc.stamp and lib\std\std.wir. It refuses a tree with uncommitted changes under projects/ or tools/.
$env:CAMP_BOOTSTRAP_TOOL = $tool
& (Join-Path $PSScriptRoot 'build-release.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
