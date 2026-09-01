param(
	[string] $Inventory,
	[string] $Ledger,
	[switch] $Fixture
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$planRoot = (Resolve-Path (Join-Path $repoRoot '..')).Path

if ([string]::IsNullOrEmpty($Inventory)) { $Inventory = Join-Path $repoRoot 'docs/plan-inventory.tsv' }
if ([string]::IsNullOrEmpty($Ledger)) { $Ledger = Join-Path $repoRoot 'docs/plan-closure-ledger.tsv' }

function FailPlan([string] $Code, [string] $Message) {
	[Console]::Error.WriteLine("$Code $Message")
	exit 1
}

function Add-InventoryRow([System.Collections.Generic.List[string]] $Rows, [string] $Id, [string] $Source, [int] $Line, [string] $Text) {
	$Rows.Add("$Id`t$Source`t$Line`t$($Text.Replace("`t", ' '))")
}

if (-not $Fixture) {
	$rows = [System.Collections.Generic.List[string]]::new()
	$rows.Add("id`tsource`tline`ttext")
	$architectureFiles = @('1-self-hosting-program-plan.md', '2-waystone-product-plan.md', '3-camp-compiler-architecture-plan.md')
	foreach ($file in $architectureFiles) {
		$path = Join-Path $planRoot $file
		if (-not (Test-Path $path)) { FailPlan 'PLAN001' "missing-authority-file $file" }
		$lineNumber = 0
		foreach ($line in Get-Content $path) {
			$lineNumber++
			if ($line -match '^- \[[ xX]\] \*\*([A-Za-z0-9.-]+)\*\* (.*)$') {
				Add-InventoryRow $rows $Matches[1] $file $lineNumber $Matches[2]
			}
		}
	}

	$b0Name = 'B0-self-hosting-implementation-index.md'
	$b0Path = Join-Path $planRoot $b0Name
	$lineNumber = 0
	foreach ($line in Get-Content $b0Path) {
		$lineNumber++
		if ($line -match '^\| \[[ xX]\] \| (B[0-9]+\.[0-9]+) \| (.*?) \|') {
			Add-InventoryRow $rows $Matches[1] $b0Name $lineNumber $Matches[2]
		}
		if ($line -match '^- \[[ xX]\] \*\*(B[0-9]+) segment gate complete\*\*') {
			Add-InventoryRow $rows "$($Matches[1]).GATE" $b0Name $lineNumber 'segment gate complete'
		}
	}

	for ($number = 1; $number -le 11; $number++) {
		$plan = Get-ChildItem -Path $planRoot -File -Filter "B$number-*.md" | Select-Object -First 1
		if ($null -eq $plan) { FailPlan 'PLAN001' "missing-authority-file B$number-*.md" }
		$stage = ''
		$criterion = 0
		$inCriteria = $false
		$lineNumber = 0
		foreach ($line in Get-Content $plan.FullName) {
			$lineNumber++
			if ($line -match '^## (B[0-9]+\.[0-9]+) ') { $stage = $Matches[1]; $criterion = 0; $inCriteria = $false }
			if ($line -eq 'Completion criteria:') { $inCriteria = $true; continue }
			if ($line -match '^## ') { $inCriteria = $false }
			if ($inCriteria -and $line -match '^- \[[ xX]\] (.*)$') {
				$criterion++
				Add-InventoryRow $rows ("{0}.C{1:d2}" -f $stage, $criterion) $plan.Name $lineNumber $Matches[1]
			}
		}
	}

	$actualInventory = Join-Path $repoRoot 'tmp/plan-inventory.actual.ps1.tsv'
	[System.IO.File]::WriteAllLines($actualInventory, $rows)
	if ((Get-Content $Inventory -Raw) -ne (Get-Content $actualInventory -Raw)) { FailPlan 'PLAN010' 'inventory-out-of-date' }

	$hashRows = [System.Collections.Generic.List[string]]::new()
	$hashRows.Add("file`tsha256")
	$hashFiles = $architectureFiles + @($b0Name) + (1..11 | ForEach-Object { (Get-ChildItem -Path $planRoot -File -Filter "B$_-*.md" | Select-Object -First 1).Name })
	foreach ($file in $hashFiles) {
		$hashRows.Add("$file`t$((Get-FileHash -Algorithm SHA256 (Join-Path $planRoot $file)).Hash.ToLowerInvariant())")
	}
	$actualHashes = Join-Path $repoRoot 'tmp/plan-hashes.actual.ps1.tsv'
	[System.IO.File]::WriteAllLines($actualHashes, $hashRows)
	if ((Get-Content (Join-Path $repoRoot 'docs/plan-hashes.tsv') -Raw) -ne (Get-Content $actualHashes -Raw)) { FailPlan 'PLAN011' 'plan-hashes-out-of-date' }
}

if (-not (Test-Path $Inventory) -or -not (Test-Path $Ledger)) { FailPlan 'PLAN001' 'missing-ledger-input' }
$known = @{}
$inventoryLines = Get-Content $Inventory
foreach ($line in $inventoryLines | Select-Object -Skip 1) {
	if ($line.Length -eq 0) { continue }
	$id = $line.Split("`t")[0]
	if ($known.ContainsKey($id)) { FailPlan 'PLAN101' "duplicate-inventory-id $id" }
	$known[$id] = $true
}

$validStatuses = @('OPEN', 'COMPLETE', 'NO_LONGER_RELEVANT', 'SUBSUMED', 'APPROVED_OMISSION')
$seen = @{}
foreach ($line in (Get-Content $Ledger | Select-Object -Skip 1)) {
	if ($line.Length -eq 0) { continue }
	$parts = $line.Split("`t")
	$id = $parts[0]
	$status = if ($parts.Length -gt 1) { $parts[1] } else { '' }
	$rationale = if ($parts.Length -gt 2) { $parts[2] } else { '' }
	$evidence = if ($parts.Length -gt 3) { $parts[3] } else { '' }
	$subsumedBy = if ($parts.Length -gt 4) { $parts[4] } else { '' }
	if ($seen.ContainsKey($id)) { FailPlan 'PLAN102' "duplicate-closure-id $id" }
	$seen[$id] = $true
	if (-not $known.ContainsKey($id)) { FailPlan 'PLAN103' "unrecognized-closure-id $id" }
	if ($validStatuses -notcontains $status) { FailPlan 'PLAN104' "invalid-closure-status $id" }
	if ($status -eq 'SUBSUMED' -and ([string]::IsNullOrEmpty($subsumedBy) -or -not $known.ContainsKey($subsumedBy) -or $subsumedBy -eq $id)) { FailPlan 'PLAN105' "invalid-subsumption $id" }
	if (($status -in @('NO_LONGER_RELEVANT', 'SUBSUMED', 'APPROVED_OMISSION')) -and ([string]::IsNullOrEmpty($rationale) -or [string]::IsNullOrEmpty($evidence))) { FailPlan 'PLAN106' "incomplete-closure-record $id" }
}
foreach ($id in $known.Keys) { if (-not $seen.ContainsKey($id)) { FailPlan 'PLAN107' "missing-closure-id $id" } }

if (-not $Fixture) {
	$decisionRows = Get-Content (Join-Path $repoRoot 'docs/decision-inventory.tsv') | Select-Object -Skip 1
	if ($decisionRows.Count -ne 31) { FailPlan 'PLAN111' "decision-count $($decisionRows.Count)" }
	$decisionIds = @{}
	foreach ($line in $decisionRows) {
		$parts = $line.Split("`t")
		if ($decisionIds.ContainsKey($parts[0])) { FailPlan 'PLAN109' "duplicate-decision-id $($parts[0])" }
		$decisionIds[$parts[0]] = $true
		if ($parts.Length -lt 6 -or [string]::IsNullOrEmpty($parts[1]) -or [string]::IsNullOrEmpty($parts[2]) -or [string]::IsNullOrEmpty($parts[3]) -or [string]::IsNullOrEmpty($parts[4])) { FailPlan 'PLAN110' "incomplete-decision-record $($parts[0])" }
	}
}

Write-Output 'plan validation: passed'
