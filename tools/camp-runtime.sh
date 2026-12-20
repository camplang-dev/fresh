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
	if [ ! -f "$camp" ] || [ ! -f "$waystone" ]; then
		printf 'camp runtime: missing one of the matching runtime libraries:\n%s\n%s\n' "$camp" "$waystone" >&2
		return 1
	fi
	cp "$camp" "$waystone" "$destination/"
}
