# The PowerShell twin of run-tests.sh (TESTING.md section 7): golden, scenario, module, changed and gate.
# `cross [CAMPC]` runs tools/cross-compile-check.sh and needs bash (Git bash on Windows).
#
#   tools/run-tests.ps1 golden 12
#   tools/run-tests.ps1 golden 12-1-26
#   tools/run-tests.ps1 scenario cli/03
#   tools/run-tests.ps1 scenario cli-03-07
#   tools/run-tests.ps1 module camp-semantics
#   tools/run-tests.ps1 changed
#   tools/run-tests.ps1 x86
#   tools/run-tests.ps1 cross
#   tools/run-tests.ps1 gate
param([Parameter(Position = 0)][string]$Command, [Parameter(Position = 1)][string]$Argument)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$tool = $env:CAMP_BOOTSTRAP_TOOL
$localTool = Join-Path $repoRoot 'local/bootstrap-tool'
if (-not $tool -and (Test-Path $localTool)) { $tool = (Get-Content $localTool -TotalCount 1) }
if (-not $tool) { $found = Get-Command campc -ErrorAction SilentlyContinue; if ($found) { $tool = $found.Source } }
$modules = 'projects/camp-compiler/modules'
. (Join-Path $PSScriptRoot 'native-target.ps1')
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

# Runs a native command with its error stream captured. Under 'Stop', Windows PowerShell 5.1 makes a redirected error
# line a terminating error, which would end the whole gate at the first module that writes one; the exit code decides.
function Invoke-Captured([scriptblock]$Body) {
	$ErrorActionPreference = 'Continue'
	& $Body 2>&1 | ForEach-Object { "$_" }
}

# One gate step that is not a module's tests: a validator or a fixture script.
function Invoke-Step([string]$Name, [scriptblock]$Body) {
	Write-Output "+ $Name"
	Add-Content -Path $log -Value "+ $Name"
	$global:LASTEXITCODE = 0
	$out = Invoke-Captured $Body
	$status = $LASTEXITCODE
	if ($out) { Add-Content -Path $log -Value $out }
	if ($status -eq 0) { $result = "${Name}: passed" } else { $result = "${Name}: FAILED"; $script:failed++ }
	Write-Output $result
	$script:lines += $result
}

function Invoke-CampcTest([string]$Dir, [string]$Build, [string[]]$Options = @()) {
	Initialize-TargetFixtures $Dir
	$compiler = $tool
	$usesScenarioCompiler = "$Dir/$Build" -in @("$modules/camp-scenarios/camp-scenarios.campbuild",
		"$modules/camp-lsp/camp-lsp.campbuild")
	$installed = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { 'bin/campc.exe' } else { 'bin/campc' }
	$installed = Join-Path $repoRoot $installed
	if ("$Dir/$Build" -eq "$modules/camp-testsuite/camp-testsuite.campbuild" -or $usesScenarioCompiler) {
		$compiler = $installed
		if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
			$message = "run-tests: no installed Fresh compiler at $compiler (run tools/build-release.ps1)"
			Add-Content -Path $log -Value $message
			Write-Output $message
			$script:failed++
			$script:lines += "${Dir}: no installed Fresh compiler"
			return
		}
		$Options = @('--target', 'host', '--profile', 'RELEASE') + $Options
	} elseif ($Build -in @('std-lib.campbuild', 'camp-test-support.campbuild') -and (Test-Path -LiteralPath $installed -PathType Leaf)) {
		# The library's `std-beta.campbuild` uses the beta's own options, and only the beta compiler ever builds the test
		# support module (through camp-scenarios and camp-lsp), so the installed beta campc runs both suites.
		$compiler = $installed
	} elseif (-not $compiler -or -not (Test-Path -LiteralPath $compiler -PathType Leaf)) {
		Write-Error "run-tests: no build compiler at $compiler (set CAMP_BOOTSTRAP_TOOL; TESTING.md section 7)"
		exit 2
	}
	# Some wstn-toolchain tests run the Visual Studio tools, and are skipped without them.
	if ($Build -eq 'wstn-toolchain.campbuild' -and [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
		if (Get-Command cl.exe -ErrorAction SilentlyContinue) { $Options = @('--configure', 'MSVC_AVAILABLE=true') + $Options }
		else { Write-Output 'run-tests: cl.exe is not on PATH (no Visual Studio environment); the MSVC tests are skipped' }
	}
	# The build compiler builds WIR by default; unit tests run as native programs.
	if ($compiler -eq $tool -and $Options -notcontains '--target') { $Options = @(Get-NativeTargetOptions $compiler) + $Options }
	Write-Output "+ (cd $Dir; $compiler test $Build $($Options -join ' '))"
	$hadHome = Test-Path Env:CAMP_HOME
	$savedHome = $env:CAMP_HOME
	$savedScenarioCompiler = $env:CAMP_SCENARIO_COMPILER
	Push-Location (Join-Path $repoRoot $Dir)
	try {
		Remove-Item Env:CAMP_HOME -ErrorAction SilentlyContinue
		if ($Build -eq 'camp-dap.campbuild') {
			$dapHome = Join-Path $logDir 'dap-home'
			$stdDir = Join-Path $dapHome 'lib/std'
			New-Item -ItemType Directory -Force -Path $stdDir | Out-Null
			Push-Location (Join-Path $repoRoot 'projects/std-lib')
			try {
				$stdOut = Invoke-Captured { & $compiler build 'std-lib.campbuild' --profile RELEASE -o (Join-Path $stdDir 'std.wir') }
				$stdStatus = $LASTEXITCODE
			} finally { Pop-Location }
			Add-Content -Path $log -Value $stdOut
			if ($stdStatus -ne 0) {
				$script:failed++
				$script:lines += "${Dir}: Std build failed"
				Write-Output 'run-tests: could not build Std for the debugger tests'
				return
			}
			$env:CAMP_HOME = $dapHome
		}
		if ($usesScenarioCompiler) { $env:CAMP_SCENARIO_COMPILER = $compiler }
		$out = Invoke-Captured { & $compiler test $Build @Options }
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

# The 32-bit x86 compiler of the Visual Studio that campc and the fixture builder use, or nothing without one.
function Find-X86Compiler {
	$installation = $env:WSTN_VSINSTALLDIR
	if (-not $installation) {
		$locator = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
		if (-not (Test-Path -LiteralPath $locator)) { return }
		$installation = & $locator -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
	}
	if ($installation) {
		Get-ChildItem -Path (Join-Path $installation 'VC\Tools\MSVC\*\bin\Host*\x86\cl.exe') -ErrorAction SilentlyContinue | Select-Object -First 1
	}
}

# The runtime tests of the Waystone modules whose native code differs on 32-bit Windows, built and run as x86 programs.
function Invoke-X86Tests {
	$reason = $null
	if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { $reason = 'they run on Windows' }
	elseif (-not (Find-X86Compiler)) { $reason = 'no 32-bit MSVC tools were found' }
	if ($reason) {
		Write-Output "run-tests: the 32-bit tests are skipped ($reason)"
		$script:lines += "x86: skipped ($reason)"
		return
	}
	$builder = Join-Path $repoRoot 'projects/wstn-waystone/modules/wstn-target/tools/build-extension-fixtures.ps1'
	Invoke-Step 'x86 fixtures' { & powershell -NoProfile -ExecutionPolicy Bypass -File $builder -Architecture x86 }
	foreach ($name in @('wstn-runtime', 'wstn-target', 'wstn-aot')) {
		Invoke-CampcTest "projects/wstn-waystone/modules/$name" "$name.campbuild" @('--target', 'msvc-windows-x86')
	}
}

function Write-Summary {
	Write-Output '--- summary'
	$script:lines | ForEach-Object { Write-Output $_ }
	if ($script:failed -eq 0) { Write-Output 'result: passed' } else { Write-Output "result: $($script:failed) group(s) failed"; exit 1 }
}

if ($Command -notin @('cross', 'golden', 'scenario', 'module') -and (-not $tool -or -not (Test-Path -LiteralPath $tool -PathType Leaf))) { Write-Error "run-tests: no build compiler at $tool (set CAMP_BOOTSTRAP_TOOL; TESTING.md section 7)"; exit 2 }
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
	'x86' {
		Invoke-X86Tests
		Write-Summary
	}
	'cross' {
		. (Join-Path $PSScriptRoot 'find-bash.ps1')
		Set-Location -LiteralPath $repoRoot
		$arguments = @('tools/cross-compile-check.sh'); if ($Argument) { $arguments += $Argument }
		& (Find-Bash) @arguments; exit $LASTEXITCODE
	}
	'gate' {
		# validations, then the fixture scripts
		. (Join-Path $PSScriptRoot 'find-bash.ps1')
		$bash = Find-Bash
		Set-Location -LiteralPath $repoRoot
		Invoke-Step 'validate' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoRoot 'tools/validate.ps1') }
		Invoke-Step 'structure-fixtures' { & $bash 'tools/run-structure-fixtures.sh' }
		Invoke-Step 'portability-fixtures' { & $bash 'tools/run-portability-fixtures.sh' }
		Invoke-Step 'cross-compile' { & $bash 'tools/cross-compile-check.sh' }
		# unit tests of every module that has some, then the goldens and the scenarios
		$units = @(Get-ChildItem -Directory (Join-Path $repoRoot $modules)) +
			@(Get-ChildItem -Directory (Join-Path $repoRoot 'projects/wstn-waystone/modules')) +
			@(Get-ChildItem -Directory (Join-Path $repoRoot 'projects') -Filter 'ext-*') +
			@(Get-Item (Join-Path $repoRoot 'projects/std-lib'))
		foreach ($dir in $units) {
			if ($dir.Name -in @('camp-testsuite', 'camp-scenarios')) { continue }
			if (-not (Test-Path (Join-Path $dir.FullName 'tests')) -or -not (Test-Path (Join-Path $dir.FullName "$($dir.Name).campbuild"))) { continue }
			Invoke-CampcTest ($dir.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/') "$($dir.Name).campbuild"
		}
		Invoke-CampcTest $suite 'camp-testsuite.campbuild'
		Invoke-CampcTest $scenarios 'camp-scenarios.campbuild'
		if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
			Invoke-X86Tests
			$script:lines += 'c-clients: skipped on Windows (test_clients.py needs a Unix host)'
		} else {
			Invoke-Step 'c-clients' { & bash (Join-Path $repoRoot 'tools/run-tests.sh') c-clients }
		}
		Write-Summary
	}
	default { Get-Content $PSCommandPath | Select-Object -Skip 1 -First 11 | ForEach-Object { $_ -replace '^# ?', '' }; exit 2 }
}
