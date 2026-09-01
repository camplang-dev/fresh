$ErrorActionPreference = "Stop"
$moduleRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$outputRoot = Join-Path $moduleRoot "bin\fixtures"
$sourceFile = Join-Path $moduleRoot "fixtures\target_extension_fixture.c"
New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null

$names = @("valid", "wrong-abi", "truncated", "missing-callback", "callback-failure", "malicious-count", "wrong-host", "missing-entrypoint")
for ($index = 0; $index -lt $names.Count; $index++) {
	$output = Join-Path $outputRoot "$($names[$index]).dll"
	& cl.exe /nologo /LD /W4 "/DWSTN_FIXTURE_KIND=$index" $sourceFile "/Fe:$output"
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
