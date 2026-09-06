# Camp Packages

`camp-packages` resolves immutable source-project and WIR dependency inputs.
Ordinary resolution is read-only: it verifies the portable lock, WIR SHA-256,
language/runtime compatibility, and complete Camp metadata before exposing any
declaration. Public metadata is imported lazily by stable declaration key.

Discovery, acquisition, restore, and lock mutation remain explicit host actions;
this module does not perform them as a side effect of build or editor queries.
