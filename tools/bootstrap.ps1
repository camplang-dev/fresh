param(
	[switch] $Verify,
	[switch] $BuildSmoke,
	[string] $Lock = '',
	[string] $Tool = $env:CAMP_BOOTSTRAP_TOOL
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrEmpty($Lock)) { $Lock = Join-Path $repoRoot 'bootstrap.lock' }

function FailBootstrap([int] $Code, [string] $Message) {
	[Console]::Error.WriteLine("BOOT$Code $Message")
	exit $Code
}

if (-not (Test-Path $Lock) -or [string]::IsNullOrEmpty($Tool) -or -not (Test-Path $Tool)) { FailBootstrap 100 'missing-bootstrap-tool' }
$values = @{}
Get-Content $Lock | ForEach-Object { $parts = $_.Split('=', 2); if ($parts.Length -eq 2) { $values[$parts[0]] = $parts[1] } }
$hostSystem = if ($IsWindows) { 'Windows_NT' } else { [System.Environment]::OSVersion.Platform.ToString() }
$hostArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant().Replace('x64', 'x86_64')
if ($hostSystem -ne $values['host_system'] -or $hostArch -ne $values['host_arch']) { FailBootstrap 103 'unsupported-bootstrap-host' }
if ((& $Tool --version) -ne $values['version']) { FailBootstrap 101 'bootstrap-version-mismatch' }
if ((Get-FileHash -Algorithm SHA256 $Tool).Hash.ToLowerInvariant() -ne $values['sha256']) { FailBootstrap 102 'bootstrap-checksum-mismatch' }
if ($BuildSmoke) { Push-Location (Join-Path $repoRoot 'projects/camp-compiler/modules/camp-core'); & $Tool build camp-core.campbuild; Pop-Location }
Write-Output ('bootstrap ' + $(if ($BuildSmoke) { 'build-smoke' } else { 'verify' }) + ': passed')
