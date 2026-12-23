# Dot-sourced by validate.ps1 and run-tests.ps1, which run the POSIX checks and fixtures through bash.
# Bash is, in this order: $env:CAMP_BASH, Git for Windows (its bash understands Windows paths), the first `bash` on
# the path (which on Windows can be WSL's).
function Find-Bash {
	if (-not [string]::IsNullOrEmpty($env:CAMP_BASH)) { return $env:CAMP_BASH }
	foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
		if ([string]::IsNullOrEmpty($root)) { continue }
		$candidate = Join-Path $root 'Git\bin\bash.exe'
		if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
	}
	$command = Get-Command bash -ErrorAction SilentlyContinue
	if ($command) { return $command.Source }
	[Console]::Error.WriteLine('VALIDATE001 missing-bash: install Git for Windows or set CAMP_BASH')
	exit 2
}
