# The PowerShell twin of build-release.sh: promotes the working tree to the installed release. It builds the Release
# `campc` with the build compiler and the standard library image with it, checks that nothing is newly broken, and
# only then replaces bin\campc.exe, bin\campc.stamp, the Camp and Waystone runtime libraries, lib\std\std.wir, the language server bin\camp-lsp.exe and the debug adapter bin\camp-dap.exe below the
# repository root. The Release camp-lsp must pass tools\smoke-lsp.ps1 over real pipes before it is installed. It refuses a tree
# with uncommitted changes under projects/ or tools/. The build compiler (TESTING.md section 7) is the first of CAMP_BOOTSTRAP_TOOL, the first line
# of local/bootstrap-tool, and campc on the path.
#
# -ToolOnly DIR installs nothing and checks nothing: it builds only `campc` and the standard library image, into DIR\bin
# and DIR\lib\std. package-release.ps1 uses that compiler to build the tools it packages.
param([string] $ToolOnly = '')
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
# Under -Stop a native command's stderr text raises, so a tree that is not a git checkout needs the try.
try { $null = & git -C $repoRoot rev-parse --git-dir 2>$null } catch { }
if ($LASTEXITCODE -eq 0) {
	$dirty = (& git -C $repoRoot status --porcelain -- projects tools | Out-String).Trim()
	if ($dirty) {
		[Console]::Error.WriteLine('build-release: the tree has uncommitted changes under projects/ or tools/; commit or stash them first, so the release stamp names a commit:')
		[Console]::Error.WriteLine($dirty)
		exit 1
	}
}
$tool = $env:CAMP_BOOTSTRAP_TOOL
$localTool = Join-Path $repoRoot 'local/bootstrap-tool'
if (-not $tool -and (Test-Path $localTool)) { $tool = (Get-Content $localTool -TotalCount 1) }
if (-not $tool) { $found = Get-Command campc -ErrorAction SilentlyContinue; if ($found) { $tool = $found.Source } }
if (-not $tool -or -not (Test-Path -LiteralPath $tool -PathType Leaf)) { throw 'build-release: no build compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool; TESTING.md section 7)' }
. (Join-Path $PSScriptRoot 'native-target.ps1')
$target = @(Get-NativeTargetOptions $tool)
$modules = Join-Path $repoRoot 'projects/camp-compiler/modules'
$compilerBin = Join-Path $repoRoot 'projects/camp-compiler/bin'
$savedHome = $env:CAMP_HOME
$env:CAMP_HOME = $null
. (Join-Path $PSScriptRoot 'camp-runtime.ps1')
Remove-CopiedCampRuntime $compilerBin 'RELEASE'

function Invoke-In([string] $Directory, [scriptblock] $Block, [string] $What) {
	Push-Location $Directory
	try { & $Block; if ($LASTEXITCODE -ne 0) { throw "build-release: $What failed (exit $LASTEXITCODE)" } } finally { Pop-Location }
}

try {
	Write-Output 'build-release: Release campc'
	Invoke-In (Join-Path $modules 'campc') { & $tool build campc.campbuild @target --profile RELEASE } 'the campc Release build'
	$artifact = Get-ChildItem -LiteralPath $compilerBin -Directory | Where-Object { $_.Name -like '*_RELEASE' } |
		ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq 'campc.exe' -or $_.Name -eq 'campc' } } |
		Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
	if ($null -eq $artifact) { throw "build-release: the Release build did not produce a campc under $compilerBin" }
	$name = $artifact.Name
	& (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler $artifact.FullName

	if ($ToolOnly) {
		if (Test-Path -LiteralPath $ToolOnly) { Remove-Item -Recurse -Force -LiteralPath $ToolOnly }
		New-Item -ItemType Directory -Force -Path (Join-Path $ToolOnly 'bin'), (Join-Path $ToolOnly 'lib/std') | Out-Null
		$ToolOnly = (Resolve-Path -LiteralPath $ToolOnly).Path
		Copy-CampRuntime $repoRoot $artifact (Join-Path $ToolOnly 'bin')
		Copy-Item -LiteralPath $artifact.FullName -Destination (Join-Path $ToolOnly "bin/$name")
		Copy-Item -LiteralPath (Join-Path $artifact.DirectoryName 'campc.stamp') -Destination (Join-Path $ToolOnly 'bin/campc.stamp')
		Write-Output 'build-release: standard library image'
		Invoke-In (Join-Path $repoRoot 'projects/std-lib') { & (Join-Path $ToolOnly "bin/$name") build std-lib.campbuild -o (Join-Path $ToolOnly 'lib/std/std.wir') } 'the standard library build'
		Write-Output "build-release: $(Join-Path $ToolOnly "bin/$name")"
		return
	}

	Write-Output 'build-release: Release camp-lsp'
	Invoke-In (Join-Path $modules 'camp-lsp-main') { & $tool build camp-lsp-main.campbuild @target --profile RELEASE } 'the camp-lsp Release build'
	$lspArtifact = Get-ChildItem -LiteralPath $compilerBin -Directory | Where-Object { $_.Name -like '*_RELEASE' } |
		ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq 'camp-lsp.exe' -or $_.Name -eq 'camp-lsp' } } |
		Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
	if ($null -eq $lspArtifact) { throw "build-release: the Release build did not produce a camp-lsp under $compilerBin" }
	$lspName = $lspArtifact.Name

	Write-Output 'build-release: Release camp-dap'
	Invoke-In (Join-Path $modules 'camp-dap-main') { & $tool build camp-dap-main.campbuild @target --profile RELEASE } 'the camp-dap Release build'
	$dapArtifact = Get-ChildItem -LiteralPath $compilerBin -Directory | Where-Object { $_.Name -like '*_RELEASE' } |
		ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq 'camp-dap.exe' -or $_.Name -eq 'camp-dap' } } |
		Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
	if ($null -eq $dapArtifact) { throw "build-release: the Release build did not produce a camp-dap under $compilerBin" }
	$dapName = $dapArtifact.Name

	$staging = Join-Path $repoRoot 'tmp/build-release/staging'
	if (Test-Path -LiteralPath $staging) { Remove-Item -Recurse -Force -LiteralPath $staging }
	New-Item -ItemType Directory -Force -Path (Join-Path $staging 'bin'), (Join-Path $staging 'lib/std') | Out-Null
	Copy-CampRuntime $repoRoot $artifact (Join-Path $staging 'bin')
	Copy-Item -LiteralPath $artifact.FullName -Destination (Join-Path $staging "bin/$name")
	Copy-Item -LiteralPath (Join-Path $artifact.DirectoryName 'campc.stamp') -Destination (Join-Path $staging 'bin/campc.stamp')
	Copy-Item -LiteralPath $lspArtifact.FullName -Destination (Join-Path $staging "bin/$lspName")
	Copy-Item -LiteralPath $dapArtifact.FullName -Destination (Join-Path $staging "bin/$dapName")
	Copy-CampSymbols $artifact.FullName, $lspArtifact.FullName, $dapArtifact.FullName (Join-Path $staging 'bin')
	$staged = Join-Path $staging "bin/$name"
	Write-Output 'build-release: standard library image'
	Invoke-In (Join-Path $repoRoot 'projects/std-lib') { & $staged build std-lib.campbuild -o (Join-Path $staging 'lib/std/std.wir') } 'the standard library build'

	$check = Join-Path $repoRoot 'tmp/build-release/check'
	if (Test-Path -LiteralPath $check) { Remove-Item -Recurse -Force -LiteralPath $check }
	New-Item -ItemType Directory -Force -Path $check | Out-Null
	Set-Content -LiteralPath (Join-Path $check 'hello.campbuild') -Value "--artifact exec`n--name hello`nhello.camp`n" -NoNewline
	Set-Content -LiteralPath (Join-Path $check 'hello.camp') -Value "export int main()`n{`n`tConsole.writeLine(`"HELLO WORLD`");`n`treturn 0;`n}`n" -NoNewline
	Set-Content -LiteralPath (Join-Path $check 'listint.campbuild') -Value "--artifact exec`n--name listint`nlistint.camp`n" -NoNewline
	Set-Content -LiteralPath (Join-Path $check 'listint.camp') -Value "export int main()`n{`n`tList<int>* values = new List<int>() finally delete;`n`tvalues.add(40);`n`tvalues.add(2);`n`treturn values.getItem(0) + values.getItem(1);`n}`n" -NoNewline
	$ErrorActionPreference = 'Continue'
	$hello = & $staged run (Join-Path $check 'hello.campbuild') 2>&1 | Out-String
	if ($hello -notmatch 'HELLO WORLD') { throw 'build-release: the staged campc did not run Hello World; nothing was installed' }
	& $staged run (Join-Path $check 'listint.campbuild') 2>&1 | Out-Null
	if ($LASTEXITCODE -ne 42) { throw "build-release: the staged campc ran a List<int> program with exit status $LASTEXITCODE, not 42; nothing was installed" }
	$ErrorActionPreference = 'Stop'
	foreach ($project in 'ext-json', 'ext-argparser', 'ext-ansiterm') {
		Write-Output "build-release: $project"
		$directory = Join-Path $repoRoot "projects/$project"
		Invoke-In $directory { & $staged build -o (Join-Path $check "$project.wir") "$project.campbuild" } "the build of $project with the staged campc"
		Invoke-In $directory { & $staged test "$project.campbuild" } "the tests of $project with the staged campc"
	}

	Write-Output 'build-release: camp-lsp smoke'
	& (Join-Path $PSScriptRoot 'smoke-lsp.ps1') -Server (Join-Path $staging "bin/$lspName")
	if ($LASTEXITCODE -ne 0) { throw 'build-release: the staged camp-lsp failed its smoke test; nothing was installed' }

	Write-Output 'build-release: camp-dap smoke'
	& (Join-Path $PSScriptRoot 'smoke-dap.ps1') -Adapter (Join-Path $staging "bin/$dapName")
	if ($LASTEXITCODE -ne 0) { throw 'build-release: the staged camp-dap failed its smoke test; nothing was installed' }

	New-Item -ItemType Directory -Force -Path (Join-Path $repoRoot 'bin'), (Join-Path $repoRoot 'lib') | Out-Null
	Get-ChildItem -LiteralPath (Join-Path $staging 'bin') -File |
		Where-Object { $_.Extension -in '.dll', '.dylib', '.so', '.pdb' } |
		ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $repoRoot 'bin') -Force }
	Copy-Item -LiteralPath $staged -Destination (Join-Path $repoRoot "bin/$name") -Force
	Copy-Item -LiteralPath (Join-Path $staging 'bin/campc.stamp') -Destination (Join-Path $repoRoot 'bin/campc.stamp') -Force
	Copy-Item -LiteralPath (Join-Path $staging "bin/$lspName") -Destination (Join-Path $repoRoot "bin/$lspName") -Force
	Copy-Item -LiteralPath (Join-Path $staging "bin/$dapName") -Destination (Join-Path $repoRoot "bin/$dapName") -Force
	$installed = Join-Path $repoRoot 'lib/std'
	if (Test-Path -LiteralPath $installed) { Remove-Item -Recurse -Force -LiteralPath $installed }
	Move-Item -LiteralPath (Join-Path $staging 'lib/std') -Destination $installed
	Remove-Item -Recurse -Force -LiteralPath $staging

	$ErrorActionPreference = 'Continue'
	$final = & (Join-Path $repoRoot "bin/$name") run (Join-Path $check 'hello.campbuild') 2>&1 | Out-String
	$ErrorActionPreference = 'Stop'
	if ($final -notmatch 'HELLO WORLD') { throw "build-release: the installed campc did not run Hello World; run it by hand: bin\$name run <project>.campbuild" }
	Write-Output "build-release: installed $(Join-Path $repoRoot "bin/$name")"
	Write-Output "build-release: installed $(Join-Path $repoRoot "bin/$lspName")"
	Write-Output "build-release: installed $(Join-Path $repoRoot "bin/$dapName")"
	Write-Output 'build-release: Hello World ran with no environment variables'
} finally {
	$env:CAMP_HOME = $savedHome
}
