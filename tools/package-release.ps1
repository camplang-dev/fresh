# The Windows twin of package-release.sh: builds the Windows x64 release tools twice with build-release.ps1, first a
# `campc` with the build compiler and then the tools with that `campc`, so that every release is built by itself. Only
# the second build is checked and packaged. It then builds the x86
# tools with them, and writes one .zip for each, its SHA-256 file, the portable campc.wir and checksums.txt into the
# output folder.
#
#   tools\package-release.ps1 -Version v0.16.0 [-Arch x64|x86|all] [-OutputDir DIR] [-SkipBuild]
#   tools\package-release.ps1 -Checksums DIR
#
# -SkipBuild packages the tools that build-release.ps1 has installed from this commit. -Checksums only rewrites
# DIR\checksums.txt, for a folder that gathers the archives of several hosts. tools\test-release-archive.ps1 checks an
# archive.
param(
	[string] $Version = '',
	[ValidateSet('x64', 'x86', 'all')] [string] $Arch = 'all',
	[string] $OutputDir = '',
	[switch] $SkipBuild,
	[string] $Checksums = ''
)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-Sha256([string] $Path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant() }

# The release's files in a folder: the archives and the portable image.
function Write-Checksums([string] $Folder) {
	$lines = Get-ChildItem -LiteralPath $Folder -File |
		Where-Object { $_.Name -like 'camp-*.tar.gz' -or $_.Name -like 'camp-*.zip' -or $_.Name -eq 'campc.wir' } |
		Sort-Object Name | ForEach-Object { "$(Get-Sha256 $_.FullName)  $($_.Name)`n" }
	[System.IO.File]::WriteAllText((Join-Path $Folder 'checksums.txt'), -join $lines, $utf8)
	Write-Output "package-release: $(Join-Path $Folder 'checksums.txt')"
}

if ($Checksums) { Write-Checksums (Resolve-Path -LiteralPath $Checksums).Path; exit 0 }
if ($Version -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$') { throw "package-release: -Version must be the release's tag, such as v0.16.0" }

$commit = (& git -C $repoRoot rev-parse HEAD | Out-String).Trim()
if ($LASTEXITCODE -ne 0) { throw "package-release: $repoRoot is not a git checkout, so a release could not name its commit" }
if ((& git -C $repoRoot status --porcelain -- projects tools extras | Out-String).Trim()) { throw 'package-release: the tree has uncommitted changes under projects/, tools/ or extras/' }
if (-not $OutputDir) { $OutputDir = Join-Path $repoRoot 'tmp\package-release\out' }
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$OutputDir = (Resolve-Path -LiteralPath $OutputDir).Path

if (-not $SkipBuild) {
	$first = Join-Path $repoRoot 'tmp\package-release\first'
	if (Test-Path -LiteralPath $first) { Remove-Item -Recurse -Force -LiteralPath $first }
	& (Join-Path $PSScriptRoot 'build-release.ps1') -ToolOnly $first
	$firstCampc = Join-Path $first 'bin\campc.exe'
	if (-not (Test-Path -LiteralPath $firstCampc -PathType Leaf)) { throw 'package-release: the first build produced no campc' }
	# The second build starts from nothing, so that no output of the first is taken for its own: not the tools, and not
	# the camp and waystone libraries under bin\lib, which hold most of the compiler.
	foreach ($outputs in 'camp-compiler\bin', 'camp-compiler\bin\lib', 'wstn-waystone\bin', 'wstn-waystone\bin\lib') {
		$path = Join-Path $repoRoot "projects\$outputs"
		if (Test-Path -LiteralPath $path) {
			Get-ChildItem -LiteralPath $path -Directory -Filter '*_RELEASE' | Remove-Item -Recurse -Force
		}
	}
	$buildTool = $env:CAMP_BOOTSTRAP_TOOL
	try {
		$env:CAMP_BOOTSTRAP_TOOL = $firstCampc
		& (Join-Path $PSScriptRoot 'build-release.ps1')
	} finally { $env:CAMP_BOOTSTRAP_TOOL = $buildTool }
	Remove-Item -Recurse -Force -LiteralPath $first
}
$campc = Join-Path $repoRoot 'bin\campc.exe'
if (-not (Test-Path -LiteralPath $campc -PathType Leaf)) { throw 'package-release: no bin\campc.exe; run without -SkipBuild' }
$installed = ((Get-Content -LiteralPath (Join-Path $repoRoot 'bin\campc.stamp') -TotalCount 1) -split ' ')[0]
if ($installed -ne $commit) { throw "package-release: bin\campc.exe was built from $installed, not $commit; run without -SkipBuild" }

$modules = Join-Path $repoRoot 'projects\camp-compiler\modules'
$compilerBin = Join-Path $repoRoot 'projects\camp-compiler\bin'
. (Join-Path $PSScriptRoot 'camp-runtime.ps1')
$work = Join-Path $repoRoot 'tmp\package-release\stage'
$env:CAMP_HOME = $null

function Invoke-In([string] $Directory, [scriptblock] $Block, [string] $What) {
	Push-Location $Directory
	try { & $Block; if ($LASTEXITCODE -ne 0) { throw "package-release: $What failed (exit $LASTEXITCODE)" } } finally { Pop-Location }
}

# Copies the .pdb of $Name from the first of the folders that has one. It lies beside its binary and names the functions
# in a crash report.
function Copy-Symbols([string[]] $From, [string] $Name, [string] $To) {
	foreach ($folder in $From) {
		$symbols = Join-Path $folder "$Name.pdb"
		if (Test-Path -LiteralPath $symbols -PathType Leaf) { Copy-Item -LiteralPath $symbols -Destination $To; return }
	}
}

# Builds the three tools of another architecture with the installed compiler, and puts them and their standard library
# below $Layout.
function Build-Cross([string] $Layout, [string] $CrossArch) {
	Remove-CopiedCampRuntime $compilerBin 'RELEASE'
	foreach ($module in 'campc', 'camp-lsp-main', 'camp-dap-main') {
		Write-Host "package-release: Release $module for win-$CrossArch"
		Invoke-In (Join-Path $modules $module) { & $campc build "$module.campbuild" --target "msvc-windows-$CrossArch" --profile RELEASE | Out-Host } "the win-$CrossArch build of $module"
	}
	foreach ($name in 'campc.exe', 'camp-lsp.exe', 'camp-dap.exe') {
		$artifact = Get-ChildItem -LiteralPath $compilerBin -Directory | Where-Object { $_.Name -like "*-windows-${CrossArch}_RELEASE" } |
			ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq $name } } | Select-Object -First 1
		if ($null -eq $artifact) { throw "package-release: the win-$CrossArch build produced no $name" }
		Copy-Item -LiteralPath $artifact.FullName -Destination (Join-Path $Layout "bin\$name")
		Copy-Symbols $artifact.DirectoryName ([System.IO.Path]::GetFileNameWithoutExtension($name)) (Join-Path $Layout 'bin')
		if ($name -eq 'campc.exe') {
			Copy-CampRuntime $repoRoot $artifact (Join-Path $Layout 'bin')
			$libraries = "bin\lib\$($artifact.Directory.Name -replace '_RELEASE$', '_shared_RELEASE')"
			Copy-Symbols $artifact.DirectoryName, (Join-Path $repoRoot "projects\camp-compiler\$libraries") 'camp' (Join-Path $Layout 'bin')
			Copy-Symbols $artifact.DirectoryName, (Join-Path $repoRoot "projects\wstn-waystone\$libraries") 'waystone' (Join-Path $Layout 'bin')
		}
	}
	Write-Host "package-release: standard library image for win-$CrossArch"
	Invoke-In (Join-Path $repoRoot 'projects\std-lib') { & (Join-Path $Layout 'bin\campc.exe') build std-lib.campbuild -o (Join-Path $Layout 'lib\std\std.wir') | Out-Host } "the win-$CrossArch standard library build"
}

# A zip whose entries are named with `/`, so that it unpacks the same on every host.
function New-Zip([string] $Root, [string] $Folder, [string] $Archive) {
	Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
	$zip = [System.IO.Compression.ZipFile]::Open($Archive, [System.IO.Compression.ZipArchiveMode]::Create)
	try {
		foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root $Folder) -Recurse -File -Force | Sort-Object FullName) {
			$entry = $file.FullName.Substring($Root.Length + 1).Replace('\', '/')
			$null = [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entry)
		}
	} finally { $zip.Dispose() }
}

$arches = if ($Arch -eq 'all') { 'x64', 'x86' } else { , $Arch }
foreach ($current in $arches) {
	$package = "camp-$Version-win-$current"
	$layout = Join-Path $work $package
	if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work }
	New-Item -ItemType Directory -Force -Path (Join-Path $layout 'bin'), (Join-Path $layout 'lib\std'), (Join-Path $layout 'extras') | Out-Null
	if ($current -eq 'x64') {
		foreach ($name in 'campc.exe', 'camp-lsp.exe', 'camp-dap.exe', 'camp.dll', 'waystone.dll') {
			Copy-Item -LiteralPath (Join-Path $repoRoot "bin\$name") -Destination (Join-Path $layout "bin\$name")
		}
		foreach ($name in 'campc', 'camp-lsp', 'camp-dap', 'camp', 'waystone') {
			Copy-Symbols (Join-Path $repoRoot 'bin') $name (Join-Path $layout 'bin')
		}
		Copy-Item -LiteralPath (Join-Path $repoRoot 'lib\std\std.wir') -Destination (Join-Path $layout 'lib\std\std.wir')
	} else {
		Build-Cross $layout $current
	}
	& (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler (Join-Path $layout 'bin\campc.exe') -Release $Version
	Copy-Item -LiteralPath (Join-Path $repoRoot 'extras\editors') -Destination (Join-Path $layout 'extras\editors') -Recurse
	Copy-Item -LiteralPath (Join-Path $repoRoot 'extras\addpath.cmd') -Destination (Join-Path $layout 'extras\addpath.cmd')
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'release-readme.md') -Destination (Join-Path $layout 'README.md')
	Copy-Item -LiteralPath (Join-Path $repoRoot 'LICENSE') -Destination (Join-Path $layout 'LICENSE')
	Copy-Item -LiteralPath (Join-Path $repoRoot 'TRADEMARKS.md') -Destination (Join-Path $layout 'TRADEMARKS.md')
	[System.IO.File]::WriteAllText((Join-Path $layout 'VERSION'), "$Version`n$commit`nwin-$current`n", $utf8)
	$archive = Join-Path $OutputDir "$package.zip"
	if (Test-Path -LiteralPath $archive) { Remove-Item -Force -LiteralPath $archive }
	New-Zip $work $package $archive
	[System.IO.File]::WriteAllText("$archive.sha256", "$(Get-Sha256 $archive)  $package.zip`n", $utf8)
	Write-Output "package-release: $archive"
}
# The portable image of the compiler is the same for every target.
Write-Output 'package-release: portable campc.wir'
# It is built apart, so that the build's own side files stay out of the release.
if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work }
New-Item -ItemType Directory -Force -Path $work | Out-Null
Invoke-In (Join-Path $modules 'campc') { & $campc build campc.campbuild --profile RELEASE -o (Join-Path $work 'campc.wir') } 'the portable campc.wir build'
Copy-Item -LiteralPath (Join-Path $work 'campc.wir') -Destination (Join-Path $OutputDir 'campc.wir') -Force
Remove-Item -Recurse -Force -LiteralPath $work
Write-Checksums $OutputDir
