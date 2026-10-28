# Generic hierarchies — implementation plan for findings A–K

Status: rulings recorded 2026-10-27 (section 4). Steps 2 to 7 are done; every row has a golden.
This plans the beta work needed for beta to behave as the owner rulings require
in every situation that probe findings A–K (matrix section 8) describe.
**The bootstrap is always fixed first**: each beta step starts only once the
bootstrap bugs it lists are fixed, and every golden runs on the bootstrap
first. The bootstrap bugs are BUG-389 to BUG-399 in `dev/tests/OutstandingBugs.md`.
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
| A | `T` in a virtual or abstract signature; overrides through a construction (`override int* get()` of `Box<int>`, `override int<byte> next(int<byte>)` of `Num<byte>`) | BUG-390 | done in step 2 (9817): `m5`, `n1`, `n2` build and dispatch through the base construction; T-typed rows are in 16-2-01, 16-2-02, 16-2-04 and 16-2-15 | none |
| B | `*this.held` on an inherited `T*` of a concrete base | BUG-391 | works | golden row in 16-2-01 (done, step 7) |
| C | Re-listing an interface the base implements, or one whose base interface the base implements | BUG-392 | works | golden rows in 16-2-06 and 16-2-14 (done, step 7) |
| D | Base capability matched by type argument, not by parameter name; concrete constructions | BUG-393 | Differently named parameters and concrete constructions with `base(...)` work. A ctor-less derived class of a concrete cap-only base runs no base constructor (`sizeof` reads 0; a witness base crashes), and a ctor-less forwarded derived class is accepted | 6ac7 (step 5) |
| E | `sizeof(T)` of an integer-represented `T` without a declaration (ruling 6) | BUG-394 | Undeclared: fails unlocated as an expression, in a generic function and for a base-ctor slot. Declared: prints the representation width (4 for `short` under `T: int`), which is correct (ruling 11) | d948 (step 4) |
| F | Base and derived both retain one capability; derived ctor omits evidence the base needs | BUG-395 | Retention works. The omission fails unlocated instead of reporting the missing capability | d948 (step 4) |
| G | Explicit evidence in `base(...)` by generated name for a differently named parameter | BUG-396 | works | none |
| H | `sealed` interface implementer stored in a heap field | BUG-397 | works | golden 12-1-35 (done, step 7) |
| I | Derived class of a retained-allocator root, with a destructor | BUG-399 | fixed in step 6: `override ~Sub()` is accepted and frees once through the retained allocator whichever class the pointer names; `override ~Sub(within allocator)` is `OVERRIDE_SHAPE_MISMATCH`; the pairing check applies to root classes only | none |
| J | N into V forwarding is valid | not a bug | done | none |
| K | Interface marker on an override is a diagnostic | BUG-398 | done (`MARKER_REIMPLEMENTS_INTERFACE`); the bootstrap now agrees, so the 16-2-15 marker row is on both | none |

Gaps found while probing, outside A–K but blocking their goldens:

- **X. `delete` skips an inherited destructor** (ticket f0c8, fixed in step 3). Deleting
  through the static type of a class that declares no destructor runs nothing;
  deleting through the root pointer works. The bootstrap is correct here, so
  this is not blocked. Cause: `semanticExecutableFindLifecycleDestroy`
  (`camp_executable_bind.camp`) looks only at the static class.
- **Step 2 probes found three bootstrap problems**, filed 2026-10-27 as L
  BUG-401, M BUG-402 and N BUG-403, **all fixed** the same day (probes in
  `beta/tmp/p53/bugs/`, which now run on the rebuilt bootstrap and print 1, 250,
  201, 2, 201 and 3):
  - **L. Stack overflow.** A derived generic class that names its type
    parameter like its base and overrides a method whose signature mentions it
    (`sealed class Tagged<T>: Box<T> { override T* peek() ... }`).
  - **M. Inherited integer-carried field.** Reading `this.value` of an
    integer-carried base field from a derived class emitted C that returned a
    `void*` from an `int` function.
  - **N. `base.method(...)` through a generic intermediate** that overrides a
    T-typed member failed type inference.
  The rows they blocked are in the goldens: 16-2-01 (`Named<T>: Box<T>`,
  `Wrapped<T>: Box<T*>`, `Twin<A, B>: Duo<A, B>`), 16-2-02 (`got()` reads of the
  carried field) and 16-2-04 (`ChainV`, `ChainW`, `ChainByte` call `base`
  through a generic intermediate). The BUG-402 fix also made matrix finding B
  (`*this.held` of an inherited `T*`) work, so 16-2-01 reads it directly.
- **3d71 masks results.** A generic constructor that leaves a field unassigned
  fails unlocated, which made several first-round probes look like E or F. The
  bootstrap accepts the generic form, so this is not blocked.
- **Retained allocator free without `within`** (resolved by the BUG-399 fix; both compilers free through the retained allocator). A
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

"Exact" means identical to the inherited member's spelling after substitution
(`substituteGenericInstanceType` with `written`): a void-represented parameter
becomes its argument as the source writes it (`int*` for `T*` of `Box<int>`), an
integer-carried one its carrier (`int<byte>`). `void<int>` for such a `T` is
rejected, as the bootstrap does, and so is an explicit `void<P>` written for a
`P` in a non-generic base (16-1-07). The conversion view of interface
implementations is not used. The callspec is aligned before matching
(`semanticWithContractCallSpec`), because an omitted callspec inherits it.
Because the contract validators read `markedMember` and `overriddenMember`, the
marker pass now runs before `bindSemanticOverrides` and `inheritSemanticCallSpecs`.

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
(`sizedCarrier` in `scalarAppendCallCapabilities`), which is correct (ruling 11).

**Design.** One semantic query in `camp_capability_bind.camp`:

```camp
// Classifies the evidence for one capability request in a body or at a constructor-less class.
enum SemanticCapabilityEvidence { CONSTANT, HELD, MISSING, INVALID_OPERAND }
SemanticCapabilityEvidence semanticCapabilityEvidence(types, signatures, holder, kind, operand, interfaceType, target)
```

- `CONSTANT`: a concrete operand that meets its obligation (copyable for
  `sizeof`, a direct implementer for `vtableof`), or the `sizeof` of an
  integer-represented parameter, which is the representation's width
  (ruling 11).
- `HELD`: the holder callable, or a constructor of its class, declares it,
  including witnesses for derived interfaces as today.
- `MISSING`: an erased parameter with no held evidence. `typenameof` and
  `vtableof` of an integer-represented parameter fall here.
- `INVALID_OPERAND`: today's `NONCOPYABLE_SIZE_ARGUMENT` /
  `WITNESS_NOT_IMPLEMENTED`.
`holder` is "none" for a constructor-less class (step 5), so only `CONSTANT`
can succeed there. Every semantic consumer above maps the result to its
existing diagnostic code. In lowering, `scalarLowerSizeCapability` becomes the
single size producer: held value, else the persisted class capability, else
the representation's width for a represented parameter, else the concrete
layout. The SIZEOF expression and the erased allocation path call it.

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
| 2 | 9817 | BUG-390 | §2.1: `overriddenMember` and accessor (`camp_signature_types.camp`); `exactOnly` and the `written` substitution (`camp_erased_type.camp`, `camp_type_system.camp`); new `camp_override_bind.camp` with `bindSemanticOverrides` and `semanticImplementationContracts`; `slotRoot` and the relation-based `findVirtualImplementation` (`camp_signature_set.camp`); remove the eight searches | T-typed rows in 16-2-04 (abstract chain), 16-2-01/02 (P3 overrides), 16-2-15 shape rows; groups 05, 12, 15, 16 |
| 3 | f0c8 | — | Inherited destructor on `delete`: `semanticExecutableFindLifecycleDestroy` resolves the nearest class in the `resolveBaseClass` chain that declares a destructor (every class has a default `destroy` helper, so the walk keys on the destructor). **Done** | 16-2-01 `part4()` |
| 4 | d948 | BUG-394, BUG-395 | §2.2: `semanticCapabilityEvidence`; `validateSemanticSizeof` reports `MISSING_SIZE_CAPABILITY`; a core for `validateSemanticCallCapabilities` that `validateSemanticBaseUse` also runs for a declared constructor's implicit base initializer; `scalarLowerSizeCapability` as the single size producer; consider 2677 (left open: a separate language question). **Done** | 16-2-09 integer-represented rows, the 16-2-07 integer-represented base row, the 16-2-17 cap rows; groups 13, 16 |
| 5 | 6ac7 (depends on d948) | BUG-393, BUG-395 | §2.3: `semanticImplicitBaseConstruction` (public, `camp_body_bind.camp`) decides once; `validateSemanticBaseConstructors` rejects a capability the class's own parameter would have to supply (`semanticImplicitBaseLacksEvidence`); the lowering runs a capability-only base constructor at the construction of a constructor-less class (`scalarRunCapabilityBaseConstructor`) and `scalarInheritedConstructor` follows a generic class's definition. **Done, with one deviation:** `scalarInheritedConstructor` and `scalarRunInheritedConstructor` stay for the zero-parameter base constructor, which the generated `create` runs for every caller (including a witness `new T()`); a `BASE_INITIALIZER` value on the construction was not used because the construction is an expression with no statement to attach it to, and the wrapper has no body state to lower typename and witness capabilities. A base constructor with `within` or defaulted parameters is still not run for a class without a constructor. | 16-2-07, 16-2-08 activated; 16-2-16 cap-only rows; 16-2-01 `part5()` |
| 6 | none (done without one, at the owner's instruction) | BUG-399 | Ruling 10. `validateSemanticClassLifecycle` applies the destructor and constructor within pairing to root classes only; `validateSemanticVirtualHierarchy` reports `OVERRIDE_SHAPE_MISMATCH` for a derived destructor whose `within` presence differs from the root destructor's, and `DESTRUCTOR_NOT_IN_ROOT_SLOT` for any derived destructor whose root declares no virtual or abstract destructor (the bootstrap does the same for a root that is not a virtual class; the message no longer says "virtual hierarchy"); `semanticExecutableFindLifecycleDestroy` returns the `destroy` helper of the nearest class in the chain that holds a retained allocator, so a delete through any class of such a chain frees once through the retained field (`semanticExecutableClassRetainsAllocator`). **Done** | 16-2-11 retained-destructor rows; 16-1-11 non-virtual root rows; 16-1-12 `within` shape rows (the plan named 16-2-17, but a declaration-stage error there would hide that golden's body-stage errors) |
| 7 | — | BUG-391, BUG-392, BUG-397 | Beta already passed these. **Done** (no beta change; the owner approved the new group 12 ID) | B: `readHeld()` in 16-2-01 (in since BUG-402); C: re-list rows in 16-2-06 (`CountRelists`, `Relists<T>`, `DerEcho<T>`) and accepted controls in 16-2-14 (`DerivedRelist`, `DerivedRelistViaInterface`); H: new 12-1-35 sealedImplementerHeapField |

## 4. Rulings and open items

Owner rulings, 2026-10-27 (also matrix section 6, rulings 10–12):

- **10. Finding I.** Doc 10's required pairing of a non-`this` `within`
  constructor with a `within` destructor applies to root classes only. The
  destructor of a derived class follows the root's destructor:
  - root destructor non-virtual: the derived class declares no destructor;
  - root destructor virtual with `within`: a derived destructor, if any, is an
    override with `within`;
  - root destructor virtual without `within` (the retained-allocator root): a
    derived destructor, if any, is an override without `within`
    (`override ~Sub()`).
  The doc update is the docs owner's.
- **11. `sizeof(T)` of an integer-represented `T`** is the representation's
  storage width, per semantics 06 and accepted proposal 026 §6.1: `T: int`
  gives 4 for `byte` and `short`. Both compilers already do this for the
  declared form, and golden 04-1-35 checks it. Ruling 6's undeclared form is
  the same constant. (A reading as the size of the type argument was
  withdrawn the same day.)
- **12. The bootstrap is always fixed before beta.** No beta-first goldens.

Open: none. BUG-404 (`Pointer<T>: Box<T*>`) and BUG-405 (a method call through a constructed-interface field of a generic class) were fixed in the bootstrap on 2026-10-27; their rows are in 16-2-07 (`Pointer<Wide>` receives the size of a pointer) and 12-1-35 (`GenericCheckHolder<byte>`). Known gaps outside this plan: a base constructor with `within` or defaulted parameters is not run for a constructor-less class; a witness-created `new T()` of a class whose base takes capabilities does not supply them; ticket 2677 (generated evidence names) is left open; ticket 0271 (`within (a) stackalloc T()` must not allocate through the allocator) is fixed in beta 2026-10-27 and covered by 17-1-09.

The retained free without `within` (section 1) is resolved by the BUG-399 fix,
and step 6 was done without a ticket at the owner's instruction.

## 5. Risk

Step 2 touches every override in the suite and the lowering's slot lookup. It
is the largest change, but also the one that removes the most duplicate code.
Run groups 05, 12, 13, 15 and 16 and the full macOS regress before committing.
Steps 4 and 5 change diagnostics that existing error goldens assert, so review
each changed `.actual.txt` rather than blessing it.
