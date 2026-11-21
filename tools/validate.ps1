# PowerShell twin of validate.sh for the checks that have PowerShell twins, and the POSIX checks run through bash.
# PowerShell cannot run a .sh script, so each one runs through bash from the repository root with a repository-relative
# path. Bash is, in this order: $env:CAMP_BASH, Git for Windows (its bash understands Windows paths), the first `bash`
# on the path. A check that exits non-zero ends the validation with that exit code.
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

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

function Invoke-Check([string] $Name, [scriptblock] $Body) {
	$global:LASTEXITCODE = 0
	& $Body
	if ($LASTEXITCODE -ne 0) {
		[Console]::Error.WriteLine("VALIDATE002 failed-check $Name (exit $LASTEXITCODE)")
		exit $LASTEXITCODE
	}
}

$bash = Find-Bash
Set-Location -LiteralPath $repoRoot
Invoke-Check 'validate-plan' { & (Join-Path $repoRoot 'tools/validate-plan.ps1') }
Invoke-Check 'validate-structure' { & $bash 'tools/validate-structure.sh' }
Invoke-Check 'validate-portability' { & $bash 'tools/validate-portability.sh' }
Invoke-Check 'validate-seeded-world' { & $bash 'tools/validate-seeded-world.sh' }
Invoke-Check 'sync-std-lib' { & (Join-Path $repoRoot 'tools/sync-std-lib.ps1') -Verify }
'{"result":"passed","role":"validate"}'
