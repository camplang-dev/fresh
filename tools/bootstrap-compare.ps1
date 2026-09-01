param([string] $Tool = $env:CAMP_BOOTSTRAP_TOOL)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
& (Join-Path $repoRoot 'tools/bootstrap.ps1') -Verify -Tool $Tool
'{"result":"passed","role":"bootstrap-compare"}'
