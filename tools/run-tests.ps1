# The PowerShell twin of run-tests.sh (TESTING.md section 7): golden, scenario, module, changed and gate.
# `bootstrap ID` runs tools/bootstrap-golden.sh and needs bash (Git bash on Windows).
#
#   tools/run-tests.ps1 golden 12
#   tools/run-tests.ps1 golden 12-1-26
#   tools/run-tests.ps1 scenario cli/03
#   tools/run-tests.ps1 scenario cli-03-07
#   tools/run-tests.ps1 module camp-semantics
#   tools/run-tests.ps1 changed
#   tools/run-tests.ps1 gate
param([Parameter(Position = 0)][string]$Command, [Parameter(Position = 1)][string]$Argument)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$tool = $env:CAMP_BOOTSTRAP_TOOL
$localTool = Join-Path $repoRoot 'local/bootstrap-tool'
if (-not $tool -and (Test-Path $localTool)) { $tool = (Get-Content $localTool -TotalCount 1) }
if (-not $tool) { $found = Get-Command campc -ErrorAction SilentlyContinue; if ($found) { $tool = $found.Source } }
$modules = 'projects/camp-compiler/modules'
$logDir = Join-Path $repoRoot 'tmp/run-tests'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'LAST.log'
Set-Content -Path $log -Value ''
$script:failed = 0
$script:lines = @()

# The target-catalog tests load shared libraries built from wstn-target's fixture source, which no build step makes.
# Build them (Windows) when they are missing or older than their source.
function Initialize-TargetFixtures([string]$Dir) {
	if ($Dir -notmatch '/(camp-semantics|camp-metadata|camp-target|wstn-target)$') { return }
	if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { return }
	$target = Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-target'
	$built = Join-Path $target 'bin/fixtures/x64/camp-catalog.dll'
	$source = Join-Path $target 'fixtures/target_extension_fixture.c'
	if (-not (Test-Path -LiteralPath $built) -or (Get-Item $source).LastWriteTime -gt (Get-Item $built).LastWriteTime) {
		Write-Output "+ build-extension-fixtures.ps1 -Architecture x64"
		& (Join-Path $target 'tools/build-extension-fixtures.ps1') -Architecture x64 | Out-Null
	}
}

function Invoke-CampcTest([string]$Dir, [string]$Build, [string[]]$Options = @()) {
	Initialize-TargetFixtures $Dir
	$compiler = $tool
	$usesScenarioCompiler = "$Dir/$Build" -in @("$modules/camp-scenarios/camp-scenarios.campbuild",
		"$modules/camp-lsp/camp-lsp.campbuild")
	if ("$Dir/$Build" -eq "$modules/camp-testsuite/camp-testsuite.campbuild" -or $usesScenarioCompiler) {
		$installed = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { 'bin/campc.exe' } else { 'bin/campc' }
		$compiler = Join-Path $repoRoot $installed
		if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
			$message = "run-tests: no installed Fresh compiler at $compiler (run tools/build-release.ps1)"
			Add-Content -Path $log -Value $message
			Write-Output $message
			$script:failed++
			$script:lines += "${Dir}: no installed Fresh compiler"
			return
		}
		$Options = @('--target', 'host', '--profile', 'RELEASE') + $Options
	} elseif (-not $compiler -or -not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
		Write-Error "run-tests: no bootstrap compiler at $compiler (set CAMP_BOOTSTRAP_TOOL)"
		exit 2
	}
	Write-Output "+ (cd $Dir; $compiler test $Build $($Options -join ' '))"
	$hadHome = Test-Path Env:CAMP_HOME
	$savedHome = $env:CAMP_HOME
	$savedScenarioCompiler = $env:CAMP_SCENARIO_COMPILER
	Push-Location (Join-Path $repoRoot $Dir)
	try {
		Remove-Item Env:CAMP_HOME -ErrorAction SilentlyContinue
		if ($usesScenarioCompiler) { $env:CAMP_SCENARIO_COMPILER = $compiler }
		$out = & $compiler test $Build @Options 2>&1 | ForEach-Object { "$_" }
		$status = $LASTEXITCODE
	} finally {
		if ($hadHome) { $env:CAMP_HOME = $savedHome } else { Remove-Item Env:CAMP_HOME -ErrorAction SilentlyContinue }
		if ($usesScenarioCompiler) {
			if ($null -ne $savedScenarioCompiler) { $env:CAMP_SCENARIO_COMPILER = $savedScenarioCompiler }
			else { Remove-Item Env:CAMP_SCENARIO_COMPILER -ErrorAction SilentlyContinue }
		}
		Pop-Location
	}
	Add-Content -Path $log -Value $out
	$out | Where-Object { $_ -match '^(passed|failed): Camp::|^> failed' } | Write-Output
	$summary = ($out | Where-Object { $_ -match '^test summary:' } | Select-Object -Last 1)
	if ($summary) { Write-Output "${Dir}: $summary" }
	$script:lines += "$Dir $($Options -join ' '): $(if ($summary) { $summary } else { "no summary (status $status)" })"
	if ($status -ne 0) { $script:failed++; Write-Output "  full output: $log" }
}

function Write-Summary {
	Write-Output '--- summary'
	$script:lines | ForEach-Object { Write-Output $_ }
	if ($script:failed -eq 0) { Write-Output 'result: passed' } else { Write-Output "result: $($script:failed) group(s) failed"; exit 1 }
}

if ($Command -notin @('bootstrap', 'golden', 'scenario', 'module') -and (-not $tool -or -not (Test-Path -LiteralPath $tool -PathType Leaf))) { Write-Error "run-tests: no bootstrap compiler at $tool (set CAMP_BOOTSTRAP_TOOL)"; exit 2 }
$suite = "$modules/camp-testsuite"
$scenarios = "$modules/camp-scenarios"
$lsp = "$modules/camp-lsp"
switch ($Command) {
	'golden' {
		if ($Argument -match '^\d\d$') { Invoke-CampcTest $suite 'camp-testsuite.campbuild' @('--filter', "testsuite$Argument*") }
		else { Invoke-CampcTest $suite 'camp-testsuite.campbuild' @('--filter', "*/$Argument*") }
		Write-Summary
	}
	'scenario' {
		if ($Argument -match '^([a-z]+)/(.+)$') {
			$kind = $Matches[1]; $group = $Matches[2]
			$title = $kind.Substring(0, 1).ToUpper() + $kind.Substring(1)
			if ($kind -eq 'editor' -and $group -match '^0[234]') {
				Invoke-CampcTest $lsp 'camp-lsp.campbuild' @('--filter', "scenarios$title$group*")
			} else { Invoke-CampcTest $scenarios 'camp-scenarios.campbuild' @('--filter', "scenarios$title$group*") }
		} elseif ($Argument -match '^editor-0[234]') {
			Invoke-CampcTest $lsp 'camp-lsp.campbuild' @('--filter', "*/$Argument*")
		} else {
			Invoke-CampcTest $scenarios 'camp-scenarios.campbuild' @('--filter', "*/$Argument*")
			if ($Argument -in @('editor', 'editor-', 'editor-0')) {
				Invoke-CampcTest $lsp 'camp-lsp.campbuild' @('--filter', "*/$Argument*")
			}
		}
		Write-Summary
	}
	'module' {
		$found = $false
		foreach ($root in @($modules, 'projects/wstn-waystone/modules', 'projects')) {
			if (Test-Path (Join-Path $repoRoot "$root/$Argument/$Argument.campbuild")) { Invoke-CampcTest "$root/$Argument" "$Argument.campbuild"; $found = $true; break }
		}
		if (-not $found) { Write-Error "run-tests: no module named $Argument"; exit 2 }
		Write-Summary
	}
	'changed' {
		$changed = @(git -C $repoRoot diff --name-only HEAD) + @(git -C $repoRoot ls-files --others --exclude-standard) | Sort-Object -Unique
		$dirs = $changed | ForEach-Object { if ($_ -match '^(projects/[^/]+/modules/[^/]+)/') { $Matches[1] } elseif ($_ -match '^(projects/[^/]+)/(src|tests)/') { $Matches[1] } } | Sort-Object -Unique
		foreach ($dir in $dirs) {
			$name = Split-Path $dir -Leaf
			if ($name -in @('camp-testsuite', 'camp-scenarios')) { continue }
			if (-not (Test-Path (Join-Path $repoRoot "$dir/$name.campbuild")) -or -not (Test-Path (Join-Path $repoRoot "$dir/tests"))) { continue }
			Invoke-CampcTest $dir "$name.campbuild"
		}
		Write-Output "(the golden suite is never part of 'changed'; add the groups your change concerns)"
		Write-Summary
	}
	'bootstrap' { & bash (Join-Path $repoRoot 'tools/bootstrap-golden.sh') $Argument; exit $LASTEXITCODE }
	'gate' {
		& (Join-Path $repoRoot 'tools/validate.ps1'); if ($LASTEXITCODE -ne 0) { $script:failed++ }
		foreach ($dir in (Get-ChildItem -Directory (Join-Path $repoRoot $modules)) + (Get-ChildItem -Directory (Join-Path $repoRoot 'projects/wstn-waystone/modules'))) {
			if ($dir.Name -in @('camp-testsuite', 'camp-scenarios')) { continue }
			if (-not (Test-Path (Join-Path $dir.FullName 'tests')) -or -not (Test-Path (Join-Path $dir.FullName "$($dir.Name).campbuild"))) { continue }
			Invoke-CampcTest ($dir.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/') "$($dir.Name).campbuild"
		}
		Invoke-CampcTest $suite 'camp-testsuite.campbuild'
		Invoke-CampcTest $scenarios 'camp-scenarios.campbuild'
		Write-Summary
	}
	default { Get-Content $PSCommandPath | Select-Object -Skip 1 -First 10 | ForEach-Object { $_ -replace '^# ?', '' }; exit 2 }
}
