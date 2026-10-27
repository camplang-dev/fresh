# Generic hierarchies — implementation plan for findings A–K

Status: rulings recorded 2026-10-27 (section 4). Nothing here is implemented.
This plans the beta work needed for beta to behave as the owner rulings require
in every situation that probe findings A–K (matrix section 8) describe.
**The bootstrap is always fixed first**: each beta step starts only once the
bootstrap bugs it lists are fixed, and every golden runs on the bootstrap
first. The bootstrap bugs are BUG-389 to BUG-400 in `dev/tests/OutstandingBugs.md`.
Remove this file when every step below is done or recorded in its ticket.

Companion: [GENERIC_HIERARCHY_MATRIX.md](GENERIC_HIERARCHY_MATRIX.md) (rows,
rulings, findings).

## 1. Where beta stands on each finding

Beta results come from the finding repros (`beta/tmp/p50/`) and a few new probes.
Bootstrap results come from the release build `dev/bin/campc` at `3c8d9238`.
An earlier round mistakenly used an Oct 22 build, so its candidate "L" was
dropped.

| # | Situation | Bootstrap bug | Beta today | Beta work |
|---|---|---|---|---|
| A | `T` in a virtual or abstract signature; overrides through a construction (`override int* get()` of `Box<int>`, `override int<byte> next(int<byte>)` of `Num<byte>`) | BUG-390 | m3 works (no override). m5 and n1 are rejected with `OVERRIDE_SHAPE_MISMATCH`; n2 (abstract) fails unlocated | 9817 (step 2) |
| B | `*this.held` on an inherited `T*` of a concrete base | BUG-391 | works | golden row only |
| C | Re-listing an interface the base implements, or one whose base interface the base implements | BUG-392 | works | golden rows only |
| D | Base capability matched by type argument, not by parameter name; concrete constructions | BUG-393 | Differently named parameters and concrete constructions with `base(...)` work. A ctor-less derived class of a concrete cap-only base runs no base constructor (`sizeof` reads 0; a witness base crashes), and a ctor-less forwarded derived class is accepted | 6ac7 (step 5) |
| E | `sizeof(T)` of an integer-represented `T` without a declaration (ruling 6), and its value (ruling 11) | BUG-394, BUG-400 | Undeclared: fails unlocated as an expression, in a generic function and for a base-ctor slot. Declared: prints the carrier size (4 for `short`), but ruling 11 says 2 | d948 (step 4) |
| F | Base and derived both retain one capability; derived ctor omits evidence the base needs | BUG-395 | Retention works. The omission fails unlocated instead of reporting the missing capability | d948 (step 4) |
| G | Explicit evidence in `base(...)` by generated name for a differently named parameter | BUG-396 | works | none |
| H | `sealed` interface implementer stored in a heap field | BUG-397 | works | golden row only (group 12) |
| I | Derived class of a retained-allocator root, with a destructor | BUG-399 | `override ~Sub()` is rejected ("must declare a within parameter"); `override ~Sub(within allocator)` fails at run time; with no derived destructor, the root destructor does not run (gap X) | step 6, no ticket yet |
| J | N into V forwarding is valid | not a bug | done | none |
| K | Interface marker on an override is a diagnostic | BUG-398 | done (`MARKER_REIMPLEMENTS_INTERFACE`) | none; see section 4 note on 16-2-15 |

Gaps found while probing, outside A–K but blocking their goldens:

- **X. `delete` skips an inherited destructor** (ticket f0c8). Deleting
  through the static type of a class that declares no destructor runs nothing;
  deleting through the root pointer works. The bootstrap is correct here, so
  this is not blocked. Cause: `semanticExecutableFindLifecycleDestroy`
  (`camp_executable_bind.camp`) looks only at the static class.
- **3d71 masks results.** A generic constructor that leaves a field unassigned
  fails unlocated, which made several first-round probes look like E or F. The
  bootstrap accepts the generic form, so this is not blocked.
- **Retained allocator free without `within`** (observation, not filed). A
  plain retained-allocator root (`Retained(within this.allocator)`) built with
  `within (a) new Retained()` and deleted outside any `within` block is freed
  through its retained allocator by beta. The bootstrap does not call the
  allocator's `free`. Doc 10 says the owning delete path frees through the
  retained field. Bootstrap bug candidate; needs owner agreement to file.

## 2. Design problems behind the gaps

### 2.1 The override relation is recomputed in eight places, and they disagree

Each of these searches "the inherited member this method overrides" itself,
comparing raw `SemanticTypeId`s, so none sees a base construction's arguments:

| Place | Match rule |
|---|---|
| `bindSemanticSignatures` override loop (`camp_signature_bind.camp`) | name + callable name + `VIRTUAL\|OVERRIDE` + raw shape → `OVERRIDE_SHAPE_MISMATCH` |
| `validateSemanticVirtualHierarchy` | name only, `VIRTUAL\|ABSTRACT\|OVERRIDE\|SEALED` → `OVERRIDE_WITHOUT_SLOT` |
| abstract-implemented check (same function's tail) | name only → `ABSTRACT_MEMBER_UNIMPLEMENTED` |
| `inheritSemanticCallSpecs`, `validateSemanticCallSpecContract`, `validateSemanticAvailabilityContract`, `validateSemanticThrownContract` | name + raw shape, each re-deriving override vs interface |
| `SemanticSignatureSet.findVirtualImplementation` → lowering `scalarVirtualImplementation`, body `bodyBaseImplementation` | owner + name + raw shape + thrown |

The rules differ on flags: the shape check ignores `ABSTRACT`, the name check
does not. That is why n2 passes declaration checks and then fails unlocated in
lowering, where no implementation is found for the abstract slot. The
four contract validators have the same raw-shape problem for generic interface
implementations. For example, a non-default callspec on `A pass(A a)` of
`Check<A: int>` is never inherited by `int<byte> pass(int<byte> a):
Check<byte>`.

Interface implementation already solved the substitution problem:
`semanticConstructedContractMatches` (`camp_erased_type.camp`) substitutes the
construction's arguments, then method generics by position. It also allows
a conversion view, which ruling 4 forbids for overrides.

**Design.** Bind the override relation once and store it, as `markedMember`
already is for interface markers:

- `SemanticSignatureDescriptor.overriddenMember` (`SemanticSignatureId`):
  the nearest inherited slot member this method implements, with an accessor.
- A new pass, `bindSemanticOverrides`, runs before `inheritSemanticCallSpecs`.
  For each `OVERRIDE`/`SEALED` method it walks the owner's base chain with
  `resolveBaseClass`, so it holds each ancestor *construction*
  (`Leaf<T>` → `Mid<T>` → `Root<T*>`). At each level it looks for a same-name,
  same-callable-name member with a slot flag (`VIRTUAL|ABSTRACT|OVERRIDE|SEALED`).
  It compares through `semanticConstructedContractMatches` with a new
  `exactOnly` parameter that skips the conversion view. The result is no
  candidate (`OVERRIDE_WITHOUT_SLOT` / `SEALED_WITHOUT_SLOT`), a same-name
  candidate with the wrong shape (`OVERRIDE_SHAPE_MISMATCH`, cause span as
  today), or a match (store `overriddenMember`). The callspec is left out of
  the match; it is checked afterwards against the relation.
- `slotRoot(id)` follows `overriddenMember` to the introducing member.
  `findVirtualImplementation(types, concrete, required)` becomes "the member of
  `concrete` whose chain reaches `slotRoot(required)`". Lowering and
  `bodyBaseImplementation` keep their calls unchanged.
- One iterator, `semanticImplementationContracts(...)`, yields the stored
  `overriddenMember` and the interface members found by the existing
  construction-aware interface lookup (`findInterfaceImplementation`). The four
  contract validators, the sealed check and the abstract-implemented check use
  it and stop matching by name.

Lowering needs no new mechanism. The vtable stores pointer-sized function
addresses (`scalarLowerVtableInit`), and an erased `T*` and a substituted
`int*`, or a `T: int` and an `int<byte>`, have the same lowered ABI. Concrete
generic interface implementations already dispatch correctly. Still to verify:
the per-method dispatch stub is typed from the slot introducer.

### 2.2 Capability evidence is decided in many places

Whether a body may use `sizeof(T)`, `typenameof(T)` or `vtableof(T: I)`, and
whether a call's slot can be filled, is answered by `semanticCallerHoldsCapability`,
`semanticSignatureHoldsCapability`, `semanticBodyHasTypenameCapability`,
`semanticExecutableHasSizeCapability`, the inline check in
`validateSemanticVtableof`, and the integer-carrier exemption inside
`semanticValidateForwardedCapability`. `validateSemanticSizeof` checks no
evidence at all, so a missing `sizeof` only fails in lowering, unlocated. In
lowering, the SIZEOF expression (`scalarLowerValue`), call slots
(`scalarLowerSizeCapability`) and erased allocation size each resolve evidence
themselves. The call path deliberately sizes a represented `T` by its carrier
(`sizedCarrier` in `scalarAppendCallCapabilities`), which ruling 11 reverses.

**Design.** One semantic query in `camp_capability_bind.camp`:

```camp
// Classifies the evidence for one capability request in a body or at a constructor-less class.
enum SemanticCapabilityEvidence { CONSTANT, HELD, MISSING, INVALID_OPERAND }
SemanticCapabilityEvidence semanticCapabilityEvidence(types, signatures, holder, kind, operand, interfaceType, target)
```

- `CONSTANT`: a concrete operand that meets its obligation (copyable for
  `sizeof`, a direct implementer for `vtableof`).
- `HELD`: the holder callable, or a constructor of its class, declares it,
  including witnesses for derived interfaces as today.
- `MISSING`: an erased parameter with no held evidence. `typenameof` and
  `vtableof` of an integer-represented parameter fall here.
- `INVALID_OPERAND`: today's `NONCOPYABLE_SIZE_ARGUMENT` /
  `WITNESS_NOT_IMPLEMENTED`.
- The undeclared `sizeof` of an integer-represented parameter (ruling 6) is
  **open** (section 4). With ruling 11 it is the size of the type argument
  (1 for `byte`, 2 for `short`), not a constant of the erased body. So it
  needs supplied evidence that the source never declares, most likely a
  hidden size slot that the compiler adds and retains for each
  integer-represented parameter.

`holder` is "none" for a constructor-less class (step 5), so only `CONSTANT`
can succeed there. Every semantic consumer above maps the result to its
existing diagnostic code. In lowering, `scalarLowerSizeCapability` becomes the
single size producer: held value, else the persisted class capability, else the
concrete layout of the type argument (never of its carrier). The SIZEOF
expression and the erased allocation path call it. Audit every consumer of
`sizedCarrier` for code that relied on the carrier size as a storage stride.
Doc 13 says carried values are stored and transported in the carrier.

### 2.3 Two implementations decide what a constructor-less class constructs

- Semantics: `bodyImplicitBaseConstructor` resolves the base constructor with
  no source arguments, through the construction. Declared constructors without
  `base(...)` use it (`semanticExecutableAppendImplicitBaseInitializer`), with
  defaults and `within`, and so does `validateSemanticBaseConstructors`.
- Lowering: `scalarInheritedConstructor` and `scalarRunInheritedConstructor`
  handle classes with **no** constructor. They take the base definition, not
  the construction, accept only a constructor with zero parameters, and pass
  no capability, default or `within` argument. A `Cap(sizeof(T))` or
  `Base(within allocator)` base is therefore silently not run.

**Design.** Semantics decides, lowering consumes:

- `semanticImplicitBaseConstruction(types, signatures, owner, target)` returns
  the base constructor and the ancestor construction, or a failure kind: the
  base needs source arguments, the base needs `within`, or the base needs
  evidence that is not `CONSTANT` under §2.2 with holder "none".
  `bodyImplicitBaseConstructor`, `validateSemanticBaseConstructors` and the
  executable binder all call it. For a constructor-less class, every failure
  is `DERIVED_CONSTRUCTOR_REQUIRED` over the base name, naming the class only
  (rulings 3 and 5). A concrete construction whose slots are all `CONSTANT`
  needs no constructor (ruling 3 refinement).
- The executable binder gives a constructor-less class's construction the same
  `BASE_INITIALIZER` value a declared `D() {}` gets, targeted at the new
  object. Lowering then fills the slots through the ordinary
  `scalarAppendCallCapabilities` with the ancestor instance. Delete
  `scalarInheritedConstructor` and `scalarRunInheritedConstructor`.

## 3. Steps

Each step is one commit per ticket, verified with the listed golden groups plus
`beta/tmp/p10/regress.sh`, and every new golden row passes on the bootstrap
before beta work on it starts.

| Step | Ticket | Waits for | Work | Goldens |
|---|---|---|---|---|
| 1 | 3d71 | — | Generic-constructor definite-assignment failure. A class field is zero-filled by the construction path, so it is not a use-before-assignment | 3d71 repro; groups 13, 16 |
| 2 | 9817 | BUG-390 | §2.1: `overriddenMember` and accessor (`camp_signature_types.camp`); `exactOnly` (`camp_erased_type.camp`); new `camp_override_bind.camp` with `bindSemanticOverrides` and `semanticImplementationContracts`; `slotRoot` and the relation-based `findVirtualImplementation` (`camp_signature_set.camp`); remove the eight searches | T-typed rows in 16-2-04 (abstract chain), 16-2-01/02 (P3 overrides), 16-2-15 shape rows; groups 05, 12, 15, 16 |
| 3 | f0c8 | — | Inherited destructor on `delete`: `semanticExecutableFindLifecycleDestroy` resolves the nearest class in the `resolveBaseClass` chain that has a destroy helper | 16-2-01 P6 extended |
| 4 | d948 | BUG-394, BUG-395, BUG-400, open question in section 4 | §2.2: `semanticCapabilityEvidence`; `validateSemanticSizeof` reports `MISSING_SIZE_CAPABILITY`; a core for `validateSemanticCallCapabilities` that `validateSemanticBaseUse` also runs for a declared constructor's implicit base initializer; `scalarLowerSizeCapability` as the single size producer; consider 2677 | 16-2-09 integer-represented rows, the 16-2-07 integer-represented base row, the 16-2-17 cap rows; groups 13, 16 |
| 5 | 6ac7 (depends on d948) | BUG-393, BUG-395 | §2.3: `semanticImplicitBaseConstruction`; base initializer for constructor-less constructions; delete the lowering copies | activate 16-2-07, 16-2-08; 16-2-16 cap-only rows |
| 6 | none yet | BUG-399 | Ruling 10: the destructor-pairing check ("must declare a within parameter…") accepts a parameterless override under a retained root; a `within` destructor overriding a parameterless slot is `OVERRIDE_SHAPE_MISMATCH` through the step 2 relation | 16-2-11 destructor row, 16-2-17 error row |
| 7 | — | BUG-391, BUG-392, BUG-397 | Beta already passes these | B row in 16-2-01, C rows in 16-2-06 and 16-2-14, H in a group 12 golden (ID to approve) |

## 4. Rulings and open items

Owner rulings, 2026-10-27 (also matrix section 6, rulings 10–12):

- **10. Finding I.** A derived class of a retained-allocator root declares a
  parameterless destructor (`override ~Sub()`), overriding the root's
  parameterless slot. Doc 10's pairing of a `within` constructor with a
  `within` destructor does not apply under a retained root; the doc update is
  the docs owner's.
- **11. `sizeof(T)`** is the size of `T`, never of its carrier: `T: int`
  constructed with `short` gives 2. Both compilers currently give 4
  (BUG-400; beta ticket d948).
- **12. The bootstrap is always fixed before beta.** No beta-first goldens.

Open:

0. **Ruling 11 conflicts with golden 04-1-35** (BETA-017). Its Regressions
   line lists "sizeof(T) reporting the size of the payload instead of the
   carrier" as a bug, and lines 273–280 assert `encSize<short>` of
   `T: long` equals `sizeof(long)`. Both compilers pass it today. BUG-400 was
   filed before this was found. If ruling 11 stands, 04-1-35 and this
   session's 16-2-09 (`Carried<byte>` prints `4`, commented "the carrier
   size") must change; otherwise BUG-400 and d948's `sizeof` criterion are
   wrong. Neither golden has been changed.
1. **How an undeclared `sizeof(T)` of an integer-represented `T` gets its
   value** (rulings 6 and 11 together; step 4). Is it a hidden size slot added
   and retained for each integer-represented parameter, or something else?
2. **Golden 16-2-15 already contains a beta-only row:** the marker on an
   override, which BUG-398 says the bootstrap accepts. Under ruling 12 it
   should come out until BUG-398 is fixed. Not changed yet.
3. **Retained free without `within`** (section 1): file as a bootstrap bug?
4. **A ticket for step 6.**

## 5. Risk

Step 2 touches every override in the suite and the lowering's slot lookup. It
is the largest change, but also the one that removes the most duplicate code.
Run groups 05, 12, 13, 15 and 16 and the full macOS regress before committing.
Steps 4 and 5 change diagnostics that existing error goldens assert, so review
each changed `.actual.txt` rather than blessing it. Step 4's change to the size
of a represented `T` can change existing goldens that print `sizeof(T)` for a
represented parameter; review each one against ruling 11.
