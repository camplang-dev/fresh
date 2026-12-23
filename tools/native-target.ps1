# Dot-sourced by the build and test scripts; the twin of native-target.sh. A Fresh compiler builds portable WIR unless it
# is told otherwise; Bootstrap builds native output and has no `host` target.
function Get-NativeTargetOptions([string]$Compiler) {
	$saved = $ErrorActionPreference
	$ErrorActionPreference = 'Continue'
	try { $help = (& $Compiler build --help 2>&1 | Out-String) } finally { $ErrorActionPreference = $saved }
	if ($help -match 'MODULE:host') { return @('--target', 'host') }
	return @()
}
