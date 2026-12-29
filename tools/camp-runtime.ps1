# Copies the matching Camp and Waystone runtime libraries beside a staged compiler.
function Copy-CampRuntime([string] $Root, [System.IO.FileInfo] $Artifact, [string] $Destination) {
	if ($Artifact.Directory.Name -notmatch '^(.*)_(DEBUG|RELEASE)$') {
		throw "camp runtime: expected a Debug or Release compiler artifact at $($Artifact.FullName)"
	}
	$target = $Matches[1]
	$folder = "${target}_shared_$($Matches[2])"
	if ($target -like '*-windows-*') {
		$campName = 'camp.dll'
		$waystoneName = 'waystone.dll'
	} elseif ($target -like '*-macos-*') {
		$campName = 'libcamp.dylib'
		$waystoneName = 'libwaystone.dylib'
	} else {
		$campName = 'libcamp.so'
		$waystoneName = 'libwaystone.so'
	}
	$camp = Join-Path $Root "projects/camp-compiler/bin/lib/$folder/$campName"
	$waystone = Join-Path $Root "projects/wstn-waystone/bin/lib/$folder/$waystoneName"
	if ($target -notlike '*-macos-*') {
		$neighborCamp = Join-Path $Artifact.DirectoryName $campName
		$neighborWaystone = Join-Path $Artifact.DirectoryName $waystoneName
		if ((Test-Path -LiteralPath $neighborCamp -PathType Leaf) -and (Test-Path -LiteralPath $neighborWaystone -PathType Leaf)) {
			$camp = $neighborCamp
			$waystone = $neighborWaystone
		}
	}
	if (-not (Test-Path -LiteralPath $camp -PathType Leaf) -or -not (Test-Path -LiteralPath $waystone -PathType Leaf)) {
		throw "camp runtime: missing one of the matching runtime libraries: $camp and $waystone"
	}
	Copy-Item -LiteralPath $camp, $waystone -Destination $Destination -Force
	Copy-CampSymbols $camp, $waystone $Destination
}

# The Windows symbol files beside the binaries let a crash report of theirs name functions.
function Copy-CampSymbols([string[]] $Binaries, [string] $Destination) {
	foreach ($binary in $Binaries) {
		$symbols = [System.IO.Path]::ChangeExtension($binary, '.pdb')
		if (Test-Path -LiteralPath $symbols -PathType Leaf) { Copy-Item -LiteralPath $symbols -Destination $Destination -Force }
	}
}

# Bootstrap copies the runtime libraries beside the executables it builds; a Fresh compiler leaves them under bin/lib.
# A copy left by an earlier Bootstrap build would be taken for this build's, so remove those before building.
function Remove-CopiedCampRuntime([string] $CompilerBin, [string] $Configuration) {
	foreach ($directory in @(Get-ChildItem -LiteralPath $CompilerBin -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*_$Configuration" })) {
		foreach ($name in 'camp.dll', 'waystone.dll', 'libcamp.so', 'libwaystone.so') {
			$copy = Join-Path $directory.FullName $name
			if (Test-Path -LiteralPath $copy) { Remove-Item -Force -LiteralPath $copy }
		}
	}
}
