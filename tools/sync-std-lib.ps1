# PowerShell twin of sync-std-lib.sh: keeps beta's standard-library copy (projects/std-lib)
# byte-identical to the shared set of a bootstrap installation's library and records a stamp.
#
#   (default)  update: copy the shared set from the source and write the stamp.
#   -Check     compare the source with the target and the stamp; change nothing.
#   -Verify    compare the target with its stamp only; needs no bootstrap installation.
#   -Source    library directory holding std.campbuild, src and tests. Default: lib/std of the
#              installation containing CAMP_BOOTSTRAP_TOOL (<root>/bin/campc).
#   -Target    beta's copy. Default: projects/std-lib.
#   -Version   bootstrap version text for the stamp. Default: `campc --version`.
#
# The shared set is the main build file (std.campbuild, held here as std-lib.campbuild), src and tests.
# Bootstrap-only files (std-bootstrap.campbuild, native) are never copied; std-beta.campbuild and the
# README are beta's own. src and tests belong to the synchronization.
# Exit status: 0 success or no difference, 1 a difference or failed verification, 2 misuse or missing input.
param(
	[switch] $Check,
	[switch] $Verify,
	[string] $Source = '',
	[string] $Target = '',
	[string] $Version = ''
)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrEmpty($Target)) { $Target = Join-Path $repoRoot 'projects/std-lib' }
$stampName = 'std-sync.stamp'

function Stop-Sync([string] $Message, [int] $Code = 2) {
	[Console]::Error.WriteLine($Message)
	exit $Code
}

function Get-FileSha([string] $Path) {
	return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

# Returns a sorted hashtable-like list of path/hash pairs (paths use forward slashes).
function Get-Manifest([string] $Dir, [string] $Main) {
	$entries = @{}
	$mainPath = Join-Path $Dir $Main
	if (Test-Path -LiteralPath $mainPath -PathType Leaf) { $entries['std-lib.campbuild'] = Get-FileSha $mainPath }
	foreach ($sub in @('src', 'tests')) {
		$subPath = Join-Path $Dir $sub
		if (Test-Path -LiteralPath $subPath -PathType Container) {
			$prefix = (Resolve-Path -LiteralPath $Dir).Path.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
			Get-ChildItem -LiteralPath $subPath -Recurse -File -Force | ForEach-Object {
				$relative = $_.FullName.Substring($prefix.Length).Replace('\', '/')
				$entries[$relative] = Get-FileSha $_.FullName
			}
		}
	}
	return $entries
}

function Get-SortedKeys($Table) {
	$keys = [string[]] @($Table.Keys)
	[Array]::Sort($keys, [StringComparer]::Ordinal)
	return $keys
}

# Writes one STDSYNC010, 011 or 012 line per difference and nothing else, so a caller collects the lines with
# `@(Compare-Manifests ...)`, prints them, and takes the status from their count. A status returned beside the lines
# would be collected with them and the lines would never reach the output.
function Compare-Manifests($Left, $Right, [string] $LeftLabel, [string] $RightLabel) {
	foreach ($path in (Get-SortedKeys $Left)) {
		if (-not $Right.ContainsKey($path)) { "STDSYNC010 missing-in-$RightLabel $path" }
		elseif ($Left[$path] -ne $Right[$path]) { "STDSYNC012 differs $path ($LeftLabel vs $RightLabel)" }
	}
	foreach ($path in (Get-SortedKeys $Right)) {
		if (-not $Left.ContainsKey($path)) { "STDSYNC011 extra-in-$RightLabel $path" }
	}
}

function Read-StampManifest([string] $Stamp) {
	$entries = @{}
	foreach ($line in [IO.File]::ReadAllLines($Stamp)) {
		if ($line.StartsWith('#') -or $line.StartsWith('bootstrap-version ')) { continue }
		$parts = $line -split '  ', 2
		if ($parts.Count -eq 2) { $entries[$parts[1]] = $parts[0] }
	}
	return $entries
}

function Get-StampText($Manifest, [string] $VersionText) {
	$lines = @('# Standard-library synchronization stamp, written by tools/sync-std-lib.sh. Do not edit.', "bootstrap-version $VersionText")
	foreach ($path in (Get-SortedKeys $Manifest)) { $lines += ('{0}  {1}' -f $Manifest[$path], $path) }
	return (($lines -join "`n") + "`n")
}

if (-not (Test-Path -LiteralPath $Target -PathType Container)) { Stop-Sync "STDSYNC001 missing-target $Target" }
$stampFile = Join-Path $Target $stampName

if ($Verify) {
	if (-not (Test-Path -LiteralPath $stampFile -PathType Leaf)) { Stop-Sync "STDSYNC002 missing-stamp $stampName" 1 }
	$differences = @(Compare-Manifests (Read-StampManifest $stampFile) (Get-Manifest $Target 'std-lib.campbuild') 'stamp' 'copy')
	$status = 0
	if ($differences.Count -gt 0) { $differences; $status = 1 }
	if ($status -eq 0) { 'std-lib synchronization stamp: passed' }
	exit $status
}

if ([string]::IsNullOrEmpty($Source)) {
	if ([string]::IsNullOrEmpty($env:CAMP_BOOTSTRAP_TOOL)) { Stop-Sync 'STDSYNC003 no-source: pass -Source or set CAMP_BOOTSTRAP_TOOL' }
	$toolDir = Split-Path -Parent (Resolve-Path -LiteralPath $env:CAMP_BOOTSTRAP_TOOL).Path
	$Source = Join-Path (Split-Path -Parent $toolDir) 'lib/std'
}
if (-not (Test-Path -LiteralPath $Source -PathType Container)) { Stop-Sync "STDSYNC004 missing-source $Source" }
if (-not (Test-Path -LiteralPath (Join-Path $Source 'std.campbuild') -PathType Leaf)) { Stop-Sync "STDSYNC005 missing-source-build-file $(Join-Path $Source 'std.campbuild')" }
if (-not (Test-Path -LiteralPath (Join-Path $Source 'src') -PathType Container)) { Stop-Sync "STDSYNC006 missing-source-src $(Join-Path $Source 'src')" }

if ([string]::IsNullOrEmpty($Version)) {
	if ([string]::IsNullOrEmpty($env:CAMP_BOOTSTRAP_TOOL)) { Stop-Sync 'STDSYNC007 no-version: pass -Version or set CAMP_BOOTSTRAP_TOOL' }
	$Version = (& $env:CAMP_BOOTSTRAP_TOOL --version | Select-Object -First 1).Trim()
}

$sourceManifest = Get-Manifest $Source 'std.campbuild'
$expectedStamp = Get-StampText $sourceManifest $Version

if ($Check) {
	$differences = @(Compare-Manifests $sourceManifest (Get-Manifest $Target 'std-lib.campbuild') 'source' 'copy')
	$status = 0
	if ($differences.Count -gt 0) { $differences; $status = 1 }
	if (Test-Path -LiteralPath $stampFile -PathType Leaf) {
		if ([IO.File]::ReadAllText($stampFile) -ne $expectedStamp) { "STDSYNC013 stamp-differs $stampName"; $status = 1 }
	} else { "STDSYNC002 missing-stamp $stampName"; $status = 1 }
	if ($status -eq 0) { "std-lib is synchronized with $Source" }
	exit $status
}

# Update: replace src and tests contents, copy the main build file, write the stamp.
foreach ($sub in @('src', 'tests')) {
	$subPath = Join-Path $Target $sub
	New-Item -ItemType Directory -Force -Path $subPath | Out-Null
	$prefix = (Resolve-Path -LiteralPath $Target).Path.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
	Get-ChildItem -LiteralPath $subPath -Recurse -File -Force | ForEach-Object {
		$relative = $_.FullName.Substring($prefix.Length).Replace('\', '/')
		if (-not $sourceManifest.ContainsKey($relative)) { Remove-Item -LiteralPath $_.FullName -Force }
	}
	Get-ChildItem -LiteralPath $subPath -Recurse -Directory -Force | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object {
		if (-not (Get-ChildItem -LiteralPath $_.FullName -Force)) { Remove-Item -LiteralPath $_.FullName -Force }
	}
}
foreach ($relative in $sourceManifest.Keys) {
	if ($relative -eq 'std-lib.campbuild') {
		Copy-Item -LiteralPath (Join-Path $Source 'std.campbuild') -Destination (Join-Path $Target 'std-lib.campbuild') -Force
	} else {
		$destination = Join-Path $Target $relative
		New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
		Copy-Item -LiteralPath (Join-Path $Source $relative) -Destination $destination -Force
	}
}
[IO.File]::WriteAllText($stampFile, $expectedStamp, (New-Object Text.UTF8Encoding($false)))
"std-lib synchronized: $($sourceManifest.Count) files, $Version"
