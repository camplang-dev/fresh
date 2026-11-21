# Writes `campc.stamp` beside the compiler named by -Compiler: the beta commit the compiler was built from, `+dirty`
# when the compiler's sources had uncommitted changes, and the byte size of the compiler file, on one line.
# The compiler reads the stamp for its identity in a build fingerprint (module loading contract, section 9). A compiler
# with no stamp, a `+dirty` stamp, or a size that does not match the file is of unknown identity, so a project `.wir` is
# never reused with it. The size catches a compiler rebuilt by hand after the stamp was written.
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
