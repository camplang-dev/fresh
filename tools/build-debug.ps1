# The PowerShell twin of build-debug.sh: builds the Debug profile of beta's modules with the bootstrap compiler.
#
#   tools\build-debug.ps1                 every module, then the Debug compiler's standard library
#   tools\build-debug.ps1 camp-core campc  only the named modules, in dependency order
#   tools\build-debug.ps1 -Plan           print the module order and stop
#
# `campc.exe` is copied to projects/camp-compiler/bin and stamped; the standard library is built with it to
# projects/std-lib/bin/std.wir, and a campc.ini beside each Debug compiler names it, so the Debug compiler finds its
# library with no CAMP_HOME. Nothing is written outside projects/*/bin. The bootstrap is the first of
# CAMP_BOOTSTRAP_TOOL, the first line of local/bootstrap-tool, and campc on the path.
param([switch] $Plan, [Parameter(ValueFromRemainingArguments = $true)] [string[]] $Modules = @())
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$planned = @('camp-core', 'camp-syntax', 'camp-build', 'camp-target', 'camp-workspace', 'campc', 'camp-lsp', 'camp-lsp-main', 'camp-dap', 'camp-dap-main', 'wstn-core', 'std-lib')
if ($Plan) { $planned; exit 0 }
$selected = if ($Modules.Count -eq 0) { $planned } else { $Modules }
foreach ($name in $selected) { if ($planned -notcontains $name) { throw "build-debug: unknown module '$name'; the modules are: $($planned -join ' ')" } }
$tool = $env:CAMP_BOOTSTRAP_TOOL
$localTool = Join-Path $repoRoot 'local/bootstrap-tool'
if (-not $tool -and (Test-Path $localTool)) { $tool = (Get-Content $localTool -TotalCount 1) }
if (-not $tool) { $found = Get-Command campc -ErrorAction SilentlyContinue; if ($found) { $tool = $found.Source } }
if (-not $tool -or -not (Test-Path -LiteralPath $tool -PathType Leaf)) { throw 'build-debug: no pinned compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool; TESTING.md section 7)' }
. (Join-Path $PSScriptRoot 'native-target.ps1')
$target = @(Get-NativeTargetOptions $tool)
$modulesRoot = Join-Path $repoRoot 'projects/camp-compiler/modules'
. (Join-Path $PSScriptRoot 'camp-runtime.ps1')
if ($selected -contains 'campc') { Remove-CopiedCampRuntime (Join-Path $repoRoot 'projects/camp-compiler/bin') 'DEBUG' }
foreach ($name in $planned) {
	if ($selected -notcontains $name -or $name -eq 'std-lib') { continue }
	$directory = if ($name -eq 'wstn-core') { Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-core' } else { Join-Path $modulesRoot $name }
	Write-Output "build-debug: $name"
	Push-Location $directory
	# Only the executables are built for the host: a Fresh compiler cannot build a library's build file natively on its
	# own, so a library named here is checked to WIR, and its native code is built with the programs that use it.
	$options = @()
	if (Select-String -LiteralPath (Join-Path $directory "$name.campbuild") -Pattern '^--artifact exec' -Quiet) { $options = $target }
	try { & $tool build "$name.campbuild" @options; if ($LASTEXITCODE -ne 0) { throw "build-debug: $name failed (exit $LASTEXITCODE)" } } finally { Pop-Location }
}
$compilerBin = Join-Path $repoRoot 'projects/camp-compiler/bin'
function Write-Ini([string] $Compiler, [string] $Image) {
	$text = "; Written by tools/build-debug.ps1. Paths are relative to this file.`n[std]`nwir = $Image`n"
	[System.IO.File]::WriteAllText((Join-Path (Split-Path -Parent $Compiler) 'campc.ini'), $text, (New-Object System.Text.UTF8Encoding($false)))
}
if (($selected -contains 'campc') -or ($selected -contains 'std-lib')) {
	$artifact = Get-ChildItem -LiteralPath $compilerBin -Recurse -File |
		Where-Object { ($_.Name -eq 'campc' -or $_.Name -eq 'campc.exe') -and $_.DirectoryName -ne $compilerBin -and $_.FullName -notmatch '_TEST|_COVER|_RELEASE' } |
		Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
	if ($null -eq $artifact) { throw "build-debug: no Debug campc under $compilerBin; build the campc module first" }
	$copy = Join-Path $compilerBin $artifact.Name
	if ($selected -contains 'campc') {
		Copy-CampRuntime $repoRoot $artifact $compilerBin
		Copy-Item -LiteralPath $artifact.FullName -Destination $copy -Force
		& (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler $copy
		& (Join-Path $PSScriptRoot 'stamp-compiler.ps1') -Compiler $artifact.FullName
	}
	if ($selected -contains 'std-lib') {
		Write-Output 'build-debug: std-lib'
		New-Item -ItemType Directory -Force -Path (Join-Path $repoRoot 'projects/std-lib/bin') | Out-Null
		$savedHome = $env:CAMP_HOME
		$env:CAMP_HOME = $null
		Push-Location (Join-Path $repoRoot 'projects/std-lib')
		try { & $copy build std-lib.campbuild -o bin/std.wir; if ($LASTEXITCODE -ne 0) { throw "build-debug: std-lib failed (exit $LASTEXITCODE)" } } finally { Pop-Location; $env:CAMP_HOME = $savedHome }
	}
	Write-Ini $copy '../../std-lib/bin/std.wir'
	Write-Ini $artifact.FullName '../../../std-lib/bin/std.wir'
}
'{"result":"passed","role":"build-debug","modules":[' + (($selected | ForEach-Object { '"' + $_ + '"' }) -join ',') + ']}'
