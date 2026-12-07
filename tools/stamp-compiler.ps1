# Writes `campc.stamp` beside the compiler named by -Compiler: the Fresh commit the compiler was built from, `+dirty`
# when the compiler's sources had uncommitted changes, and the byte size of the compiler file, on one line.
# `--version` reads the commit. Build reuse independently hashes the compiler executable's bytes (module loading
# contract, section 9); a missing or changed stamp does not affect that identity. The size remains provenance.
param([Parameter(Mandatory = $true)] [string] $Compiler)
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
[System.IO.File]::WriteAllText($stamp, "$commit $size`n", (New-Object System.Text.UTF8Encoding($false)))
