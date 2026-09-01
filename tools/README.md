# Beta Tools

Repository tools are portable shell and PowerShell entry points. They must keep
generated data within ignored `bin/`, `pub/`, `cache/`, or `tmp/` directories,
avoid machine-specific configuration, and produce stable diagnostics suitable
for automation.

The initial tools validate Camp source style and enforce the B1 migration scope.
Build, test, clean, bootstrap, and plan-validation entry points are introduced
as their implementation stages establish the behavior they verify.
