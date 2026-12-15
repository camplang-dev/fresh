# The PowerShell twin of smoke-dap.sh: starts the debug adapter with redirected pipes, initializes it, launches a small
# project, sets a breakpoint, runs to it, reads the stack and the locals, evaluates an expression, continues to the
# program's exit, disconnects and checks that the adapter exits with code 0.
#
#   tools\smoke-dap.ps1                    test bin\camp-dap.exe below the repository root
#   tools\smoke-dap.ps1 -Adapter PATH      test that executable instead
param([string] $Adapter)
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Adapter) { $Adapter = Join-Path $repoRoot 'bin/camp-dap.exe' }
if (-not (Test-Path -LiteralPath $Adapter -PathType Leaf)) { [Console]::Error.WriteLine("smoke-dap: no executable at $Adapter (run tools\build-release.ps1, or pass the path of a build)"); exit 2 }

$work = Join-Path $repoRoot 'tmp/smoke-dap'
if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work }
New-Item -ItemType Directory -Force -Path (Join-Path $work 'project') | Out-Null
$project = Join-Path $work 'project'
$source = Join-Path $project 'main.camp'
[IO.File]::WriteAllText((Join-Path $project 'app.campbuild'), "--artifact exec`n--name app`n--nostdlib`nmain.camp`n")
[IO.File]::WriteAllText($source, "namespace App;`n`nint add(int a, int b)`n{`n`tint sum = a + b;`n`treturn sum;`n}`n`nexport int main()`n{`n`tint x = 4;`n`tint y = add(x, 5);`n`treturn y;`n}`n")

$info = New-Object Diagnostics.ProcessStartInfo
$info.FileName = $Adapter
$info.RedirectStandardInput = $true
$info.RedirectStandardOutput = $true
$info.UseShellExecute = $false
$process = [Diagnostics.Process]::Start($info)
$utf8 = New-Object Text.UTF8Encoding($false)
$toAdapter = $process.StandardInput.BaseStream
$output = $process.StandardOutput.BaseStream
$script:seq = 0
$script:seen = New-Object Collections.Generic.List[object]

function Send-Request([string] $Command, $Arguments) {
	$script:seq++
	$message = @{ seq = $script:seq; type = 'request'; command = $Command }
	if ($null -ne $Arguments) { $message.arguments = $Arguments }
	$body = $utf8.GetBytes(($message | ConvertTo-Json -Depth 10 -Compress))
	$head = [Text.Encoding]::ASCII.GetBytes("Content-Length: $($body.Length)`r`n`r`n")
	$toAdapter.Write($head, 0, $head.Length); $toAdapter.Write($body, 0, $body.Length); $toAdapter.Flush()
	return $script:seq
}
function Read-Line {
	$bytes = New-Object Collections.Generic.List[byte]
	while ($true) {
		$next = $output.ReadByte()
		if ($next -lt 0) { throw 'smoke-dap: the adapter closed its output early' }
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
	while ($got -lt $length) { $read = $output.Read($buffer, $got, $length - $got); if ($read -le 0) { throw 'smoke-dap: short message' }; $got += $read }
	return ($utf8.GetString($buffer) | ConvertFrom-Json)
}
function Read-Until([scriptblock] $Match) {
	foreach ($message in $script:seen) { if (& $Match $message) { $script:seen.Remove($message) | Out-Null; return $message } }
	while ($true) {
		$message = Read-Message
		if (& $Match $message) { return $message }
		$script:seen.Add($message)
	}
}
function Get-Answer([string] $Command, $Arguments) {
	$id = Send-Request $Command $Arguments
	$reply = Read-Until { param($m) $m.type -eq 'response' -and $m.request_seq -eq $id }
	if (-not $reply.success) { throw "smoke-dap: $Command failed: $($reply.message)" }
	return $reply.body
}

try {
	$capabilities = Get-Answer 'initialize' @{ adapterID = 'camp' }
	if (-not $capabilities.supportsConfigurationDoneRequest) { throw 'smoke-dap: initialize did not advertise configurationDone' }
	$null = Get-Answer 'launch' @{ project = (Join-Path $project 'app.campbuild') }
	$null = Read-Until { param($m) $m.event -eq 'initialized' }
	$set = Get-Answer 'setBreakpoints' @{ source = @{ path = $source }; breakpoints = @(@{ line = 6 }) }
	if (-not $set.breakpoints[0].verified) { throw 'smoke-dap: the breakpoint was not verified' }
	$null = Get-Answer 'configurationDone' $null
	$stopped = Read-Until { param($m) $m.event -eq 'stopped' }
	if ($stopped.body.reason -ne 'breakpoint') { throw "smoke-dap: stopped for $($stopped.body.reason)" }
	$frames = (Get-Answer 'stackTrace' @{ threadId = 1 }).stackFrames
	if ($frames[0].name -ne 'App::add' -or $frames[0].line -ne 6) { throw 'smoke-dap: the stop is not in add at line 6' }
	$scopes = (Get-Answer 'scopes' @{ frameId = $frames[0].id }).scopes
	$variables = (Get-Answer 'variables' @{ variablesReference = $scopes[0].variablesReference }).variables
	if (-not ($variables | Where-Object { $_.name -eq 'sum' -and $_.value -eq '9' })) { throw 'smoke-dap: sum is not 9' }
	$result = Get-Answer 'evaluate' @{ expression = 'sum + 1'; frameId = $frames[0].id }
	if ($result.result -ne '10') { throw 'smoke-dap: sum + 1 is not 10' }
	$null = Get-Answer 'continue' @{ threadId = 1 }
	$exited = Read-Until { param($m) $m.event -eq 'exited' }
	if ($exited.body.exitCode -ne 9) { throw "smoke-dap: the program exited with $($exited.body.exitCode)" }
	$null = Read-Until { param($m) $m.event -eq 'terminated' }
	$null = Get-Answer 'disconnect' $null
	if (-not $process.WaitForExit(20000)) { $process.Kill(); throw 'smoke-dap: the adapter did not end after disconnect' }
	if ($process.ExitCode -ne 0) { throw "smoke-dap: the adapter ended with exit code $($process.ExitCode)" }
} finally {
	if (-not $process.HasExited) { $process.Kill() }
}
Write-Output "smoke-dap: passed ($Adapter)"
