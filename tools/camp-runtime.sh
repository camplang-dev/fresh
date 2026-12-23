# Copies the matching Camp and Waystone runtime libraries beside a staged compiler.
copy_camp_runtime() {
	local root="$1" artifact="$2" destination="$3"
	local bin_dir=${artifact%/*}
	local target_profile=${bin_dir##*/}
	local profile=${target_profile##*_}
	local target=${target_profile%_*}
	local camp_name waystone_name
	case "$profile" in DEBUG|RELEASE) ;; *) echo "camp runtime: expected a Debug or Release compiler artifact at $artifact" >&2; return 1 ;; esac
	case "$target" in
		*-windows-*) camp_name=camp.dll; waystone_name=waystone.dll ;;
		*-macos-*) camp_name=libcamp.dylib; waystone_name=libwaystone.dylib ;;
		*) camp_name=libcamp.so; waystone_name=libwaystone.so ;;
	esac
	local folder="${target}_shared_${profile}"
	local camp="$root/projects/camp-compiler/bin/lib/$folder/$camp_name"
	local waystone="$root/projects/wstn-waystone/bin/lib/$folder/$waystone_name"
	if [[ "$target" != *-macos-* && -f "$bin_dir/$camp_name" && -f "$bin_dir/$waystone_name" ]]; then
		camp="$bin_dir/$camp_name"
		waystone="$bin_dir/$waystone_name"
	elif [[ "$target" = *-macos-* ]]; then
		local dependency dependencies
		dependencies="$(camp_macos_dependencies "$artifact")" || return
		while IFS= read -r dependency; do
			case "$dependency" in
				/*/libcamp.dylib) camp="$dependency" ;;
				/*/libwaystone.dylib) waystone="$dependency" ;;
			esac
		done <<< "$dependencies"
	fi
	if [ ! -f "$camp" ] || [ ! -f "$waystone" ]; then
		printf 'camp runtime: missing one of the matching runtime libraries:\n%s\n%s\n' "$camp" "$waystone" >&2
		return 1
	fi
	cp "$camp" "$waystone" "$destination/" || return
	relocate_camp_runtime "$artifact" "$destination/$camp_name" "$destination/$waystone_name"
}

camp_macos_dependencies() {
	local listing
	listing="$(otool -L "$1")" || return
	sed -En 's/^[[:space:]]*(.*\/lib(camp|waystone)\.dylib) \(compatibility version .*/\1/p' <<< "$listing"
}

# Keeps staged tools and their libraries usable after the build directories are removed.
relocate_camp_runtime() {
	local artifact="$1"
	shift
	case "${artifact%/*}" in *-macos-*) ;; *) return 0 ;; esac
	local file dependency dependencies replacement
	local -a changes
	for file in "$@"; do
		changes=()
		dependencies="$(camp_macos_dependencies "$file")" || return
		while IFS= read -r dependency; do
			[ -n "$dependency" ] || continue
			replacement="@rpath/${dependency##*/}"
			[ "$dependency" = "$replacement" ] || changes+=(-change "$dependency" "$replacement")
		done <<< "$dependencies"
		case "$file" in
			*.dylib) changes+=(-id "@rpath/${file##*/}") ;;
		esac
		# A staged image loads only what is beside it, so it names no build folder.
		local rpath rpaths
		rpaths="$(otool -l "$file" | sed -En 's/^[[:space:]]+path (\/.*) \(offset [0-9]+\)$/\1/p' | sort -u)" || return
		while IFS= read -r rpath; do
			[ -z "$rpath" ] || changes+=(-delete_rpath "$rpath")
		done <<< "$rpaths"
		# Every image searches its own directory, so a library finds its sibling whichever image loads it first, and an
		# external client only needs an rpath (or the library directory) to link either library.
		if ! otool -l "$file" | grep -A2 LC_RPATH | grep -q 'path @loader_path '; then
			changes+=(-add_rpath @loader_path)
		fi
		if [ "${#changes[@]}" -ne 0 ]; then
			install_name_tool "${changes[@]}" "$file" || return
			codesign --force --sign - "$file" || return
		fi
	done
}

# Bootstrap copies the runtime libraries beside the executables it builds; a Fresh compiler leaves them under bin/lib.
# A copy left by an earlier Bootstrap build would be taken for this build's, so remove those before building.
remove_copied_camp_runtime() { # COMPILER_BIN DEBUG|RELEASE
	rm -f "$1"/*_"$2"/camp.dll "$1"/*_"$2"/waystone.dll "$1"/*_"$2"/libcamp.so "$1"/*_"$2"/libwaystone.so
}
