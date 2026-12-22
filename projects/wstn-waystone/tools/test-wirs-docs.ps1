param(
    [string]$Waystone = "bin/waystone.exe"
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $Waystone)) {
    throw "test-wirs-docs: supply -Waystone with the Waystone executable"
}

New-Item -ItemType Directory -Force -Path tmp | Out-Null
$runDir = Join-Path tmp ("wirs-docs-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $runDir | Out-Null

$missingError = Join-Path $runDir "missing.err"
& cmd.exe /d /c "`"$Waystone`" verify no-such-probe.wir 2> `"$missingError`""
if ($LASTEXITCODE -ne 1 -or ([IO.File]::ReadAllText($missingError).TrimEnd("`r", "`n")) -ne "waystone: cannot read 'no-such-probe.wir': file not found") {
    throw "missing input diagnostic differed"
}

$assembleHelp = & $Waystone assemble --help
if ($LASTEXITCODE -ne 0 -or ($assembleHelp -join "`n") -notmatch [regex]::Escape("Usage: waystone assemble INPUT.wirs -o OUTPUT.wir") -or ($assembleHelp -join "`n") -notmatch [regex]::Escape("Exit codes:")) {
    throw "assemble help differed"
}
$disassembleHelp = & $Waystone disassemble --help
if ($LASTEXITCODE -ne 0 -or ($disassembleHelp -join "`n") -notmatch [regex]::Escape("Usage: waystone disassemble INPUT.wir -o OUTPUT.wirs") -or ($disassembleHelp -join "`n") -notmatch [regex]::Escape("Exit codes:")) {
    throw "disassemble help differed"
}

Get-ChildItem docs/wirs/examples/*.wirs | ForEach-Object {
    $name = $_.BaseName
    $wir = Join-Path $runDir "$name.wir"
    $first = Join-Path $runDir "$name.1.wirs"
    $secondWir = Join-Path $runDir "$name.2.wir"
    $second = Join-Path $runDir "$name.2.wirs"
    & $Waystone assemble $_.FullName -o $wir
    if ($LASTEXITCODE -ne 0) { throw "assemble failed: $name" }
    & $Waystone verify $wir
    if ($LASTEXITCODE -ne 0) { throw "verify failed: $name" }
    & $Waystone disassemble $wir -o $first
    if ($LASTEXITCODE -ne 0) { throw "disassemble failed: $name" }
    & $Waystone assemble $first -o $secondWir
    if ($LASTEXITCODE -ne 0) { throw "reassembly failed: $name" }
    & $Waystone disassemble $secondWir -o $second
    if ($LASTEXITCODE -ne 0) { throw "second disassembly failed: $name" }
    if (-not [System.Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes($first), [IO.File]::ReadAllBytes($second))) {
        throw "canonical WIRS differed: $name"
    }
    if (-not [System.Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes($wir), [IO.File]::ReadAllBytes($secondWir))) {
        throw "canonical WIR differed: $name"
    }
}

& $Waystone run (Join-Path $runDir "control-flow.wir") --target host
if ($LASTEXITCODE -ne 0) { throw "control-flow example failed" }
& $Waystone run (Join-Path $runDir "data-structures.wir") --target host
if ($LASTEXITCODE -ne 0) { throw "data-structures example failed" }
& $Waystone run (Join-Path $runDir "calls.wir") --target host
if ($LASTEXITCODE -ne 41) { throw "calls example returned $LASTEXITCODE" }
& $Waystone run (Join-Path $runDir "native-call.wir") --target host
if ($LASTEXITCODE -ne 7) { throw "native-call example returned $LASTEXITCODE" }
& $Waystone run (Join-Path $runDir "multi-module-provider.wir") --target host
if ($LASTEXITCODE -ne 42) { throw "provider example returned $LASTEXITCODE" }

$helloOutput = & $Waystone run (Join-Path $runDir "hello-world.wir") --target host
if (($helloOutput -join "`n") -ne "Hello, world!" -or $LASTEXITCODE -ne 14) {
    throw "Hello World output or return value differed"
}

$helloSource = (Resolve-Path "docs/wirs/examples/hello-world.wirs").Path
$pipeImage = Join-Path $runDir "pipe.wir"
$pipeText = Join-Path $runDir "pipe.wirs"
& cmd.exe /d /c "type `"$helloSource`" | `"$Waystone`" assemble - -o - > `"$pipeImage`""
if ($LASTEXITCODE -ne 0) { throw "stdin/stdout assembly failed" }
& cmd.exe /d /c "type `"$pipeImage`" | `"$Waystone`" disassemble - -o `"$pipeText`""
if ($LASTEXITCODE -ne 0) { throw "stdin disassembly failed" }
& $Waystone verify $pipeImage
if ($LASTEXITCODE -ne 0) { throw "piped WIR verification failed" }

$malformedSource = Join-Path $runDir "malformed.wirs"
$malformedImage = Join-Path $runDir "malformed.wir"
$malformedError = Join-Path $runDir "malformed.err"
[IO.File]::WriteAllText($malformedSource, "T1 TYPE c_int`nmain PROC () -> T1`nREGISTERS T1`nINST ADD.W ABC 0, 256, 0`nmain ENDP`n", [Text.UTF8Encoding]::new($false))
& cmd.exe /d /c "`"$Waystone`" assemble `"$malformedSource`" -o `"$malformedImage`" 2> `"$malformedError`""
if ($LASTEXITCODE -eq 0 -or (Test-Path $malformedImage)) { throw "malformed assembly published output" }
if (-not ([IO.File]::ReadAllText($malformedError).Contains("${malformedSource}:4:19"))) {
    throw "malformed diagnostic did not contain the exact source span"
}

$large = New-Object Text.StringBuilder
for ($index = 0; $index -lt 20000; $index++) {
    [void]$large.AppendLine("; 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
}
[void]$large.Append("T1 TYPE void`nmain PROC () -> T1`nREGISTERS T1`nRET.VOID`nmain ENDP`n")
$largeSource = Join-Path $runDir "large.wirs"
$largeImage = Join-Path $runDir "large.wir"
[IO.File]::WriteAllText($largeSource, $large.ToString(), [Text.UTF8Encoding]::new($false))
& $Waystone assemble $largeSource -o $largeImage
if ($LASTEXITCODE -ne 0) { throw "large WIRS assembly failed" }
& $Waystone verify $largeImage
if ($LASTEXITCODE -ne 0) { throw "large WIR verification failed" }

Write-Host "WIRS documentation examples passed in $runDir"
