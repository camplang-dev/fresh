#!/usr/bin/env bash
# Covers tools/validate-portability.sh (PC-1) on small module trees: what it must pass and what it must fail.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-portability.sh"
scratch="$repo_root/tmp/run-portability-fixtures"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT

modules="camp-syntax camp-symbols camp-expansion camp-semantics camp-lowering camp-wir camp-metadata camp-service camp-build camp-workspace camp-cli"

fresh() {
	rm -rf "$work/tree"
	local each
	for each in $modules; do
		mkdir -p "$work/tree/$each/src"
		printf 'namespace Camp;\n\n// A comment may name ResolvedTarget and isFactEnabled.\nint %s_value() => 1;\n' "${each//-/_}" \
			> "$work/tree/$each/src/${each//-/_}_clean.camp"
	done
}

# expect_pass|expect_fail NAME MODULE FILE TEXT
check() {
	local expectation="$1" name="$2" module="$3" file="$4" text="$5"
	fresh
	if [ -n "$file" ]; then
		printf 'namespace Camp;\n%s\n' "$text" > "$work/tree/$module/src/$file"
	fi
	if PC1_MODULES="$work/tree" "$validator" > "$work/out.txt" 2>&1; then result=pass; else result=fail; fi
	if [ "$result" != "$expectation" ]; then
		echo "portability fixture '$name': expected $expectation, got $result" >&2
		cat "$work/out.txt" >&2
		exit 1
	fi
}

check pass 'clean tree' camp-semantics '' ''
check fail 'target in analysis' camp-semantics camp_bad.camp 'ResolvedTarget* target;'
check fail 'fact read in lowering' camp-lowering camp_bad.camp 'bool x = target.isFactEnabled("A");'
check fail 'retired name' camp-semantics camp_bad.camp 'SyntaxConfigurationValue[] configurationValues;'
check fail 'retired name, requirementEnabled' camp-expansion camp_bad.camp 'bool x = requirementEnabled("A");'
check fail 'layout query' camp-metadata camp_bad.camp 'uint x = getDataLayout();'
check fail 'target in the cli build path' camp-cli camp_cli_compile.camp 'ResolvedTarget* target;'
check fail 'target in camp-build' camp-build camp_bad.camp 'ResolvedTarget* target;'
check pass 'build values where permitted' camp-semantics camp_ok.camp 'SyntaxConfigurationValue[] buildValues;'
check fail 'build values in emission' camp-wir camp_bad.camp 'SyntaxConfigurationValue[] buildValues;'
check fail 'requirement over build flags in lowering' camp-lowering camp_bad.camp 'bool x = requirementHoldsInBuild("A");'
check pass 'target in the service execution file' camp-service camp_service_execution.camp 'ResolvedTarget* target;'
check pass 'target in the cli run file' camp-cli camp_cli_run.camp 'ResolvedTarget* target;'
check pass 'target in the wir execution file' camp-wir camp_wir_execution.camp 'ResolvedTarget* target;'
check fail 'target in another service file' camp-service camp_service_compilation.camp 'ResolvedTarget* target;'
check fail 'DiagnosticLayout in lowering' camp-lowering camp_bad.camp 'DiagnosticLayout layout;'
check pass 'DiagnosticLayout in semantics' camp-semantics camp_ok.camp 'DiagnosticLayout layout;'
check pass 'a longer name is not the name' camp-semantics camp_ok.camp 'int ResolvedTargetCount;'

echo "portability fixtures: passed"
