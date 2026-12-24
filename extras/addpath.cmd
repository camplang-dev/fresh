<# :
@echo off
rem Adds this release's bin folder to your user path. --dry-run says what it would add.
setlocal
set "CAMP_ADDPATH_SCRIPT=%~f0"
set "CAMP_ADDPATH_ARG=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((Get-Content -Raw -LiteralPath $env:CAMP_ADDPATH_SCRIPT)))"
exit /b %errorlevel%
#>
# Everything below is PowerShell, which the lines above run from this same file.
$ErrorActionPreference = 'Stop'
if ($env:CAMP_ADDPATH_ARG -and $env:CAMP_ADDPATH_ARG -notin '--dry-run', '-DryRun') {
	[Console]::Error.WriteLine('usage: addpath.cmd [--dry-run]')
	exit 2
}
$DryRun = [bool]$env:CAMP_ADDPATH_ARG
$root = (Resolve-Path -LiteralPath (Join-Path (Split-Path -Parent $env:CAMP_ADDPATH_SCRIPT) '..')).Path.TrimEnd('\')
$binDir = Join-Path $root 'bin'
if (-not (Test-Path -LiteralPath (Join-Path $binDir 'campc.exe') -PathType Leaf)) {
	[Console]::Error.WriteLine("addpath: there is no $binDir\campc.exe. Build Camp first (see README.md). Nothing was changed.")
	exit 1
}

# The value is read and written unexpanded, so that entries such as %USERPROFILE%\bin stay as they are.
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', (-not $DryRun))
try {
	$current = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
	if (($current -split ';') -contains $binDir) {
		Write-Output "$binDir is already on your user path."
	} elseif ($DryRun) {
		Write-Output "dry run: would add $binDir to your user path."
	} else {
		$kind = if ($current) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
		$joined = if ($current) { "$($current.TrimEnd(';'));$binDir" } else { $binDir }
		$key.SetValue('Path', $joined, $kind)
		# Setting and removing a variable tells running programs, such as Explorer, that the environment changed.
		[Environment]::SetEnvironmentVariable('CAMP_INSTALL_NOTIFY', '1', 'User')
		[Environment]::SetEnvironmentVariable('CAMP_INSTALL_NOTIFY', $null, 'User')
		Write-Output "Added $binDir to your user path. Open a new terminal to use campc."
	}
} finally { $key.Close() }
if ($env:CAMP_HOME -and $env:CAMP_HOME.TrimEnd('\') -ne $root) {
	Write-Warning "CAMP_HOME is set to $env:CAMP_HOME, so campc takes the standard library from there. Unset it to use this release."
}
