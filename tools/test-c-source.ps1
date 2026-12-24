# The Windows twin of test-c-source.sh: checks the C source package as someone who builds from it does. It verifies the
# SHA-256 file beside the archive, unpacks it into an empty folder, builds it with build.bat, and then builds campc from a
# fresh clone with the result. Run it from a Visual Studio developer prompt.
#
#   tools\test-c-source.ps1 camp-TAG-c99.tar.gz
#
# The clone is of the repository this script is in, at the commit that the package names.
param([Parameter(Mandatory = $true)] [string] $Archive)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Archive = (Resolve-Path -LiteralPath $Archive).Path
$package = [System.IO.Path]::GetFileName($Archive) -replace '\.tar\.gz$', ''
$env:CAMP_HOME = $null

if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)) { throw 'test-c-source: no cl.exe; run this from a Visual Studio developer prompt' }
if (-not (Test-Path -LiteralPath "$Archive.sha256")) { throw "test-c-source: no $Archive.sha256" }
$expected = ((Get-Content -LiteralPath "$Archive.sha256" -TotalCount 1) -split ' ')[0]
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Archive).Hash.ToLowerInvariant() -ne $expected) { throw 'test-c-source: the archive does not match its .sha256 file' }

# Runs a native command with its output in $Log, and fails with the log's end.
function Invoke-Logged([string] $What, [string] $Log, [string] $Directory, [scriptblock] $Block) {
	Push-Location $Directory
	$ErrorActionPreference = 'Continue'
	try { & $Block > $Log 2>&1; $code = $LASTEXITCODE } finally { Pop-Location }
	if ($code -ne 0) { Get-Content -LiteralPath $Log -Tail 30; throw "test-c-source: $What failed (exit $code)" }
}

# A short folder keeps the object paths of the build within Windows' limit.
$work = Join-Path ([System.IO.Path]::GetTempPath()) "camp-c-$([System.IO.Path]::GetRandomFileName().Substring(0, 6))"
New-Item -ItemType Directory -Path $work | Out-Null
try {
	Invoke-Logged 'unpacking' "$work\tar.log" $work { & "$env:SystemRoot\System32\tar.exe" -xzf $Archive }
	$root = Join-Path $work $package
	if (-not (Test-Path -LiteralPath (Join-Path $root 'src\build.bat')) -or -not (Test-Path -LiteralPath (Join-Path $root 'lib\std\std.wir'))) {
		throw "test-c-source: the archive does not hold a source package in $package"
	}
	$lines = @(Get-Content -LiteralPath (Join-Path $root 'VERSION'))
	$wanted = "v$($lines[0] -replace '^v', '')+$($lines[1])"

	$watch = [Diagnostics.Stopwatch]::StartNew()
	Invoke-Logged 'build.bat' "$work\build.log" (Join-Path $root 'src') { & cmd /c .\build.bat }
	Write-Output ("test-c-source: built from C in {0:0}s" -f $watch.Elapsed.TotalSeconds)
	$campc = Join-Path $root 'bin\campc.exe'
	$reported = (& $campc --version | Out-String).Trim()
	if ($reported -ne $wanted) { throw "test-c-source: campc --version printed '$reported', expected '$wanted'" }

	$clone = Join-Path $work 'clone'
	Invoke-Logged 'cloning' "$work\clone.log" $work { & git clone -q --no-checkout $repoRoot $clone }
	Invoke-Logged 'checking out the commit' "$work\checkout.log" $clone { & git checkout -q --detach $lines[1] }
	$watch.Restart()
	Invoke-Logged 'building campc from the clone' "$work\host.log" (Join-Path $clone 'projects\camp-compiler\modules\campc') { & $campc build campc.campbuild --target host --profile RELEASE }
	$built = Get-ChildItem -LiteralPath (Join-Path $clone 'projects\camp-compiler\bin') -Directory | Where-Object { $_.Name -like '*_RELEASE' } |
		ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -eq 'campc.exe' } } | Select-Object -First 1
	if ($null -eq $built) { throw "test-c-source: the clone's build produced no campc" }
	& $built.FullName --version | Out-Null
	if ($LASTEXITCODE -ne 0) { throw 'test-c-source: the campc built from the clone does not run' }
	Write-Output ("test-c-source: built campc from a clone in {0:0}s" -f $watch.Elapsed.TotalSeconds)
} finally {
	Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue
}
Write-Output "test-c-source: $package passed"
