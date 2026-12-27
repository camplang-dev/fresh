param(
	[ValidateSet("x86", "x64")]
	[string]$Architecture = "x64"
)

$ErrorActionPreference = "Stop"
$moduleRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$outputRoot = Join-Path $moduleRoot "bin\fixtures\$Architecture"
$sourceFile = Join-Path $moduleRoot "fixtures\target_extension_fixture.c"

$setup = $env:WSTN_VCVARSALL
if (!$setup) {
	$installation = $env:WSTN_VSINSTALLDIR
	if (!$installation) {
		$locator = $env:WSTN_VSWHERE
		if (!$locator) {
			$locator = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
		}
		$installation = & $locator -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
	}
	if (!$installation) { throw "Visual Studio C tools were not found. Set WSTN_VCVARSALL to the setup script." }
	$setup = Join-Path $installation "VC\Auxiliary\Build\vcvarsall.bat"
}
if (!(Test-Path -LiteralPath $setup -PathType Leaf)) { throw "MSVC setup script was not found at $setup." }

$selection = if ($Architecture -eq "x86") { "x64_x86" } else { "x64" }
$setupInfo = New-Object System.Diagnostics.ProcessStartInfo
$setupInfo.FileName = $env:ComSpec
$setupInfo.Arguments = '/d /s /c "call "{0}" {1} >nul && set"' -f $setup, $selection
$setupInfo.UseShellExecute = $false
$setupInfo.RedirectStandardOutput = $true
$setupProcess = [System.Diagnostics.Process]::Start($setupInfo)
try {
	$settings = $setupProcess.StandardOutput.ReadToEnd() -split '\r?\n'
	$setupProcess.WaitForExit()
	if ($setupProcess.ExitCode -ne 0) { throw "MSVC setup failed for $Architecture." }
}
finally {
	$setupProcess.Dispose()
}
$childEnvironment = @{}
foreach ($line in $settings) {
	if ($line -match '^([^=]+)=(.*)$') { $childEnvironment[$Matches[1]] = $Matches[2] }
}
if ($childEnvironment["VSCMD_ARG_TGT_ARCH"] -ne $Architecture) {
	throw "MSVC selected $($childEnvironment['VSCMD_ARG_TGT_ARCH']), expected $Architecture."
}
New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null

$names = @("valid", "wrong-abi", "truncated", "missing-callback", "callback-failure", "malicious-count", "wrong-host", "missing-entrypoint", "camp-catalog")
function Invoke-Compiler([string] $Arguments) {
	$compile = New-Object System.Diagnostics.ProcessStartInfo
	$compile.FileName = $env:ComSpec
	$compile.UseShellExecute = $false
	$compile.WorkingDirectory = $outputRoot
	foreach ($key in $childEnvironment.Keys) { $compile.EnvironmentVariables[$key] = $childEnvironment[$key] }
	$compile.Arguments = "/d /c cl.exe /nologo /LD /W4 $Arguments"
	$child = [System.Diagnostics.Process]::Start($compile)
	$child.WaitForExit()
	if ($child.ExitCode -ne 0) { exit $child.ExitCode }
}

for ($index = 0; $index -lt $names.Count; $index++) {
	$name = $names[$index]
	Invoke-Compiler ('/DWSTN_FIXTURE_KIND={0} "{1}" /Fe:{2}.dll /Fo:{2}.obj' -f $index, $sourceFile, $name)
}

# The 32-bit _fastcall call fixture of the native call tests.
if ($Architecture -eq "x86") {
	$calls = Join-Path $moduleRoot "fixtures\native_call_fixture.c"
	Invoke-Compiler ('"{0}" /Fe:native-calls.dll /Fo:native-calls.obj' -f $calls)
}
