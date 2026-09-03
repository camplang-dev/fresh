param(
    [string]$Waystone = "bin/waystone.exe"
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $Waystone)) {
    throw "test-wirs-interruption: supply -Waystone with the Waystone executable"
}

New-Item -ItemType Directory -Force -Path tmp | Out-Null
$runDir = Join-Path tmp ("wirs-interruption-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $runDir | Out-Null
$source = Join-Path $runDir "large.wirs"
$output = Join-Path $runDir "interrupted.wir"

$writer = [IO.StreamWriter]::new($source, $false, [Text.UTF8Encoding]::new($false))
try {
    for ($index = 0; $index -lt 200000; $index++) {
        $writer.WriteLine("; 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
    }
    $writer.Write("T1 TYPE void`nmain PROC () -> T1`nREGISTERS T1`nRET.VOID`nmain ENDP`n")
}
finally {
    $writer.Dispose()
}

$child = Start-Process -FilePath (Resolve-Path $Waystone) -ArgumentList @("assemble", $source, "-o", $output) -PassThru -NoNewWindow
if ($child.HasExited) {
    throw "test-wirs-interruption: assembler completed before interruption"
}
Stop-Process -Id $child.Id -Force
$child.WaitForExit()
if (Test-Path $output) {
    throw "test-wirs-interruption: interrupted output was published"
}

Write-Host "WIRS interrupted publication passed in $runDir"
