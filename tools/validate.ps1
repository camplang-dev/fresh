$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
& (Join-Path $repoRoot 'tools/validate-plan.ps1')
& (Join-Path $repoRoot 'tools/validate-structure.sh')
& (Join-Path $repoRoot 'tools/validate-seeded-world.sh')
'{"result":"passed","role":"validate"}'
