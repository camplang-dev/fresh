#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
plan_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
output="${1:-$repo_root/docs/plan-hashes.tsv}"

{
	printf 'file\tsha256\n'
	for plan_file in \
		1-self-hosting-program-plan.md \
		2-waystone-product-plan.md \
		3-camp-compiler-architecture-plan.md \
		B0-self-hosting-implementation-index.md \
		B1-beta-repository-and-bootstrap.md \
		B2-wir-container-and-metadata.md \
		B3-waystone-targets-and-configuration.md \
		B4-waystone-runtime-and-debugging.md \
		B5-camp-service-core-and-syntax.md \
		B6-camp-semantics-and-incremental-compilation.md \
		B7-camp-lowering-execution-and-debugging.md \
		B8-standard-library-and-sponsored-packages.md \
		B9-waystone-aot-and-artifact-production.md \
		B10-public-clients-ide-and-legacy-support.md \
		B11-self-hosting-release-and-cutover.md; do

		printf '%s\t%s\n' "$plan_file" "$(shasum -a 256 "$plan_root/$plan_file" | awk '{ print $1 }')"
	done
} > "$output"

echo "recorded $output"
