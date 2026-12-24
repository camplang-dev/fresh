# Installs a release of Camp on Windows; install.sh is the Linux and macOS installer.
#
#   -Version <tag>         Release to install, such as v0.16.0. Defaults to the latest.
#   -InstallDir <path>     Install folder. Defaults to %LOCALAPPDATA%\Camp.
#   -NoPath                Don't add the bin folder to your user path.
#   -Repo <owner/name>     GitHub repository. Defaults to camplang-dev/fresh.
#   -Arch x64|x86          Defaults to the Windows architecture.
#   -DownloadBase <from>   A folder or URL that holds the release's archive and its .sha256 file, in place of the
#                          GitHub release. Needs -Version.
#   -DryRun                Say what would be installed, and change nothing.
param(
	[string] $Version = 'latest',
	[string] $InstallDir = (Join-Path $env:LOCALAPPDATA 'Camp'),
	[switch] $NoPath,
	[string] $Repo = 'camplang-dev/fresh',
	[string] $Arch,
	[string] $DownloadBase = '',
	[switch] $DryRun
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

if (-not $Arch) { $Arch = if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' } }
# Not a ValidateSet: the script also runs through Invoke-Expression, which rejects one on an unset parameter.
if ($Arch -notin 'x64', 'x86') { throw "install: -Arch is x64 or x86, not $Arch" }
if ($Version -eq 'latest') {
	if ($DownloadBase) { throw 'install: -DownloadBase needs -Version' }
	$releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases?per_page=20"
	$Version = @($releases)[0].tag_name
	if (-not $Version) { throw "install: could not find a published release of $Repo" }
}
if (-not $DownloadBase) { $DownloadBase = "https://github.com/$Repo/releases/download/$Version" }
$asset = "camp-$Version-win-$Arch.zip"
$InstallDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstallDir).TrimEnd('\')

Write-Host "Camp $Version"
Write-Host "platform: win-$Arch"
Write-Host "install:  $InstallDir"
if ($DryRun) { Write-Host "dry run: would install $DownloadBase/$asset"; return }

# Only an earlier installation of Camp, or an empty folder, is replaced.
if (Test-Path -LiteralPath $InstallDir) {
	if (-not (Test-Path -LiteralPath $InstallDir -PathType Container)) { throw "install: $InstallDir is not a folder" }
	$isCamp = (Test-Path -LiteralPath (Join-Path $InstallDir 'VERSION')) -and (Test-Path -LiteralPath (Join-Path $InstallDir 'bin\campc.exe'))
	if (-not $isCamp -and (Get-ChildItem -LiteralPath $InstallDir -Force | Select-Object -First 1)) {
		throw "install: $InstallDir holds files that are not a Camp installation; choose another -InstallDir"
	}
}

$parent = Split-Path -Parent $InstallDir
if (-not $parent) { throw "install: the install folder can't be a drive's root" }
New-Item -ItemType Directory -Force -Path $parent | Out-Null
# The archive is unpacked beside the install folder, so that moving it into place is one rename.
$staging = Join-Path $parent ".camp-install-$([System.IO.Path]::GetRandomFileName())"
New-Item -ItemType Directory -Path $staging | Out-Null
try {
	foreach ($file in $asset, "$asset.sha256") {
		$target = Join-Path $staging $file
		if ($DownloadBase -match '^[a-z]+://') {
			Invoke-WebRequest -UseBasicParsing -Uri "$DownloadBase/$file" -OutFile $target
		} else {
			Copy-Item -LiteralPath (Join-Path $DownloadBase $file) -Destination $target
		}
	}
	$expected = ((Get-Content -LiteralPath (Join-Path $staging "$asset.sha256") -TotalCount 1) -split '\s+')[0].ToLowerInvariant()
	$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $staging $asset)).Hash.ToLowerInvariant()
	if ($actual -ne $expected) { throw "install: checksum mismatch for ${asset}: expected $expected, got $actual" }

	Expand-Archive -LiteralPath (Join-Path $staging $asset) -DestinationPath $staging
	$unpacked = Join-Path $staging "camp-$Version-win-$Arch"
	$campc = Join-Path $unpacked 'bin\campc.exe'
	if (-not (Test-Path -LiteralPath $campc) -or -not (Test-Path -LiteralPath (Join-Path $unpacked 'VERSION'))) {
		throw "install: $asset does not hold a Camp installation"
	}
	# The new compiler must run here before it replaces anything.
	$campHome = $env:CAMP_HOME
	$env:CAMP_HOME = $null
	try { $reported = (& $campc --version | Out-String).Trim() } finally { $env:CAMP_HOME = $campHome }
	if ($LASTEXITCODE -ne 0) { throw 'install: the downloaded campc does not run on this machine' }

	$previous = Join-Path $staging 'previous'
	if (Test-Path -LiteralPath $InstallDir) {
		try { [System.IO.Directory]::Move($InstallDir, $previous) }
		catch { throw "install: could not move the earlier installation aside. Close the programs that use that folder and run again. $_" }
	}
	try { [System.IO.Directory]::Move($unpacked, $InstallDir) }
	catch {
		if (Test-Path -LiteralPath $previous) { [System.IO.Directory]::Move($previous, $InstallDir) }
		throw
	}
} finally {
	Remove-Item -Recurse -Force -LiteralPath $staging -ErrorAction SilentlyContinue
	# Windows moves a folder whose programs are running, but keeps their files from being deleted.
	if (Test-Path -LiteralPath $staging) {
		Write-Warning "a running program, such as an editor's language server, still uses the earlier installation. Close it, then delete $staging"
	}
}

$binDir = Join-Path $InstallDir 'bin'
if ($NoPath) {
	Write-Host ''
	Write-Host "Add $binDir to your user path to run campc from anywhere."
} else {
	# The value is read and written unexpanded, so that entries such as %USERPROFILE%\bin stay as they are.
	$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
	try {
		$current = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
		if (($current -split ';') -contains $binDir) {
			Write-Host 'Camp is already on your user path.'
		} else {
			$kind = if ($current) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
			$joined = if ($current) { "$($current.TrimEnd(';'));$binDir" } else { $binDir }
			$key.SetValue('Path', $joined, $kind)
			# Setting and removing a variable tells running programs, such as Explorer, that the environment changed.
			[Environment]::SetEnvironmentVariable('CAMP_INSTALL_NOTIFY', '1', 'User')
			[Environment]::SetEnvironmentVariable('CAMP_INSTALL_NOTIFY', $null, 'User')
			Write-Host 'Added Camp to your user path. Open a new terminal to use campc.'
		}
	} finally { $key.Close() }
	$found = Get-Command campc.exe -ErrorAction SilentlyContinue
	if ($found -and $found.Source -ne (Join-Path $binDir 'campc.exe')) {
		Write-Warning "another campc comes first on the path: $($found.Source)"
	}
}
if ($env:CAMP_HOME -and $env:CAMP_HOME.TrimEnd('\') -ne $InstallDir) {
	Write-Warning "CAMP_HOME is set to $env:CAMP_HOME, so campc takes the standard library from there. Unset it to use this release."
}

Write-Host ''
Write-Host "Camp $Version installed: $reported"
Write-Host ''
Write-Host 'Optional editor setup:'
foreach ($editor in 'vscode', 'sublime', 'micro', 'vim', 'fresh') {
	Write-Host "  $($editor.PadRight(8)) & `"$InstallDir\extras\editors\$editor\install.ps1`""
}
