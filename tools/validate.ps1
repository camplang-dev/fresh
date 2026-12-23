# PowerShell twin of validate.sh for the checks that have PowerShell twins, and the POSIX checks run through bash.
# PowerShell cannot run a .sh script, so each one runs through bash from the repository root with a repository-relative
# path. Bash is, in this order: $env:CAMP_BASH, Git for Windows (its bash understands Windows paths), the first `bash`
# on the path (find-bash.ps1). A check that exits non-zero ends the validation with that exit code.
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

. (Join-Path $PSScriptRoot 'find-bash.ps1')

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
Invoke-Check 'validate-structure' { & $bash 'tools/validate-structure.sh' }
Invoke-Check 'validate-portability' { & $bash 'tools/validate-portability.sh' }
Invoke-Check 'validate-seeded-world' { & $bash 'tools/validate-seeded-world.sh' }
Invoke-Check 'sync-std-lib' { & (Join-Path $repoRoot 'tools/sync-std-lib.ps1') -Verify }
Invoke-Check 'validate-projection-coverage' { & $bash 'tools/validate-projection-coverage.sh' }
Invoke-Check 'validate-public-docs' { & $bash 'tools/validate-public-docs.sh' }
Invoke-Check 'generate-diagnostics' { & $bash -c 'if command -v python3 > /dev/null 2>&1; then python3 tools/generate-diagnostics.py --check; else python tools/generate-diagnostics.py --check; fi' }
'{"result":"passed","role":"validate"}'
