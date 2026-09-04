#!/usr/bin/env bash
set -euo pipefail

module_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
output_root="$module_root/../../bin"

assert_core_layouts() {
	local header="$1"

	rg -q '^typedef uint32_t CampDocumentId;' "$header"
	rg -q '^typedef uint32_t CampProjectId;' "$header"
	rg -q '^typedef uint32_t CampSyntaxId;' "$header"
	rg -q '^typedef uint32_t CampOperationStatus;' "$header"
	rg -q '^typedef uint32_t CampDiagnosticSeverity;' "$header"
	rg -q '^typedef uint32_t CampServiceProfile;' "$header"
	rg -q '^typedef struct CampTextSpan CampTextSpan;' "$header"
	rg -q '^typedef struct CampSourceLocation CampSourceLocation;' "$header"
	rg -q '^struct CampTextSpan$' "$header"
	rg -q '^struct CampSourceLocation$' "$header"
	rg -q '^[[:space:]]+uint32_t start;' "$header"
	rg -q '^[[:space:]]+uint32_t length;' "$header"
	rg -q '^[[:space:]]+CampDocumentId document;' "$header"
	rg -q '^[[:space:]]+CampTextSpan span;' "$header"
}

"$tool" build "$module_root/camp-core.campbuild"

header="$(find "$output_root" -type f -name camp_core_api.h -print -quit)"
if [ -z "$header" ]; then

	echo "B51ABI001 missing-generated-header" >&2
	exit 1
fi

assert_core_layouts "$header"
rg -q '^export Std::Allocator as CampAllocator;' "$module_root/src/camp_core.camp"

for target in gcc-linux-x86 gcc-linux-x64; do

	"$tool" build "$module_root/camp-core.campbuild" \
		--target "$target" \
		--artifact none
	assert_core_layouts "$output_root/${target}_DEBUG/build/camp_core_private.h"
done

printf '%s\n' 'B5.1 ABI validation: passed'
