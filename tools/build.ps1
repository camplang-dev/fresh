param([switch] $Plan, [switch] $All)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ($Plan) { 'camp-core'; 'camp-syntax'; 'camp-build'; 'camp-target'; 'camp-workspace'; 'camp-service'; 'camp-cli'; 'wstn-core'; exit 0 }
if ([string]::IsNullOrEmpty($env:CAMP_BOOTSTRAP_TOOL)) { throw 'set CAMP_BOOTSTRAP_TOOL' }
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-core'); & $env:CAMP_BOOTSTRAP_TOOL build camp-core.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-syntax'); & $env:CAMP_BOOTSTRAP_TOOL build camp-syntax.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-build'); & $env:CAMP_BOOTSTRAP_TOOL build camp-build.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-target'); & $env:CAMP_BOOTSTRAP_TOOL build camp-target.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-workspace'); & $env:CAMP_BOOTSTRAP_TOOL build camp-workspace.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-service'); & $env:CAMP_BOOTSTRAP_TOOL build camp-service.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-cli'); & $env:CAMP_BOOTSTRAP_TOOL build camp-cli.campbuild; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/campc'); & $env:CAMP_BOOTSTRAP_TOOL build campc.campbuild; Pop-Location
# The Release profile too, so the Release binary that install.ps1 uses is never older than the source.
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-cli'); & $env:CAMP_BOOTSTRAP_TOOL build camp-cli.campbuild --profile RELEASE; Pop-Location
Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/campc'); & $env:CAMP_BOOTSTRAP_TOOL build campc.campbuild --profile RELEASE; Pop-Location
$compilerBin = Join-Path $repoRoot 'projects/camp-compiler/bin'
$compilerArtifact = Get-ChildItem -LiteralPath $compilerBin -Recurse -File |
	Where-Object {
		($_.Name -eq 'campc' -or $_.Name -eq 'campc.exe') -and
		$_.DirectoryName -ne $compilerBin -and
		$_.FullName -notmatch '_TEST|_COVER'
	} |
	Sort-Object LastWriteTimeUtc -Descending |
	Select-Object -First 1
if ($null -eq $compilerArtifact) { throw 'campc product artifact was not emitted' }
Copy-Item -LiteralPath $compilerArtifact.FullName -Destination (Join-Path $compilerBin $compilerArtifact.Name) -Force
# The compiler's identity for the build fingerprint (module loading contract section 9): the commit it was built
# from, beside each compiler as `campc.stamp`. See stamp-compiler.ps1.
Get-ChildItem -LiteralPath $compilerBin -Recurse -File |
	Where-Object { $_.Name -eq 'campc' -or $_.Name -eq 'campc.exe' } |
	ForEach-Object { & (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler $_.FullName }
Push-Location (Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-core'); & $env:CAMP_BOOTSTRAP_TOOL build wstn-core.campbuild; Pop-Location
'{"result":"passed","modules":["camp-core","camp-syntax","camp-build","camp-target","camp-workspace","camp-service","camp-cli","wstn-core"]}'
