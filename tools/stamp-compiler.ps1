# Writes `campc.stamp` beside the compiler named by -Compiler: the Fresh commit the compiler was built from, `+dirty`
# when the compiler's sources had uncommitted changes, and the byte size of the compiler file, on one line. A release
# version, given by the packaging script as -Release, is a third field.
# `--version` reads the commit and the release version. Build reuse independently hashes the compiler executable's bytes (module loading
# contract, section 9); a missing or changed stamp does not affect that identity. The size remains provenance.
param([Parameter(Mandatory = $true)] [string] $Compiler, [string] $Release = '')
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$commit = ''
try { $commit = (& git -C $repoRoot rev-parse HEAD 2>$null | Out-String).Trim() } catch { $commit = '' }
if ([string]::IsNullOrEmpty($commit) -or $LASTEXITCODE -ne 0) {
	$commit = 'unknown'
} else {
	$changes = (& git -C $repoRoot status --porcelain -- projects/camp-compiler projects/wstn-waystone 2>$null | Out-String).Trim()
	if (-not [string]::IsNullOrEmpty($changes)) { $commit = "$commit+dirty" }
}
$size = (Get-Item -LiteralPath $Compiler).Length
$stamp = Join-Path (Split-Path -Parent $Compiler) 'campc.stamp'
$line = "$commit $size"
if ($Release) { $line = "$line $($Release -replace '^v', '')" }
[System.IO.File]::WriteAllText($stamp, "$line`n", (New-Object System.Text.UTF8Encoding($false)))
