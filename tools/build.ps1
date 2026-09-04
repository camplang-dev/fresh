param([switch] $Plan, [switch] $All)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ($Plan) { 'camp-core'; 'camp-build'; 'camp-workspace'; 'camp-service'; 'wstn-core'; exit 0 }
if ([string]::IsNullOrEmpty($env:CAMP_BOOTSTRAP_TOOL)) { throw 'set CAMP_BOOTSTRAP_TOOL' }
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-core'); & $env:CAMP_BOOTSTRAP_TOOL build camp-core.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-build'); & $env:CAMP_BOOTSTRAP_TOOL build camp-build.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-workspace'); & $env:CAMP_BOOTSTRAP_TOOL build camp-workspace.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-service'); & $env:CAMP_BOOTSTRAP_TOOL build camp-service.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-core'); & $env:CAMP_BOOTSTRAP_TOOL build wstn-core.campbuild; Pop-Location
'{"result":"passed","modules":["camp-core","camp-build","camp-workspace","camp-service","wstn-core"]}'
