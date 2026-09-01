#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 3 ]; then

	echo "usage: rehearse-history-import.sh <waystone-source> <packages-source> <ignored-output-root>" >&2
	exit 64
fi

waystone_source="$1"
packages_source="$2"
output_root="$3"

if [ -e "$output_root" ]; then

	echo "history rehearsal output already exists: $output_root" >&2
	exit 65
fi

mkdir -p "$output_root"

rewrite_root_project() {
	repository="$1"
	project="$2"

	FILTER_BRANCH_SQUELCH_WARNING=1 git -C "$repository" filter-branch --force \
		--tree-filter "mkdir -p projects/$project; find . -mindepth 1 -maxdepth 1 ! -name .git ! -name projects -exec mv {} projects/$project/ \\;" \
		-- --all >/dev/null
}

git clone --no-local "$waystone_source" "$output_root/wstn-waystone" >/dev/null
git -C "$output_root/wstn-waystone" rev-list --reverse master > "$output_root/wstn-waystone/source-commits.txt"
rewrite_root_project "$output_root/wstn-waystone" wstn-waystone

for package_project in ext-ansiterm ext-argparser ext-json; do

	git clone --no-local "$packages_source" "$output_root/$package_project" >/dev/null
	git -C "$output_root/$package_project" rev-list --reverse master -- "$package_project" > "$output_root/$package_project/source-commits.txt"
	FILTER_BRANCH_SQUELCH_WARNING=1 git -C "$output_root/$package_project" filter-branch --force \
		--subdirectory-filter "$package_project" -- --all >/dev/null
	rewrite_root_project "$output_root/$package_project" "$package_project"
done

echo "history rehearsal complete: $output_root"
