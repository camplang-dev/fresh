#!/usr/bin/env bash
# PC-1, the structural portability check (plan "Portability checks"; design note PORTABLE_BUILD_OUTPUT_DESIGN.md
# section 5). A build selects no target and a `.wir` names none, so no module that analyzes, lowers, emits or
# describes a program may refer to a selected or resolved target, a target data layout or a target fact's value.
# The scan looks for the names below in the source of every scanned module (comments are not read) and fails on
# any hit outside the allow-list. It also fails when `DiagnosticLayout` (design note 4.3) reaches lowering, `.wir`
# emission or metadata.
#
# A new query of the same kind is added to NAMES in the commit that introduces it. A new allow-list entry is
# reviewed by the owner (the advisor at stage acceptance); never add one to make the scan pass.
#
# usage: tools/validate-portability.sh
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
# PC1_MODULES points the scan at another tree (tools/run-portability-fixtures.sh).
modules="${PC1_MODULES:-$repo_root/projects/camp-compiler/modules}"

# Scanned modules: every `src/*.camp` of each, except the allow-listed files. `camp-target` and
# `camp-target-waystone` (the catalog and its adapter) are the target's own and are not scanned; `camp-native` is the
# command line's only bridge to the native pipeline (portable C and the host toolchain), so it is the target's too.
scanned="camp-syntax camp-symbols camp-expansion camp-semantics camp-lowering camp-wir camp-metadata camp-service camp-build camp-workspace camp-cli"

# NAMES: name, the modules where it is still permitted (blank: none), and what it asks. Fields are separated by
# a "|". A name is matched as a whole word.
#
# `buildValues` and `requirementHoldsInBuild` are the former `configurationValues` and `requirementEnabled`
# (design note section 3: the selected configuration's values, and a fact's value, replaced by
# `requirementProves`). They hold the build's declared atoms and flags, where every target fact is false or
# symbolic, never a target's value; they stay where the analysis still reads the build's flags and are forbidden
# everywhere else. A flag is recorded as its formula and evaluated at startup against the host's target facts
# (owner decision 4; the `camp.flags` table records the formulas for the loader). A flag whose formula names no
# target fact is fully known at build, so the build-time analysis may read its value; a flag that names a target
# fact is already symbolic here (design note section 3).
names="$(cat <<'EOF'
ResolvedTarget||a selected or resolved target
TargetDataLayout||a target's data layout
getDataLayout||a target's data layout
isFactEnabled||a target fact's value
getPointerByteSize||a pointer size
getPointerByteAlignment||a pointer alignment
queryTypeSpec||a target's type specs (validity is proved from the requirement context)
queryCallSpec||a target's call specs (the WIR carries the call-spec name)
queryConversion||a target's conversion rules (the catalog is swept instead, design note 4.5)
configurationValues||the selected configuration's values (renamed buildValues, which holds no target fact)
requirementEnabled||a fact's value (replaced by requirementProves)
targetRepresentationKey||a key derived from the selected target
targetPlanKey||a key derived from the selected target
buildValues|camp-semantics camp-expansion camp-lowering camp-service|the build's declared flags; the other modules never read them
requirementHoldsInBuild|camp-semantics|a requirement read over the build's declared flags
EOF
)"

# The allow-list: files that may name the forbidden things, with the reason (design note section 5).
allowed="$(cat <<'EOF'
camp-wir/src/camp_wir_execution.camp|hands the host to the Waystone runtime; reads no fact
camp-service/src/camp_service_execution.camp|resolves the host after the WIR exists (owner ruling 2026-11-21, Q-17); Compilation holds no target
camp-cli/src/camp_cli_run.camp|the run, test and projection-tool paths resolve the host, or the target --target names, and hand it on
EOF
)"

# `DiagnosticLayout` stays in camp-semantics' diagnostics.
layout_modules="camp-lowering camp-wir camp-metadata"

status=0
fail() {
	echo "validate-portability: $1" >&2
	status=1
}

# Whole-word hits, comments removed: prints "line:name" for each.
hits_in() {
	perl -e '
		my ($pattern, $file) = @ARGV;
		open(my $in, "<", $file) or exit 0;
		while (<$in>) { s{//.*}{}; while (/\b($pattern)\b/g) { print "$.:$1\n"; } }
	' "$1" "$2"
}

all_names="$(printf '%s\n' "$names" | cut -d'|' -f1 | paste -sd'|' -)"

for module in $scanned; do
	source_directory="$modules/$module/src"
	if [ ! -d "$source_directory" ]; then
		fail "$module has no src directory to scan"
		continue
	fi
	for file in "$source_directory"/*.camp; do
		relative="$module/src/$(basename "$file")"
		if printf '%s\n' "$allowed" | cut -d'|' -f1 | grep -qxF "$relative"; then
			continue
		fi
		while IFS=: read -r line name; do
			[ -n "$name" ] || continue
			entry="$(printf '%s\n' "$names" | grep -m1 "^$name|")"
			permitted="$(printf '%s' "$entry" | cut -d'|' -f2)"
			reason="$(printf '%s' "$entry" | cut -d'|' -f3)"
			case " $permitted " in *" $module "*) continue ;; esac
			fail "$relative:$line: \`$name\` ($reason); a build selects no target"
		done < <(hits_in "$all_names" "$file")
	done
done

for module in $layout_modules; do
	for file in "$modules/$module/src"/*.camp; do
		relative="$module/src/$(basename "$file")"
		while IFS=: read -r line name; do
			[ -n "$name" ] || continue
			fail "$relative:$line: \`DiagnosticLayout\` stays in diagnostics (design note 4.3)"
		done < <(hits_in 'DiagnosticLayout' "$file")
	done
done

if [ "$status" -ne 0 ]; then
	echo "validate-portability: PC-1 failed. Remove the reference; an allow-list entry needs the owner's review." >&2
	exit 1
fi
echo "validate-portability: PC-1 passed"
