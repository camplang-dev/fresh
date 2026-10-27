# Generic hierarchies — test matrix (draft for owner review)

Status: **proposal only**. No probe has been run and no golden exists. IDs are
proposed (new section 16-2) and need owner approval before any CHECKLIST row or
fixture is created. Owner rulings of 2026-10-27 are folded in (section 6). Sources: language docs 05, 12, 13 and the existing goldens
13-1-21/24/51/52/55, 15-1-35, 10-3-01, 16-1-16.

Plan once approved: write each golden bootstrap-first; on a surprise re-read the
docs and ask; file bootstrap bugs (one per commit, with agreement); then make
beta agree. The "Bootstrap" and "Beta" columns below are filled in during that
work.

## 1. Vocabulary

- **V** = omitted representation (`<T>`, void). **N** = integer carrier
  (`<T: int>`); **N′** = a different carrier (`<T: long>`).
- **Forwarded** = base argument is a derived parameter (`Box<T>`).
  **Concrete** = specific type (`Box<int>`). **Swapped** = `Duo<B, A>`.
- **Caps** = `sizeof(T)`, `typenameof(T)`, `vtableof(T: I)`.

Shared fixture types (reused in every golden):

| Name | Shape | Use |
|---|---|---|
| `Plain` | non-generic class, ctor `Plain(int tag)` | B0 base |
| `Box<T>` | V1; field `T* held`; `virtual T* get()`, `virtual void put(T* p)`; ctor `Box(int tag)`; virtual dtor | V base |
| `Num<T: int>` | N1; field `T value`; `virtual T next(T x)`; ctor `Num(T seed)` | N base |
| `NumL<T: long>` | as `Num`, carrier long | exactness N vs N′ |
| `Duo<A, B>` / `DuoN<A: int, B: int>` / `Mix<A: int, B>` | two-parameter V / N / mixed bases | |
| `Check<A: int>`, `Sink<T>`, `Two<A: int, T>`, `Counter` | interfaces with 1N, 1V, 2 mixed, 0 parameters | |
| `Small` (1 byte), `Wide` (24 bytes) | structs of distinct size | make `sizeof` observable |

## 2. Axes and how they are covered

Not a full cross-product. Rule: every value of every axis appears in at least
one valid golden, every adjacent pair (derived carrier × base carrier, derived
parameter count × base-argument form, interface origin × carrier) appears at
least once, and each error class is isolated.

| Axis | Values |
|---|---|
| Derived parameters | 0, 1, 2 |
| Derived carrier | V, N, N′, mixed (2 params) |
| Base parameters | 0 (`Plain`), 1, 2 |
| Base argument form | concrete, forwarded, swapped, mixed (forwarded + concrete), pointer-wrapped (`Box<T*>`) |
| Interface parameters | 0, 1, 2 |
| Interface origin | derived lists it, base implements it, both (relist), via interface inheritance |
| Capability required by base ctor | none, sizeof, typenameof, vtableof, several, `within` |
| Capability source | implicit, explicit in `base(...)`, written as expression |
| Hierarchy depth | 1, 3 |

Deliberately left out: three or more parameters, every integer width (int,
byte, short, long cover the cases that differ), structs as derived types,
generic base with `unsafe`/extern, interfaces with more than two parameters.

## 3. Standard probe set

Applied per class row unless the row says otherwise.

- **P1** construct, upcast to base pointer, call a virtual method.
- **P2** read/write an inherited field of type `T` (pointer for V, direct for N).
- **P3** override a virtual whose signature mentions `T` (substituted, e.g. `int<byte>`).
- **P4** `base.method(...)` from the override.
- **P5** `base(args)` with arguments, plus default arguments.
- **P6** `delete` through the base pointer (derived-to-base destructor chain).
- **P7** two instantiations of one derived class (`D<int>` and `D<long>`) in one program, each with its own vtable.

## 4. Valid goldens (O)

| ID (proposed) | Rows | Probes | Overlap with existing |
|---|---|---|---|
| **16-2-01 voidBaseForwarding** | `IntBox: Box<int>` (D0, concrete); `Tagged<T>: Box<T>` (D1V, forwarded); `Fixed<T>: Box<int>` (D1V, concrete, param unused); `Held<T>: Box<T*>` (pointer-wrapped); `Second<A,B>: Box<B>` (D2, picks second); `Same<A,B>: Duo<A,B>` and `Swap<A,B>: Duo<B,A>` (D2, identity and swapped); `Marker<T>: Plain` (D1, B0) | P1–P7 | 10-3-01 covers only `IntBox: Box<int>` without overrides |
| **16-2-02 integerBaseForwarding** | `ByteNum: Num<byte>`, `ShortNum: Num<short>` (D0, concrete into N); `NumD<T: int>: Num<T>` (D1N forwarded); `Fixed<T: int>: Num<short>`; `Wide<T: long>: NumL<T>` (N′ exact); `SameN<A: int, B: int>: DuoN<A,B>` and `SwapN: DuoN<B,A>`; `Half<T: int>: DuoN<T, byte>` (mixed). Values chosen to expose sign/zero extension (byte 200, short −1234) | P1–P7 | none |
| **16-2-03 mixedCarrierBases** | `M1<A: int, B>: Mix<A,B>`; `M2<B, A: int>: Mix<A,B>` (declaration order differs from base order); `M3<T>: Mix<int, T>`; `M4<T: int>: Mix<T, Box<int>*>` | P1–P3, P6, P7 | none |
| **16-2-04 genericChainDispatch** | `Leaf<T>: Mid<T>`, `Mid<T>: Root<T*>`, abstract `Root` with abstract T-typed methods, `Mid` abstract and not restating them, leaf implements; same for an N chain. `base.method()` at each level; upcast to each ancestor; delete through `Root*` | P1, P3, P4, P6, P7 | none; exercises the "override matching / base lookup ignore type arguments" gap |
| **16-2-05 genericInterfaceOnDerived** | derived params 0/1/2 × interface `Counter`, `Check<byte>` (concrete), `Check<T>` (N forwarded), `Sink<T>` (V forwarded), `Two<A,T>` with class parameter order reversed; one class implementing two generic interfaces (`Check<T>`, `Sink<U>`); `Check<byte>*` from a generic class instantiated at `byte`; witness call `vtableof(T: Check<byte>)` | calls through every interface pointer, conversions, bound member reference | 15-1-35 covers `GenClass<T>: Check<T>`; this adds V, 2-parameter, and two-interface rows |
| **16-2-06 inheritedInterfaces** | `B<T>: Check<T>`, `D<T>: B<T>` (implementation inherited; `D<byte>*` converts to `Check<byte>*`); derived relists `Check<T>` (accepted, per 1302 ruling); derived lists `IDer<T>` whose base interface `Check<T>` the base already implements (accepted); derived adds a second unrelated interface; `interface IByte: Check<byte>` implemented by generic `C<T>`; `interface IDer<B: int>: IBase<B>` implemented as `IDer<T>` | conversions to every listed and inherited interface, calls, delete | interacts with ticket 1302 |
| **16-2-07 baseConstructorSizeCapability** | base `Box(int tag, sizeof(T))`. `S1<T>: Box<T>` with `S1(sizeof(T)) {}` (implicit base call supplies it); `S2` same with explicit `base(7)`; `S3` derived caps in a different order than base; `S4<A,B>: Box<B>` with `S4(sizeof(A), sizeof(B))` — base gets `sizeof(B)`, not `sizeof(A)` (A=`Small`, B=`Wide` to expose a mix-up); `S5<T>: Box<int>` needs no cap; `S6<T>: Box<T*>` needs no cap; **N-carried:** `S7<T: int>: Num2<T>` where `Num2(T seed, sizeof(T))` and `S7` declares no `sizeof` (compiler supplies it, ruling 6); cap-only base `Cap(sizeof(T))` with `Sub(sizeof(T)) {}` and no `base()` call (ruling 3) | `width()` returns retained `sizeof` | 13-1-21 covers a standalone class only |
| **16-2-08 baseConstructorWitnessAndName** | base `Dispatch(vtableof(T: Counter), typenameof(T))`; derived requests the same; derived requests more than base needs; the usual case, where the derived ctor declares `vtableof(T: Counter)`, a derived method calls `value.read()` through the retained witness (ruling 8); derived and base each dispatch through their own retained witness; evidence written explicitly in `base(...)`: full, omitted, partial, reordered, forwarded by generated name (`sizeof_T`, `vtableof_T_Counter`) | method calls through witness, `typenameof(T)[0]` | mirrors 13-1-51/52 for `base(...)` |
| **16-2-09 capabilityExpressionsInConstructors** | `sizeof(T)` and `typenameof(T)` as ordinary expressions in a derived ctor body and as plain arguments to `base(...)` (`base((int)sizeof(T))`, base takes `nuint stride`); same for `vtableof` only as explicit evidence; **N-carried:** `sizeof(T)` as an expression in a `T: int` class or ctor with no declared cap (ruling 6) | observed values | none |
| **16-2-10 interfaceCallSuppliesCapabilities** | `interface Store<T> { void put(T* item, sizeof(T)); int pump(T* item, vtableof(T: Counter)); }`. `Impl<T>: Store<T>` with ctor retaining the caps; calls from an `Impl` method as `this.put(x)`, through `Store<T>* self = this`, from `Sub<T>: Impl<T>` through the inherited slot, and through a generic method `tag<U>(…, sizeof(U))` with `U = T`. Caps are never written at the call | observed sizes, witness dispatch | 8e14 covers the error side only |
| **16-2-11 withinAllocatorBaseConstructor** | counting allocator (as 13-1-55). Base `Base(within allocator)`; derived `Sub(within allocator)` with implicit base call; with `base(5)`; retained root `Base(within this.allocator)` with derived `Sub(within allocator)` forwarding it (a derived class may not declare `within this.allocator` itself, so that is an error row in 16-2-17); generic `Sub<T>(sizeof(T), within allocator)`; three levels with `within` at each; destructors paired per the semantics doc: `~X(within allocator)` chained for plain `within` constructors, parameterless for a retained allocator | allocator identity seen by each level, free path | CHECKLIST 16-1-16 lists implicit `within` on a base ctor as unsupported |

## 5. Error goldens (E)

Declaration-stage and body-stage cases are separate files because a
declaration-stage failure suppresses body diagnostics.

### Declaration stage

| ID (proposed) | Cases (each its own class; one accepted control per group) |
|---|---|
| **16-2-12 baseCarrierExactness** | `D<T: int>: Box<T>` (N into V); `D<T>: Num<T>` (V into N); `D<T: long>: Num<T>` (N′ into N); `D<A: int, B>: Mix<B, A>` (swapped across carriers); `Num<string>` and `Num<Wide>` (ineligible concrete); control `D<T: int>: Num<T>` accepted; control `ShortNum: NumL<short>` (concrete into wider carrier) accepted |
| **16-2-13 interfaceCarrierExactness** | the same shapes against `Check<A: int>` and `Sink<T>`: `D<T>: Check<T>`, `D<T: long>: Check<T>`, `D<T: int>: Sink<T>`, `Check<string>`; controls accepted |
| **16-2-14 duplicateInterfaceConstruction** | `D: Check<byte>, Check<short>`; `D<T: int>: Check<T>, Check<int>`; base `B: Check<byte>` with `D: B, Check<short>`; `interface IByte: Check<byte>` with `C: IByte, Check<short>`; generic `interface IDer<X: int>: Check<X>` with `C: IDer<byte>, Check<short>`; base implements `Check<short>` and derived lists `IDer<byte>`; controls: relisting the same construction is accepted |
| **16-2-15 genericOverrideShape** | override of `Num<byte>.next` written with plain `byte` instead of `int<byte>` (ruling 4: the substituted carrier spelling is required, as for interface implementations); an override of a method that implements an interface, carrying the interface marker (1302 ruling: only the first implementer marks); control: `override void f(int<short> v)` of `virtual void f(int<short> v): Check<short>` accepted without a marker; override written for the wrong construction (`Num<short>` base, `int<byte>` signature); `D<A,B>: Box<B>` overriding `put(A* p)`; generic override differing in carrier; abstract T-typed method left unimplemented in a concrete leaf; control: exact substituted signature accepted |
| **16-2-16 genericBaseConstructorMissing** | ctor-less `D<T>: Box<T>` (base ctor takes `tag`): reported over the base name, naming `Box` without type arguments (ruling 5); ctor-less `D<T>: Cap<T>` where the base ctor takes only compiler-supplied arguments (ruling 3: the derived class needs an explicit ctor declaring them); control: ctor-less derived of a base with a parameterless ctor; control (ruling 3 refinement): ctor-less `Plain: Box<Widget>` where `Box(typenameof(T), vtableof(T: Counter))` is accepted with no ctor and no `base()`, because the compiler can supply every argument for a concrete construction; the same for a concrete integer-carried base whose ctor takes only `sizeof(T)` |

### Body stage

| ID (proposed) | Cases |
|---|---|
| **16-2-17 baseConstructorCapabilityMissing** | derived ctor lacks `sizeof(T)`, `typenameof(T)` or `vtableof(T: Counter)` that the base requires; derived supplies the cap for the wrong operand (`sizeof(A)` for `Box<B>`); a plain `nuint` or string where a cap slot is needed; witness for the wrong interface; derived ctor lacks `within` that the base ctor needs, for both `within allocator` and `within this.allocator` roots (ruling 7); derived declares `within this.allocator` (invalid on derived classes); base ctor with ordinary plus compiler-supplied arguments and a derived ctor with no `base(...)` (the compiler cannot supply all of them, ruling 3); derived method calling `value.read()` on its own `T` when it has no witness for it (ruling 8); `base(300)` into a `T = byte` parameter; `base(1, 2)` wrong arity on a generic base (shared "no applicable call" wording); interface call from `Impl<T>` whose ctor did not retain the needed cap; control: all supplied |
| **16-2-18 genericBaseConversionRejected** | `Leaf<byte>*` to `Box<short>*`; `D<int>*` to `D<long>*`; class implementing `Check<short>` to `Check<byte>*`; N-carried pointer to V-carried base pointer; control: exact upcasts accepted |

18 goldens (11 O, 7 E). Candidates to merge if that is too many: 16-2-08 with
16-2-09, 16-2-12 with 16-2-13, 16-2-17 with 16-2-18.

## 6. Owner rulings (2026-10-27) and their effect

1. **Concrete arguments.** Exactness applies to forwarded parameters only; a
   concrete type into a wider carrier is accepted. As assumed.
2. **`D<T: int>: Check<T>, Check<int>`** is rejected at declaration. Added to
   16-2-14.
3. **Compiler-supplied constructor arguments** (`sizeof`, `typenameof`,
   `vtableof`, `within`). When the base ctor has any, the derived class needs an
   explicit constructor declaring them. If the base ctor has *only*
   compiler-supplied arguments and the derived ctor receives all of them, no
   `base(...)` is needed. If the compiler cannot supply all of the base ctor's
   arguments, `base(...)` is required. Refinement (later the same day): when the
   base is constructed with *concrete* types (`Plain: Box<Widget>`, with
   `Box(typenameof(T), vtableof(T: Counter))`), the compiler can already supply
   every argument, so `Plain` needs no ctor and no `base()`. Integer carriers
   have no witnesses; whether `typenameof(T)` exists for them is decided by a
   bootstrap probe (16-2-09) and, if absent, that part does not apply. So: a ctor-less derived class of such a
   base is an error (16-2-16); the valid forms are in 16-2-07/08/11 and the
   mixed-arguments-without-`base` error is in 16-2-17.
4. **Override spelling.** The override repeats the substituted carrier spelling
   (`int<short>`), and carries no interface marker. Taken from the example
   given (read as `beep`/`doSome` and `Plain`/`Plain1` being typos); 16-2-15.
5. **Diagnostics name the class only** (`Box`, not `Box<T>`). 16-2-16.
6. **`sizeof(T)` on an integer-carried `T`** needs no declaration; the compiler
   supplies it, as an expression and for a base-ctor `sizeof(T)` slot. Not in the
   docs yet (13 says the carrier supplies layout facts but not whether a
   `sizeof` slot is satisfied); the doc update is the docs owner's. I assume
   `typenameof` and `vtableof` on an N-carried `T` stay unavailable, since the
   docs say a carrier gives neither and witnesses need void representation.
7. **Base ctor `within`.** Per the semantics doc (10, "Retained Allocator
   Lifecycle") derived constructors must accept and forward a `within` context;
   `within this.allocator` is valid only on the lifecycle root, never on a
   derived class; a retained-allocator ctor pairs with a parameterless
   destructor. Reflected in 16-2-11 and 16-2-17.
8. **Base-retained witness.** A derived ctor must supply a witness the base
   requires. In the usual case (derived ctor declares `vtableof`), a derived
   method may call `value.read()`. When the witness reaches the base by other
   means, `value.read()` is not available in the derived class. I can only
   construct the negative case where the derived `T` has no witness (16-2-17);
   see the open reading below.
9. **Dropped.** Generics and virtuality are separate features; the existing
   cross-artifact rule applies unchanged.

Later rulings (2026-10-27, after the probe findings):

10. **Finding I.** Doc 10's required pairing of a non-`this` `within`
    constructor with a `within` destructor applies to root classes only. A
    derived class's destructor follows the root's: non-virtual root
    destructor, no derived destructor; virtual root destructor with `within`,
    a derived destructor (if any) is an override with `within`; virtual root
    destructor without `within` (retained allocator), an override without
    `within` (`override ~Sub()`).
11. **`sizeof(T)` of an integer-represented `T`** is the representation's
    storage width, as semantics 06 ("for R<A> it describes R's storage width")
    and accepted proposal 026 §6.1 say: `T: int` gives 4 for `byte` and
    `short`. Indexing, copying and allocation use the same size, and golden
    04-1-35 checks it. Ruling 6's undeclared `sizeof(T)` is therefore that
    constant. (An earlier reading, the size of the type argument, was
    withdrawn the same day.)
12. **The bootstrap is always fixed before beta.** No beta-first golden rows.

Open readings I will follow unless corrected: ruling 4's example names; ruling
8's "go through the witness explicitly" (I do not see how a derived method names
a witness it did not receive, so no positive test is planned for it).

## 7. Tracking

Fill in per golden as work proceeds: `Bootstrap` = passes / bug BUG-nnn;
`Beta` = passes / ticket.

| ID | Bootstrap | Beta |
|---|---|---|
| 16-2-01 | passes | passes |
| 16-2-02 | passes | passes |
| 16-2-03 | passes | passes |
| 16-2-04 | passes | passes |
| 16-2-05 | passes | passes |
| 16-2-06 | passes | passes |
| 16-2-07 | blocked (D, F) | skipped placeholder; ctor-less concrete cap-only base retains no value |
| 16-2-08 | blocked (D, F, G) | skipped placeholder |
| 16-2-09 | passes (declared forms only, E) | passes |
| 16-2-10 | passes (no `Sub<T>: Impl<T>` row, D/F) | passes |
| 16-2-11 | passes (no derived destructor of a retained root, I) | passes |
| 16-2-12 | errors as expected (N into V accepted, J) | passes |
| 16-2-13 | errors as expected (J) | passes |
| 16-2-14 | errors as expected; also reports a missing-member error per type | passes |
| 16-2-15 | K: marker on an override accepted; T-typed virtual rows blocked (A) | passes |
| 16-2-16 | errors as expected; cap-only rows blocked (D, F) | passes (cap-only rows not written) |
| 16-2-17 | errors as expected; cap rows blocked (D, F); `base(300)` not diagnosed | passes (declaration-stage `within` rows left to 17-1-32) |
| 16-2-18 | errors as expected | passes |

## 8. Probe findings (2026-10-27, bootstrap `3c8d9238`, owner AFK)

Probes live in `beta/tmp/p50/` (`g01`..`g16` are the golden drafts; `m*`, `n*`,
`r*`, `s*`, `t*`, `u*`, `v*`, `q*` are minimal repros). Filed 2026-10-27 after
re-checking each repro on the release build `dev/bin/campc`: A BUG-390, B
BUG-391, C BUG-392, D BUG-393, E BUG-394, F BUG-395, G BUG-396, H BUG-397, K
BUG-398, I BUG-399 (after ruling 10). The carrier size quoted under E is
correct (ruling 11). J is not a bug. The beta plan is
[GENERIC_HIERARCHY_PLAN.md](GENERIC_HIERARCHY_PLAN.md).

| # | Finding | Repro | Effect on the matrix |
|---|---|---|---|
| A | A `virtual`/`abstract` method of a generic class cannot mention the class parameter in its signature: `Unknown type 'T'` (non-virtual methods and fields are fine; the same method without `T` works). | `m3`, `m5`, `n1`, `n2` | Every T-typed virtual/abstract row (P3 `T`-typed override, `Root<T>` abstract T-methods, `16-2-15` shape rows) is untestable. Goldens use T-free virtuals plus non-virtual T members. |
| B | `*this.held` in `class IntBox: Box<int>` (inherited `T* held`) emits C that dereferences `void*`; going through a local `int* p = this.held;` works. | `r1`, `r2` | Fixed in the bootstrap with BUG-402; 16-2-01 reads `*this.held` directly. |
| C | Re-listing an interface the base already implements, or listing an interface whose base interface the base implements, fails with `(1,1) Duplicate method name 'getCheck()' inherited from base class`. Contradicts the 1302 ruling (re-listing is not an error); non-generic too. | `q1`, `q2`, `q4`, `q5` | 16-2-06 re-list rows and the 16-2-14 relisting control are untestable. |
| D | A base constructor's compiler-supplied argument is matched to a derived parameter **by the base's parameter name** (`sizeof_T`), not by the substituted type argument: derived classes with other parameter names, concrete constructions (`Plain: Cap<Widget>`, `Fixed<T>: Box<int>`, `Box<T*>`) fail with `sizeof(T) requires parameter 'sizeof_T'`. Contradicts the ruling-3 refinement (concrete construction needs no ctor). | `s5`, `s7`, `g07b` | 16-2-07/08 concrete and swapped rows untestable. |
| E | `sizeof(T)` / `typenameof(T)` on an integer-carried `T` still require a declared capability (`sizeof(T) requires parameter 'sizeof_T'`), also for a base-constructor slot. Ruling 6 says the compiler supplies `sizeof` there. The supplied value for `T: int` is the carrier size (4 for byte, short, int). | `v1`, `v2`, `v5` (`v3`, `v4`: declared form works) | 16-2-09 and 16-2-07 N-carried rows use the declared form for now. |
| F | When a base and its derived class both retain the same capability name (`Cap(sizeof(T))` / `CapOnly(sizeof(T))`), the generated C struct has a duplicate member `_sizeof_T`. Omitting it is not allowed (`needs evidence for 'T' in the caller`, ruling 3). Together with D this means **no class can derive from a class whose constructor takes a capability**. | `s1`, `s2`, `s3`, `s4`, `s8` | 16-2-07 and 16-2-08 cannot be written; 16-2-10 `Sub<T>: Impl<T>` row and 16-2-17 capability rows cannot be probed. |
| G | Explicit evidence in `base(...)` for a differently named derived parameter: `Capability slot 'sizeof_T' requires evidence for exact operand 'T'`. | `s6` | as D. |
| H | A `sealed` class implementing an interface, converted to the interface pointer and **stored in a heap object's field**, crashes (SIGSEGV) when called through the field; a non-sealed class works. | `u1`, `u5`, `u6` | Interface-implementing classes in the goldens are not `sealed`. Not hierarchy-specific. |
| I | A derived class of a retained-allocator root (`Retained(within this.allocator)`): the semantics doc requires a derived `within` constructor and pairs a plain `within` ctor with a `within` destructor, but `override ~Derived(within allocator)` of the parameterless root destructor emits incompatible C. Without a derived destructor it works. Needs an owner ruling on the intended shape. | `g11` history | Ruling 10, BUG-399 fixed, beta step 6 done: 16-2-11 has the derived-destructor rows. |
| J | Not a bug, a matrix correction: forwarding an integer-carried parameter into a void parameter is **valid** (`D<T: int>: Box<T>`, `D<T: int>: Sink<T>`); doc 13 "Forwarding" says it becomes `void<byte>`. Only void into integer (`D<T>: Num<T>`) and a wider integer carrier (`D<T: long>: Num<T>`) are rejected. | `g12`, `g13` | 16-2-12/13 move the N-into-V cases to the accepted controls. |
| K | A marker on an override of an interface-implementing method (`override void f(int<short> v): Check<short>`) is accepted by the bootstrap; the 1302 ruling makes it a diagnostic. | `g15` | 16-2-15 marker row was beta-only until the bootstrap agreed (BUG-398 fixed 2026-10-27; it now passes on both). |

## 9. Beta changes and gaps (2026-10-27, owner AFK)

Work done in beta to make the goldens above pass (all uncommitted until the
regression run is checked):

- `base` and `base(...)` of a constructed generic base class; override matching
  and the inheritance walks look through a construction to its declaration;
  inherited members take the derived construction's arguments.
- A literal or carried argument adapts into an integer-carried base
  constructor parameter (`base(200, 1)` into `int<byte>`).
- `within` forwarding for implicit and explicit base initializers, and a
  constructed generic class allocates through its `within` context.
- Capability slots (`sizeof`, `vtableof`) of a call through a constructed
  receiver or interface read the receiver's construction (call operands and
  call dependencies).
- Ticket 1302: a marker names any constructed interface reachable through the
  interfaces the type lists, and a derived interface's member is matched
  through the construction the derived interface gives its base. A marker on an
  override, or on a method of a class whose base already implements the
  interface, is `MARKER_REIMPLEMENTS_INTERFACE`.
- New diagnostics: `INVALID_GENERIC_ARGUMENT` (an argument that fails its
  parameter's representation constraint used to surface as `SEMANTIC_INVALID`),
  `DUPLICATE_INTERFACE_CONSTRUCTION`, `MARKER_REIMPLEMENTS_INTERFACE`. The
  wording is mine; the owner may want to reword it.
- Forwarding an integer-carried parameter into a void parameter is accepted
  (finding J).

Beta gaps found and not fixed (tickets filed 2026-10-27):

1. A generic class constructor that leaves a field unassigned fails lowering
   (`USE_BEFORE_ASSIGNMENT`); non-generic classes are fine. The goldens assign
   every field. Ticket 3d71.
2. `delete` through an alias pointer (`Base* b = derivedPtr; delete b;`) frees
   nothing through the allocator context. Ticket e92f (related: 845b).
3. `Counter* c = new Ticker();` (a construction assigned directly to an
   interface-typed local) crashes the output at run time; assigning through a
   class-typed local works. Reproduces with a pre-session beta binary. Ticket 0bcc (not 9a4c, which was
   the field-assignment form).
4. A function needing more than 255 virtual registers fails
   (16-2-02 is split into helpers). Existing tickets: 2309, b7f1.
5. A ctor-less derived class of a base whose constructor takes only compiler
   supplied arguments is accepted for a forwarded `T` (ruling 3 says the
   derived class needs an explicit constructor) and, for a concrete
   construction, retains no value (`sizeof` reads 0, should be 16). Ticket 6ac7.
6. `base(300)` into a `byte` parameter and `base(x)` with a wider `int` are
   accepted. Owner ruling: the literal in `base(...)` needs the ordinary out-of-range
   diagnostic. Bootstrap BUG-389 (the carried generic parameter case; plain
   parameters are diagnosed) and beta ticket 7270 (constructor calls and `base(...)`
   in general). `base(x)` with a wider `int` variable is accepted by both.
7. Generic parameter constraint failures in a function body (not a
   declaration) are still `SEMANTIC_INVALID`. Ticket f1a8.
