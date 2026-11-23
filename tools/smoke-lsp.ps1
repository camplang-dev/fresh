# The PowerShell twin of smoke-lsp.sh: starts the language server with redirected pipes, initializes it, opens a document
# with an error, waits for its diagnostics, asks for a hover, shuts it down and checks that it exits with code 0.
#
#   tools\smoke-lsp.ps1                    test bin\camp-lsp.exe below the repository root
#   tools\smoke-lsp.ps1 -Server PATH       test that executable instead
#
# Traces go to a scratch folder (CAMP_LSP_TRACE_DIR), never to the user's application data folder.
param([string] $Server)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Server) { $Server = Join-Path $repoRoot 'bin/camp-lsp.exe' }
if (-not (Test-Path -LiteralPath $Server -PathType Leaf)) { [Console]::Error.WriteLine("smoke-lsp: no executable at $Server (run tools\build-release.ps1, or pass the path of a build)"); exit 2 }

$work = Join-Path $repoRoot 'tmp/smoke-lsp'
if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work }
New-Item -ItemType Directory -Force -Path (Join-Path $work 'project'), (Join-Path $work 'traces') | Out-Null
$source = Join-Path $work 'project/main.camp'
[IO.File]::WriteAllText((Join-Path $work 'project/app.campbuild'), "--artifact exec`n--name app`n--nostdlib`nmain.camp`n")
[IO.File]::WriteAllText($source, "namespace App;`n`nint main()`n{`n`treturn missing;`n}`n")

$info = New-Object Diagnostics.ProcessStartInfo
$info.FileName = $Server
$info.RedirectStandardInput = $true
$info.RedirectStandardOutput = $true
$info.UseShellExecute = $false
$info.EnvironmentVariables['CAMP_LSP_TRACE_DIR'] = Join-Path $work 'traces'
$process = [Diagnostics.Process]::Start($info)
$utf8 = New-Object Text.UTF8Encoding($false)
$toServer = $process.StandardInput.BaseStream
$output = $process.StandardOutput.BaseStream

function Send-Message($message) {
	$body = $utf8.GetBytes(($message | ConvertTo-Json -Depth 10 -Compress))
	$head = [Text.Encoding]::ASCII.GetBytes("Content-Length: $($body.Length)`r`n`r`n")
	$toServer.Write($head, 0, $head.Length); $toServer.Write($body, 0, $body.Length); $toServer.Flush()
}
function Read-Line {
	$bytes = New-Object Collections.Generic.List[byte]
	while ($true) {
		$next = $output.ReadByte()
		if ($next -lt 0) { throw 'smoke-lsp: the server closed its output early' }
		if ($next -eq 10) { return [Text.Encoding]::ASCII.GetString($bytes.ToArray()).TrimEnd("`r") }
		$bytes.Add([byte] $next)
	}
}
function Read-Message {
	$length = 0
	while ($true) {
		$line = Read-Line
		if ($line -eq '') { break }
		if ($line -match '^(?i)content-length:\s*(\d+)') { $length = [int] $Matches[1] }
	}
	$buffer = New-Object byte[] $length
	$got = 0
	while ($got -lt $length) { $read = $output.Read($buffer, $got, $length - $got); if ($read -le 0) { throw 'smoke-lsp: short message' }; $got += $read }
	return ($utf8.GetString($buffer) | ConvertFrom-Json)
}
function Read-Until([scriptblock] $Match) {
	while ($true) { $message = Read-Message; if (& $Match $message) { return $message } }
}

try {
	$uri = ([Uri] $source).AbsoluteUri
	Send-Message @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ processId = $null; rootUri = $null; capabilities = @{} } }
	$reply = Read-Until { param($m) $m.id -eq 1 }
	if (-not $reply.result.capabilities.hoverProvider) { throw 'smoke-lsp: initialize did not advertise hover' }
	Send-Message @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
	$text = [IO.File]::ReadAllText($source)
	Send-Message @{ jsonrpc = '2.0'; method = 'textDocument/didOpen'; params = @{ textDocument = @{ uri = $uri; languageId = 'camp'; version = 1; text = $text } } }
	$published = Read-Until { param($m) $m.method -eq 'textDocument/publishDiagnostics' }
	if (-not ($published.params.diagnostics | Where-Object { $_.code -eq 'SEMANTIC_UNRESOLVED_NAME' })) { throw 'smoke-lsp: the unresolved name was not diagnosed' }
	Send-Message @{ jsonrpc = '2.0'; id = 2; method = 'textDocument/hover'; params = @{ textDocument = @{ uri = $uri }; position = @{ line = 2; character = 5 } } }
	$hover = Read-Until { param($m) $m.id -eq 2 }
	if ($hover.error) { throw 'smoke-lsp: hover answered an error' }
	Send-Message @{ jsonrpc = '2.0'; id = 3; method = 'shutdown' }
	$null = Read-Until { param($m) $m.id -eq 3 }
	Send-Message @{ jsonrpc = '2.0'; method = 'exit' }
	if (-not $process.WaitForExit(20000)) { $process.Kill(); throw 'smoke-lsp: the server did not end after exit' }
	if ($process.ExitCode -ne 0) { throw "smoke-lsp: the server ended with exit code $($process.ExitCode)" }
} finally {
	if (-not $process.HasExited) { $process.Kill() }
}
$traces = @(Get-ChildItem -LiteralPath (Join-Path $work 'traces') -Filter 'camp-lsp-*.jsonl' | Where-Object { $_.Length -gt 0 })
if ($traces.Count -lt 1) { throw "smoke-lsp: the server wrote no trace file under $work/traces" }
Write-Output "smoke-lsp: passed ($Server)"
