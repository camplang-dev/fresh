$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$planRoot = (Resolve-Path (Join-Path $repoRoot 'journals/plans')).Path

function FailPlan([string] $Code, [string] $Message) {
	[Console]::Error.WriteLine("$Code $Message")
	exit 1
}

function Add-PlanCriterion(
	[System.Collections.Generic.Dictionary[string, string]] $Criteria,
	[string] $Id,
	[string] $Source,
	[int] $Line
) {
	if ([string]::IsNullOrEmpty($Id)) { FailPlan 'PLAN101' "malformed-plan-criterion $Source`:$Line" }
	if ($Criteria.ContainsKey($Id)) { FailPlan 'PLAN102' "duplicate-plan-criterion $Id" }
	$Criteria[$Id] = "$Source`:$Line"
}

$criteria = [System.Collections.Generic.Dictionary[string, string]]::new()
$architectureFiles = @(
	'1-self-hosting-program-plan.md',
	'2-waystone-product-plan.md',
	'3-camp-compiler-architecture-plan.md'
)

foreach ($file in $architectureFiles) {
	$path = Join-Path $planRoot $file
	if (-not (Test-Path $path)) { FailPlan 'PLAN001' "missing-authority-file $file" }
	$lineNumber = 0
	foreach ($line in Get-Content $path) {
		$lineNumber++
		if ($line -match '^- \[[ xX]\] \*\*([A-Za-z0-9.-]+)\*\* ') {
			Add-PlanCriterion $criteria $Matches[1] $file $lineNumber
		}
	}
}

$b0Name = 'B0-self-hosting-implementation-index.md'
$b0Path = Join-Path $planRoot $b0Name
if (-not (Test-Path $b0Path)) { FailPlan 'PLAN001' "missing-authority-file $b0Name" }
$lineNumber = 0
foreach ($line in Get-Content $b0Path) {
	$lineNumber++
	if ($line -match '^\| \[[ xX]\] \| (B[0-9]+\.[0-9]+) \|') {
		Add-PlanCriterion $criteria $Matches[1] $b0Name $lineNumber
	}
	if ($line -match '^- \[[ xX]\] \*\*(B[0-9]+) segment gate complete\*\*') {
		Add-PlanCriterion $criteria "$($Matches[1]).GATE" $b0Name $lineNumber
	}
}

for ($number = 1; $number -le 11; $number++) {
	$plans = @(Get-ChildItem -Path $planRoot -File -Filter "B$number-*.md")
	if ($plans.Count -ne 1) { FailPlan 'PLAN001' "expected-one-authority-file B$number-*.md" }
	$plan = $plans[0]
	$stage = ''
	$criterion = 0
	$inCriteria = $false
	$lineNumber = 0
	foreach ($line in Get-Content $plan.FullName) {
		$lineNumber++
		if ($line -match '^## (B[0-9]+\.[0-9]+) ') {
			$stage = $Matches[1]
			$criterion = 0
			$inCriteria = $false
		}
		if ($line -eq 'Completion criteria:') { $inCriteria = $true; continue }
		if ($line -match '^## ') { $inCriteria = $false }
		if ($inCriteria -and $line -match '^- \[[ xX]\] ') {
			$criterion++
			Add-PlanCriterion $criteria ("{0}.C{1:d2}" -f $stage, $criterion) $plan.Name $lineNumber
		}
	}
}

Write-Output 'plan validation: passed'
