# Waystone maintainer tools

Most Waystone behavior is tested by Camp `@test` declarations in the owning
module. The paired `test-wirs-docs` and `test-wirs-interruption` launchers are
the narrow exceptions.

`test-wirs-docs.sh` and `test-wirs-docs.ps1` execute the built `waystone`
process to verify its public help, input-error messages, process exit values, standard-input/output
pipes, and atomic file publication. Those operating-system process and pipe
boundaries cannot be observed faithfully from an in-process Camp `@test`.
Invoke the launcher for the host shell from the project root with `WAYSTONE`
or `-Waystone` naming the executable. The Waystone CLI maintainers own this
exception. Revisit it when Camp's portable standard library exposes child
process, pipe, and exit-status testing suitable for the `@test` runner.

`test-wirs-interruption.sh` and `test-wirs-interruption.ps1` terminate a live
assembler process and prove that an interrupted command does not publish its
destination. An in-process test cannot safely terminate its own test runner or
observe the resulting process boundary. Invoke the paired launcher for every
platform used by a Waystone CLI gate. The Waystone CLI maintainers own this
exception. Revisit it with the documentation launcher when portable child
process control becomes available to Camp tests.

The remaining scripts build, package, profile, or fetch inputs; they are
maintainer workflows rather than additional behavioral test suites.
