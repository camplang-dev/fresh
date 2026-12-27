# Target specifications, conversions, and FFI plans

A specification is declared once. What it does on a target is said by an entry,
which any extension can add. A source compiler enumerates spellings from a
frozen `TargetCatalog`; it asks a selected `TargetContext` for concrete behavior
and does not reproduce a target rule table.

## Declaration and selection model

A type or call specification is an entity with its spelling and the places where
it can be written, such as pointers only. Two extensions can both declare a
spelling when the declarations agree. When they don't, loading the second one
fails and names both.

A `TargetSpecEntryDeclaration` says what a specification does. It has:

- the specification, or the two of a conversion;
- one target, or none for every target;
- a guard: an expression over facts with `!`, `^`, `&&`, `||` and parentheses,
  which bind in that order, `!` the tightest. It sees the facts of a target
  itself, not those of its variants;
- the behavior: a width and the const and volatile qualifiers that a type
  requires or forbids, the convention, stack cleanup and symbol decoration of a
  call, or the classification of a conversion;
- a plan key for the extension's runtime hook; and
- the C spelling.

A target can have one entry for each specification and conversion. Registration
fails, and takes back everything it added, when two entries hold for one target,
when a guard is malformed, or when it names a fact that no extension declares.

A known spelling without an entry for the selected target is inapplicable, not
unknown. A specification with no entry on any target can't be used anywhere. Queries also report malformed, const-required, volatile-required,
const-forbidden, and volatile-forbidden uses. A conversion query whose operand
shape differs from the entry is malformed rather than silently reclassified.

An extension that supports `_cdecl` on its own target only adds an entry:

```camp
TargetSpecEntryDeclaration[] entries = {
	{ .kind = CALL, .spec = "_cdecl", .guard = "OS_ANDROID && ARCH_X86", .flags = (uint)TargetCallingConvention.CDECL },
};
```

## The C spelling

A C tree and a public header define `WSTN_CDECL` and `WSTN_STDCALL` by the C
compiler, the same way for every library. The built-in entries agree with that.

- An entry that spells `_cdecl` or `_stdcall` differently wins on its target. A
  tree redefines the macro there, and a public header uses a macro of its own,
  such as `HL_STDCALL_CALL`. An entry without a spelling changes nothing.
- Any other specification has its own macro, `WSTN_REGCALL` for `_regcall` in a
  tree and `HL_REGCALL_CALL` in a public header. It is defined only on targets
  whose entry gives a spelling, or has the C convention without one. A function
  with it on another target is refused.

A C tree is written for the built-in targets only, so an entry matters to C when
it is for one of them.

## Built-in specifications

The built-in extension declares the pointer specs `_near`, `_far`, and `_huge`,
all for Windows, and these call specs:

| Spec | Targets |
|---|---|
| `_cdecl` | Windows; 32-bit x86 Linux |
| `_stdcall` | Windows |
| `_pascal` | 16-bit Windows |
| `_sysv` | 64-bit x86 Linux and macOS |
| `_msabi` | every 64-bit x86 target |
| `_fastcall` | 32- and 64-bit Windows |

`_msabi` is the Win64 convention: what 64-bit Windows does anyway, and a
convention of its own on Linux and macOS, where the interpreter's call stubs and
callback trampolines make it too.

`_fastcall` is a convention of its own on 32-bit x86, where the first two integer
and pointer arguments travel in registers. 64-bit Windows accepts it and means its
ordinary convention.

- The pointer specs have distinct representation keys on Windows X16.
- The same specs and all their conversion plans are no-ops on Windows x86/x64.
- `_near` to `_far` and `_far` to `_huge` are implicit.
- `_far` to `_near` and `_huge` to `_near` are unsafe.
- `_huge` to `_far` is explicit and `_near` to `_huge` is forbidden.
- Call plans report calling convention, stack cleanup, argument order, symbol
  decoration, and an opaque runtime invocation key.

These classifications are target data rather than Camp language rules. An
extension may declare different specs and classifications with the same records.

## Runtime hooks

`TargetContext.runtimeConversion` and `TargetContext.invokeFfi` route an
applicable rule to the provider identity retained in that rule. Requests contain
only native pointers, byte counts, a function address for FFI, and the selected
plan key. Results contain byte counts and extension-defined status detail.
Neither interface exposes a Camp type, symbol, overload, or syntax concept.

Forbidden or inapplicable rules never reach a callback. Missing hooks and
unimplemented backends return structured operation statuses instead of throwing.
