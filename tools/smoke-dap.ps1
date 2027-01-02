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
New-Item -ItemType Directory -Force -Path (Join-Path $work 'project/lib') | Out-Null
$project = Join-Path $work 'project'
$source = Join-Path $project 'main.camp'
[IO.File]::WriteAllText((Join-Path $project 'app.campbuild'), "--artifact exec`n--name app`n--nostdlib`n--project-reference lib/lib.campbuild:static`nmain.camp`n")
[IO.File]::WriteAllText((Join-Path $project 'lib/lib.campbuild'), @'
--artifact static
--name leaf
--nostdlib
--import{OS_WINDOWS} natlib=kernel32
--import{SYSABI_DARWIN} natlib=System
"--import{!OS_WINDOWS && !SYSABI_DARWIN}" natlib=c
lib.camp
'@)
[IO.File]::WriteAllText((Join-Path $project 'lib/lib.camp'), @'
namespace Leaf;
requires (!OS_WINDOWS)
@import("natlib") @symbol("read") extern nint readInput(int fd, void* data, nuint size);
requires (OS_WINDOWS)
@import("natlib") @symbol("GetStdHandle") extern _stdcall void* getInput(uint kind);
requires (OS_WINDOWS)
@import("natlib") @symbol("ReadFile") extern _stdcall int readInputWindows(void* file, void* data, uint size, out uint count, void* overlapped);
export int readOne()
{
    fixed char[1] data = default;
    if (configured(OS_WINDOWS))
    {
        uint count = 0;
        if (readInputWindows(getInput(4294967286), &data[0], 1, out count, null) == 0 || count != 1)
            return -1;
    }
    else if (readInput(0, &data[0], 1) != 1)
        return -1;
    return (int)data[0];
}
'@)
[IO.File]::WriteAllText((Join-Path $project 'input.txt'), 'K')
[IO.File]::WriteAllText($source, @'
namespace App;

int add(int a, int b)
{
    int sum = a + b;
    return sum;
}

export int main(string[] args)
{
    if (args.length != 3 || args[1][0] != 'a' || args[2][0] != 'z' || Leaf::readOne() != 'K') return 29;
    int x = 4;
    int y = add(x, 5);
    return y;
}
'@)

$info = New-Object Diagnostics.ProcessStartInfo
$info.FileName = $Adapter
$info.RedirectStandardInput = $true
$info.RedirectStandardOutput = $true
$info.UseShellExecute = $false
$utf8 = New-Object Text.UTF8Encoding($false)
# The writer that .NET puts over the adapter's input takes the console's encoding, and sends that encoding's byte-order
# mark as soon as it is made. A UTF-8 console's has one, which the adapter refuses before a header.
$consoleInput = [Console]::InputEncoding
$marked = $consoleInput.GetPreamble().Length -ne 0
if ($marked) { [Console]::InputEncoding = $utf8 }
try { $process = [Diagnostics.Process]::Start($info) }
finally { if ($marked) { [Console]::InputEncoding = $consoleInput } }
$toAdapter = $process.StandardInput.BaseStream
$output = $process.StandardOutput.BaseStream
$script:seq = 0
$script:seen = New-Object Collections.Generic.List[object]
# Every message the adapter has sent, to show when the script fails.
$script:answers = New-Object Collections.Generic.List[string]
$patience = 120

function Send-Request([string] $Command, $Arguments) {
	$script:seq++
	$message = @{ seq = $script:seq; type = 'request'; command = $Command }
	if ($null -ne $Arguments) { $message.arguments = $Arguments }
	$body = $utf8.GetBytes(($message | ConvertTo-Json -Depth 10 -Compress))
	$head = [Text.Encoding]::ASCII.GetBytes("Content-Length: $($body.Length)`r`n`r`n")
	$toAdapter.Write($head, 0, $head.Length); $toAdapter.Write($body, 0, $body.Length); $toAdapter.Flush()
	return $script:seq
}
# Reads at least one byte of the adapter's output, and gives up on an adapter that stays silent.
function Read-Some([byte[]] $Buffer, [int] $Offset, [int] $Count) {
	$reading = $output.ReadAsync($Buffer, $Offset, $Count)
	if (-not $reading.Wait($patience * 1000)) { throw "smoke-dap: the adapter sent nothing for $patience seconds" }
	return $reading.Result
}
function Read-Line {
	$bytes = New-Object Collections.Generic.List[byte]
	$one = New-Object byte[] 1
	while ($true) {
		if ((Read-Some $one 0 1) -le 0) { throw 'smoke-dap: the adapter closed its output early' }
		$next = $one[0]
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
	while ($got -lt $length) { $read = Read-Some $buffer $got ($length - $got); if ($read -le 0) { throw 'smoke-dap: short message' }; $got += $read }
	$text = $utf8.GetString($buffer)
	$script:answers.Add($text)
	return ($text | ConvertFrom-Json)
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
	$null = Get-Answer 'launch' @{ project = (Join-Path $project 'app.campbuild'); cwd = $project; args = @('alpha', 'zulu'); inputFile = 'input.txt' }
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
	$null = Get-Answer 'restart' $null
	$stopped = Read-Until { param($m) $m.event -eq 'stopped' }
	if ($stopped.body.reason -ne 'breakpoint') { throw "smoke-dap: restart stopped for $($stopped.body.reason)" }
	$null = Get-Answer 'continue' @{ threadId = 1 }
	$exited = Read-Until { param($m) $m.event -eq 'exited' }
	if ($exited.body.exitCode -ne 9) { throw "smoke-dap: restarted program exited with $($exited.body.exitCode)" }
	$null = Read-Until { param($m) $m.event -eq 'terminated' }
	$null = Get-Answer 'disconnect' $null
	if (-not $process.WaitForExit(20000)) { $process.Kill(); throw 'smoke-dap: the adapter did not end after disconnect' }
	if ($process.ExitCode -ne 0) { throw "smoke-dap: the adapter ended with exit code $($process.ExitCode)" }
} catch {
	foreach ($answer in $script:answers) { [Console]::Error.WriteLine("smoke-dap: the adapter sent $answer") }
	throw
} finally {
	if (-not $process.HasExited) { $process.Kill() }
}
Write-Output "smoke-dap: passed ($Adapter)"
