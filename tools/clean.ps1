param([switch] $DryRun)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$roots = @((Join-Path $repoRoot 'projects/camp-compiler/bin'), (Join-Path $repoRoot 'projects/wstn-waystone/bin'))
foreach ($root in $roots) {
	if ($DryRun) { $root; continue }
	if (Test-Path $root) { Move-Item $root (Join-Path $repoRoot ('tmp/clean-' + (Split-Path (Split-Path $root -Parent) -Leaf) + '-' + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds())) }
}
'{"result":"passed","role":"clean"}'
