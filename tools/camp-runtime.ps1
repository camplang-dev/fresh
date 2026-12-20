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
}
