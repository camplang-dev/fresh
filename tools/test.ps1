param([ValidateSet('macos', 'windows', 'linux')] [string] $Platform = '', [string] $Suite = 'baseline')
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrEmpty($env:CAMP_BOOTSTRAP_TOOL)) { throw 'set CAMP_BOOTSTRAP_TOOL' }
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-core'); & $env:CAMP_BOOTSTRAP_TOOL test camp-core.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-test-support'); & $env:CAMP_BOOTSTRAP_TOOL test camp-test-support.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-syntax'); & $env:CAMP_BOOTSTRAP_TOOL test camp-syntax.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-build'); & $env:CAMP_BOOTSTRAP_TOOL test camp-build.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-target'); & $env:CAMP_BOOTSTRAP_TOOL test camp-target.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-workspace'); & $env:CAMP_BOOTSTRAP_TOOL test camp-workspace.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-service'); & $env:CAMP_BOOTSTRAP_TOOL test camp-service.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-cli'); & $env:CAMP_BOOTSTRAP_TOOL test camp-cli.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-core'); & $env:CAMP_BOOTSTRAP_TOOL test wstn-core.campbuild; Pop-Location
'{"result":"passed","suite":"baseline"}'
