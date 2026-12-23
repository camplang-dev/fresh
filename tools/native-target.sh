# Sourced by the build and test scripts. A Fresh compiler builds portable WIR unless it is told otherwise; Bootstrap
# builds native output and has no `host` target. Prints the options that make the compiler named by $1 build for this host.
native_target_options() {
	case "$("$1" build --help 2>&1)" in
		*'MODULE:host'*) printf '%s\n' '--target host' ;;
	esac
}
