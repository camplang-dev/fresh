# Adds this release's bin folder to your user path. -DryRun says what it would add.
param([switch] $DryRun)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd('\')
$binDir = Join-Path $root 'bin'
if (-not (Test-Path -LiteralPath (Join-Path $binDir 'campc.exe') -PathType Leaf)) {
	[Console]::Error.WriteLine("add-to-path: there is no $binDir\campc.exe. Build Camp first (see README.md). Nothing was changed.")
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
