# Camp Visible Expansion and Lowering Report

Status: architecture recommendation  
Reviewed: 2026-09-07  
Alpha reference revision: `f6feb41bd542`  
Beta reference revision: `1551edda0c5f`

## Purpose and conclusion

This report answers four questions:

1. Which Camp constructs produce compiler-defined declarations, components, or symbols, and which of those are visible to Camp programs?
2. How does the alpha compiler implement those rules?
3. Where do the documentation, alpha implementation, and current beta design disagree?
4. What must change in the beta architecture before B7 lowering is implemented?

The principal conclusion is that Camp does not have a simple two-way split between "source declarations" and "hidden lowering artifacts." It has at least three semantically different classes of compiler-created declaration:

- **Camp-addressable expansion declarations.** These are real declarations in the Camp program. They coexist with the authored declaration, participate in lookup and collision detection, and may be called or named explicitly. Generated iterator types and their protocol methods are the clearest example. A generated class-interface accessor is another.
- **ABI-contract declarations and components.** These have stable, externally relevant identities and participate in ABI/native collision analysis, but are not necessarily independently available through Camp source lookup. Expanded parameter components, vtables, and some dispatch/lifecycle helpers fall here.
- **Implementation-only lowering artifacts.** Lambda contexts, async frames and continuation functions, temporary struct-interface carriers, receiver adapters, cleanup locals, and similar machinery exist only to implement an already-bound program. They must not become Camp API merely because emitted C gives them a name.

The current beta architecture recognizes source, expanded-ABI, and lowered views, but its model is not expressive enough to distinguish those cases. More seriously, it currently assumes generated ABI helpers are never source symbols and uses placeholder helper names such as `$iterNext`, `$asyncResume`, and `$prepSize`. That assumption is incompatible with the language rule for visible generated declarations, and the prep placeholder does not describe alpha's prep semantics at all.

This should be corrected before B7 body lowering. B7 must consume a completed semantic declaration graph; it must not be the phase that first invents Camp-addressable types or methods. The correction belongs conceptually in the B6 semantic/expansion boundary, even if it is scheduled as an explicit B7 entry prerequisite.

## Terminology and governing invariant

The alpha documentation uses *generated*, *expanded*, *lowered*, *source*, *ABI*, and *hidden* in overlapping ways. This report uses the following narrower terms:

| Term | Meaning |
|---|---|
| Authored declaration | A declaration directly represented by user-written declaration syntax. |
| Expansion declaration | A deterministic declaration created from an authored declaration before body binding/lowering. |
| Camp-addressable | Participates in ordinary Camp name/member/call lookup. It may be authored or generated. |
| ABI-addressable | Has a stable ABI/native identity or component name that must participate in ABI collision checks. It need not be Camp-addressable. |
| Implementation-only | Exists after semantic legality is decided and is unavailable to ordinary Camp lookup. |
| Source view | The concise language-level spelling presented in source-oriented API and diagnostics. This is a presentation view, not a synonym for "authored only." |
| Expanded Camp view | Authored declarations plus the compiler-defined declarations and members that Camp semantics make real. |
| Lowered view | Bound operations and storage rewritten toward WIR/C, including implementation-only machinery. |

The governing invariant is:

> Every compiler-defined declaration that Camp permits a program to name or call must be created, assigned an identity, entered into lookup, and checked for collisions before any body that can refer to it is bound. Later lowering may implement that declaration, but may not create its language identity for the first time.

Conversely, an emitted native symbol is not automatically a Camp name. Namespace-prefixed native spellings, thunks, async continuations, and lambda helpers remain unavailable to source lookup unless a specific language rule exposes them.

## 1. Semantics defined by the alpha documentation

### 1.1 The documented phase order

`dev/docs/semantics/01-binding-analysis-and-lowering-pipeline.md` defines the relevant order:

1. collect authored declarations and required generated placeholders;
2. bind declaration types;
3. validate declaration legality and collisions;
4. prepare expansion declarations and shapes;
5. analyze bodies;
6. rewrite accepted bodies into lowered Camp-like operations.

The document explicitly requires generated declarations to exist before declarations or bodies rely on them, and says lowering must not reopen source legality. Expansion preparation includes arrays, optionals, callable carriers, iterators, async callables, interfaces, virtual dispatch, lifecycle helpers, generic capabilities, and exported API surfaces. Generated nodes must retain category, reason, origin, visibility, and diagnostic provenance.

This is the correct high-level architecture. The problem is not the ordering in the semantic supplement; it is that other passages use "generated helper" too broadly and do not explicitly classify which generated declarations participate in Camp lookup.

### 1.2 Complete construct inventory

The table below classifies every documented family that produces an additional name, component, declaration, or stable emitted identity. "Visible" is intentionally split between Camp lookup and ABI/native visibility.

| Source pattern or syntax | Compiler-defined result | Camp-addressable? | ABI/native and collision behavior |
|---|---|---:|---|
| `T[] value` in a parameter, return, global, field, or lowered local | `elements` and `length` logical components; ABI bindings normally `value` and `value_length` | Components are visible through `.elements`/`.length`; named-argument component use follows source rules. The ABI binding names are not general top-level aliases. | Component names are fixed and reserved in the containing ABI signature/scope. |
| `T? value` | payload and `specified`; ABI bindings normally `value` and `value_specified` | Logical members are visible as part of the optional value. | Both component identities participate in ABI collision checking. |
| `delegate`, `once`, or async callable value | `call` plus `context`; callback completion slots for async | Logical callable behavior and visible members are language-level; a compiler-created adapter/context is not thereby nameable. | Call/context and completion shapes are ABI contract. Adapter/context symbols are normally implementation-only. |
| `iter T` value | callable/protocol carrier slots | The iterator value and protocol are source semantics. A plain function returning `iter T` does **not** create a state type. | Call/context/current/error shapes participate in ABI lowering. |
| `struct iter T name(...) { yield ... }` | fixed-struct state type `nameIter`, factory `name`, state fields, `next`, iterator adapter, and lifecycle support | **Yes for the generated state type and its language-defined callable methods.** `nameIter` is a real type; `next` can be invoked manually. The callable flattened identity such as `nameIter_next` is also a real collision/call identity under the stated Camp rule. Private layout fields and compiler bookkeeping are not all public source surface. | Names derive deterministically from the generator/state. They collide with authored types/functions/extensions using the same identity. |
| `class iter T name(...) { yield ... }` | generated class state `nameIter`, allocating factory, `next`, destruction, iterator adapter | Same visibility rule as `struct iter`; state is an ordinary generated class appropriate for escaped/stored/exported iteration. | Export/visibility follows the generator where the semantic declaration is exposed; class lifecycle and protocol symbols are stable. |
| instance generator | retained original receiver in generated state | `this` inside the generator continues to mean the authored receiver. The storage field itself is implementation layout unless explicitly exposed by the generated type contract. | Receiver storage affects state layout and lifetime, not a new source alias. |
| yielded expanded/generic value | materialized current storage and component/capability fields | Only language-defined iterator state/type/method surface is addressable; private storage fields need not be. | Shape is part of generated iterator ABI. |
| grouped `params` and nested expanded values | recursively named component bindings/carriers | The grouped source value remains the source abstraction; documented visible components/named arguments are usable where source rules allow. | Order and suffixes are ABI, and collisions must be diagnosed rather than renamed. |
| unnamed parameters | deterministic `argN` names | Yes for named-argument semantics where names are accepted. | A conflict with an authored or expanded parameter is an error; compiler must not pick a different name. |
| expanded returns, trailing `out`, `thrown(T)`, prep storage | out/result/error/component slots and caller temporaries | Source continues to see one logical result, omitted out result, thrown slot, or prep call. Generated storage locals are not nameable. | Slot order/names are ABI facts and collision inputs. |
| `struct(T)` for expanded `T` | one-address materialized carrier with logical component fields | Yes: it is a language type form and its logical fields such as `.elements`/`.length` are usable. | Materialized layout is deterministic; it may later expand at calls. |
| fixed array `T[n]` | inline storage with array-like members | `.elements` and `.length` are visible, but the containing binding does not split into ABI component bindings merely because it is fixed-size. | One storage identity. This is an important non-expansion case. |
| constructor declaration | `_op_initnew`-style initialization and generated `create` allocation path | Construction and generated `create()` are real Camp-callable surface; alpha tests call `Type.create()` directly. `_op_initnew` is the implementation role behind construction and is not automatically presented as an ordinary source member. | All helper identities are deterministic lifecycle symbols and participate in collision/emission. |
| destructor declaration | `_op_delete`-style destruction and generated `destroy` path | `delete` and generated `destroy()` are real Camp-callable surface; alpha tests call `value.destroy()` directly. `_op_delete` is the lower-level implementation role. | Stable helpers participate in virtual/ordinary deletion and native collision checks. |
| class with no explicit constructor/destructor | generated default lifecycle declarations where legal | The default construction/destruction capability is real even though no declaration was authored. | Exported classes receive sufficient lifecycle surface for downstream compilation. |
| `within this.allocator` retained allocation | generated instance field named `allocator` | **Yes for reads:** the semantic supplement says source may read `this.allocator`; assignment is forbidden. | Field is initialized and used by generated lifecycle/context cleanup. |
| `class C: I` | interface slot, vtable, implementation thunks, and `getI()` accessor | **The accessor is explicitly callable Camp surface.** The storage slot and thunks are not ordinary source members. | Vtable/accessor/thunk symbols are deterministic and collision-safe; externally required ones are ABI-visible. |
| `struct S: I` conversion | scoped indirect carrier containing vtable and pointer to `S`, plus thunks | The interface conversion is visible; the temporary carrier type/storage is not. | Vtable/thunks can be ABI symbols; carrier is scoped implementation state. |
| bare interface value and `vtableof(T: I)` | interface/vtable carrier or capability | Bare-interface low-level use and `vtableof` are intentional language surface. | Concrete `vtableof` resolves a generated vtable variable; erased generics receive a capability slot. |
| `abstract`, `virtual`, `override`, `sealed` class members | generated vtable type, `_vt` storage, implementation thunks, and vtable variables | The authored virtual member is addressable. Raw storage/thunks are not generally ordinary Camp members. | Slot identities and vtables are stable ABI contract and collision participants. |
| erased generic using `sizeof(T)`, `typenameof(T)`, or `vtableof(T:I)` | deterministic capability parameters or retained fields | The expressions are source-visible; the transported field/parameter is normally compiler-owned state. | Capabilities are part of callable/type ABI and must be threaded into generated iterator/lambda/async/lifecycle helpers. |
| generic static member | one erased callable implementation per declared member role, plus distinct constructed-context storage identities where source semantics require them | The declared static member remains Camp-visible. Constructed type information remains available to source tooling, but does not create callable bodies. | Callable emission follows the declaration's erased or representation-carrier ABI; static storage symbols remain unique and stable without inventing source aliases. |
| overload-selector parameter | concrete overload callable identity, e.g. a selector can yield a name such as `writeInt` | **Yes.** The concrete overload name can be called explicitly when needed for disambiguation. | Callable/native collision checking uses the concrete identity. |
| property syntax `x.foo` / assignment | binds existing `getFoo()` / `setFoo(...)` | The accessor methods are real authored/generated methods; property syntax creates no second declaration. | No synthetic property helper should be invented. |
| index/range syntax and `@index`/`@range` | binds existing operation/method and rewrites arguments | Existing target is visible; syntax creates no declaration. | Only call/component lowering follows. |
| `prep` declaration and omitted prep argument | two-phase invocation of the **same** declaration using size and prepared buffer calls | The prep declaration is source API. There is no synthetic array-returning overload and no documented `$prepSize` method. | Prep modifier and expanded buffer components are ABI/metadata facts. Transformation is a call-site fact. |
| async function | callback-shaped ABI entry plus frames, resume functions, continuation callbacks, completion helpers | The original async declaration remains the Camp API and awaitable identity. Frames/resume/continuation helpers are explicitly not source API. | Generated helpers have stable enough emitted identities/provenance for diagnostics and C, but are implementation-only unless another rule exposes one. |
| `await` / `postpone` | generated frame/context, continuation callback, state labels, cleanup | No. These are implementation-only. | They must avoid collision at emitted C level and retain source provenance. |
| lambda | generated function, optional context type/fields/storage/cleanup | No ordinary Camp lookup. The lambda value is visible, not its generated implementation declarations. | Generated identities must be deterministic/collision-safe for emission and dumps. |
| method reference with expanded receiver | materialized receiver storage plus generated call adapter | No. | Adapter is an implementation helper with ABI call shape. |
| shadow class | generated shadow-data type, interface/virtual state, thunks, helpers | Authored hooks and shadow operations are visible. Generated shadow data is explicitly **not** source API. | Private C/generated artifacts may be emitted and collision-checked. |
| export projection | generated projected declaration/forwarding surface | The projected declaration is visible to downstream Camp consumers under the projection's source/API identity. It does not imply every native spelling becomes an alias in the producer. | Projection dependencies must be nameable in the selected exported surface. |
| namespace | namespace-qualified default native spelling | No new source alias: `Pixel_value` is not automatically a Camp lookup name for `Pixel::value`. | Namespace spelling participates in default native symbols. |
| `@symbol` | overridden native identity | No new source name; it must not affect lookup, overload resolution, or metadata identity. | Effective native symbol participates in collisions. |
| static class, enum, newtype, inline/static declarations | deterministic container/member/value/native identities | These are authored Camp declarations, not generated helpers. | Static containers can affect native prefixes even when no C type is emitted. |
| test harness, coverage checkpoint, debug helper, cleanup/discard local | compiler-owned implementation declarations/locals | No ordinary program lookup. | May be visible to compiler-owned instrumentation/emission only. |

Two consequences matter for beta:

1. Visibility is declaration-specific. It cannot be inferred from the word *generated* or from the fact that C emits a symbol.
2. The expanded declaration and the authored declaration coexist. For example, binding `foreach`, a direct `iterator.next(...)`, and an explicit call through the flattened generated callable must resolve to the same generated method identity, not to three unrelated conveniences.

### 1.3 API and metadata are views, not the declaration universe

`dev/docs/semantics/11-metadata-api-surface-and-symbols.md` says Camp API headers describe the source API rather than dumping lowered C. That remains compatible with visible expansion only if "source API" is understood as a presentation/reconstruction view.

The alpha iterator fixture demonstrates one viable scheme: metadata can include generated `numbersIter` and its `next` symbol, while the Camp API header serializes only the exported generator declaration. A downstream compiler can recreate the generated state declaration because the generator syntax completely determines it. This is semantically valid only when:

- expansion is deterministic and versioned;
- consuming an API header recreates exactly the same Camp-addressable declarations, visibility, symbols, and collisions as consuming source;
- metadata/tooling can still correlate the recreated declaration with its producer identity;
- a compiler upgrade cannot silently reinterpret an older package's expansion contract.

Therefore "omitted from the concise API text" must not mean "does not exist in the semantic graph." Likewise, metadata may default to an authored/source-oriented view while retaining expanded declaration identities in a richer semantic surface.

## 2. How alpha implements the semantics

### 2.1 Pass structure

The operative pipeline is in:

- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Passes.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Rewrite.cs`

`DeclarationExpansion` runs before `DeclarationAnalysis` and `MethodBodyAnalysis`. It generates iterator declarations, lifecycle declarations, virtual-dispatch declarations, and interface declarations/accessors/vtables. Declaration analysis then binds types and performs duplicate/component validation. Later rewrite phases complete interface bodies, expand parameter declarations, complete destruction, rewrite definitions, and append generated lambda/context declarations.

That split roughly corresponds to the semantic model:

```text
parsed declarations
    -> early named declaration expansion
    -> declaration binding and collision checks
    -> body binding
    -> late storage/call/body rewrites
    -> C-oriented lowered module
```

It is important that alpha already treats iterators, lifecycle, interfaces, and virtual dispatch differently from lambdas and async machinery: the former need named declaration skeletons early; the latter are created during lowering after source binding.

### 2.2 Generated provenance

`GeneratedDeclarationFactory.cs` and `BindableNode.cs` attach generated-declaration information. The current categories are lifecycle, interface, iterator, lambda, virtual dispatch, and generic capability. Generated definitions retain a reason/source association and often copy namespace, attributes, visibility, and syntax provenance from the owning declaration.

This mechanism is useful but incomplete as a semantic type system: a category does not explicitly say whether the declaration participates in Camp lookup, is part of package reconstruction, is ABI-only, or is implementation-only. Serializers and later passes consequently infer behavior from category, name, or `SourceSyntax` presence.

### 2.3 Iterator expansion

`BindableNodeAnalyzer.Expansion.Iterators.cs` implements generator expansion. The essential behavior is:

- derive the state type from the generator name using `TrimStart('~') + "Iter"`, with containing-type qualification for members;
- reject an immediately conflicting type identity;
- inherit namespace and relevant visibility from the generator;
- create retained parameter/receiver/lifted-local state;
- create a `next` member whose emitted symbol is `<State>_next`;
- create destruction/lifecycle support and an iterator protocol adapter (`op_iter`, emitted as `<State>_iter`);
- rewrite the generator into a factory for the state object/value.

The metadata regression fixture `dev/tests/Metadata/iterator_generator_symbols_metadata.expected.json` contains both the original generator and the generated `numbersIter`, including its fields and `next` symbol. The API fixture `dev/tests/Api/iterator_generator_symbols_api.expected.camp` retains the generator spelling and relies on deterministic re-expansion.

Lifted locals can receive deterministic `__N` suffixes to avoid internal storage conflicts. Those layout names should not be confused with the stable public identity of the generated iterator type and protocol methods.

### 2.4 Interface and virtual expansion

`BindableNodeAnalyzer.Expansion.cs` creates:

- virtual vtable types and `_vt` storage;
- vtable variables and per-slot implementation thunks;
- class/interface storage such as `_vt_<Interface>`;
- interface vtable symbols derived from implementing and interface type identities;
- struct-interface indirect carriers and adjustment thunks;
- the class accessor `get<Interface>()`, with a type-qualified symbol and visibility derived from the implementation contract.

Alpha API serialization knows that the generated interface accessor is a Camp-facing surface and can reconstruct/emit it as required. Vtable storage, carriers, and thunks are filtered as implementation or ABI machinery.

### 2.5 Lifecycle expansion

The lifecycle expansion creates the established roles `op_initnew`, `create`, `op_delete`, and `destroy`. Authored constructor/destructor bodies are moved into generated lifecycle implementations, and legal default lifecycle paths are synthesized where no declaration exists. Exported classes receive enough constructor/destructor surface for a downstream Camp compilation.

Declaration analysis also adds the retained `allocator` field for `within this.allocator`, and generic capability fields/parameters for `sizeof`, `typenameof`, and `vtableof` where required. These additions are not all presented as ordinary authored fields, but their exact visibility follows the language-specific rule: notably, retained `this.allocator` is readable in Camp.

### 2.6 Expanded components

`BindableNodeAnalyzer.ParamsComponents.cs` centralizes most recursive component expansion. It recognizes nominal, structural, array, optional, delegate-like, and iterator shapes. It generally keeps the binding name for the primary carrier and appends stable suffixes such as `_length`, `_specified`, and `_context`. It honors grouped params rules and `@nosuffix`, and it chooses names deterministically rather than silently avoiding a collision.

Declaration validation predicts and reserves these component identities for globals, fields, parameters, and locals before destructive lowering expands the declarations. Calls, returns, defaults, and materialization use corresponding component-shape information.

### 2.7 Collision checking

`BindableNodeAnalyzer.Declarations.cs` and `SymbolNameService.cs` maintain collision sets for source/native symbols and expanded components. Alpha checks top-level identities, type-member identities, explicit effective symbols, and expanded component names. Generated declarations created in the early expansion pass then flow through declaration analysis.

The intent is correct: compiler-defined names are not renamed to escape an authored collision. There is, however, no located regression fixture that specifically proves an out-of-scope extension named like `getItemsIter_next` collides with the `next` method generated for `class iter ... getItems()`. The top-level collision walk treats some type function symbols specially depending on whether their symbol is considered overridden. This exact cross-category case should be treated as an unproven implementation edge until a focused alpha test demonstrates it.

### 2.8 Late, implementation-only generation

`BindableNodeAnalyzer.Lowering.Lambdas.cs` creates generated functions and optional `<owner>_lambdaContextN` types during lowering. Expanded-receiver method references similarly create `<owner>_boundReceiverN` adapters. Async lowering creates frames, callbacks, continuation/resume functions, state labels, and cleanup paths. These are appended after ordinary source body binding and are not entered into normal source lookup.

This timing is appropriate precisely because the semantic documentation classifies these artifacts as implementation-only. They still require deterministic names, provenance, target-safe C identifiers, and native collision handling.

### 2.9 API and metadata filtering

Alpha's API and metadata serializers walk the mutated expanded module and filter generated declarations with category- and name-specific logic. The API serializer reconstructs source-oriented lifecycle, iterator, interface, and projection surfaces. Metadata uses `SourceSyntax`, generated category, and specialized filters to decide what appears. An iterator state can appear in metadata because its generated definition retains source provenance, while lambdas and temporary carriers do not.

This works for established cases, but the policy is distributed and heuristic. `SourceSyntax is null` is not a semantic answer to whether a declaration is Camp-addressable, and category alone cannot distinguish a visible interface accessor from a private interface thunk.

## 3. Discrepancies and recommended resolutions

### 3.1 Documentation discrepancies

#### D1. "Generated" and "source API" are underspecified

Some semantic passages say generated helpers should be omitted from source metadata/API and give broad lists containing lifecycle, iterator, interface, or component machinery. Elsewhere the language guide explicitly calls iterator state types real Camp-visible types and directly calls a generated interface accessor. The user's clarified rule also establishes that ABI-visible iterator methods such as `getItemsIter_next` are callable and collide with extensions of the same identity.

**Resolution:** replace binary source/generated wording with explicit attributes for origin, Camp addressability, ABI addressability, serialization, and implementation visibility. Amend iterator, interface, lifecycle, metadata, and pipeline supplements to use the same table.

#### D2. Iterator naming is described as both real and illustrative

The iterator guide fixes `powersOfTwoIter` as a real type, but later calls C-facing names and fields illustrative and says exact helper names depend on state type and visibility. That is insufficient where generated callable names are a language collision/call contract.

**Resolution:** normatively specify the exact source name, callable/member name, flattened/default native symbol, protocol adapter name, lifecycle names, containing-type qualification, overload-selector interaction, namespace behavior, and visibility/configuration propagation. Mark only private state-layout fields as implementation-variable.

#### D3. API omission can be mistaken for semantic absence

The docs correctly prefer concise source forms in `camp.api`, but do not clearly state that deterministic expansion must be recreated for downstream lookup.

**Resolution:** state that API serialization is a projection. Define whether each visible generated declaration is emitted explicitly or reconstructed by a versioned expansion recipe. Require source/API semantic equivalence tests.

### 3.2 Alpha implementation discrepancies and risks

#### A1. Addressability is inferred rather than represented

`GeneratedDeclarationCategory`, visibility, provenance, and `SourceSyntax` do not provide a direct declaration-level answer to "can Camp bind this name?" Serializer and binder behavior is consequently scattered.

**Resolution:** alpha can remain the bootstrap oracle, but its semantic docs should define the explicit contract. Beta should not copy this implementation limitation.

#### A2. Component naming is duplicated and inconsistent

The main params-component service follows the documented primary binding form (`payload`, `payload_length`). `AbiSurface.cs` contains a separate simplified array expansion using `<base>_elements` and `<base>_length`. Multiple naming implementations risk disagreement between binding, metadata, ABI reports, and emission.

**Resolution:** make one normative expansion/naming service feed binding, collision detection, API/metadata, dumps, and emission. Add a fixture that compares every consumer's identity list.

#### A3. Some addressable expansion is early; component declarations are late

Alpha creates named iterator/interface/lifecycle skeletons early but destructively expands many parameter declarations only during final rewrite, relying on earlier prediction for validation.

**Resolution:** beta should construct immutable expanded declaration/component records before bodies bind. Physical storage lowering can remain late, but identities should not be merely predicted in one service and recreated in another.

#### A4. The exact flattened extension collision is not proven

The intended collision framework exists, but the specific generated iterator member versus out-of-scope extension collision has no located focused regression test and deserves verification.

**Resolution:** add a small Camp semantic regression to the beta conformance suite. Use alpha as a read-only behavior oracle if needed. If alpha fails the documented/clarified rule, record a bootstrap bug rather than designing beta around the failure.

#### A5. API/metadata filters are heuristic

Different artifacts can disagree when visibility is inferred from category/name/source-syntax.

**Resolution:** make artifact inclusion a declarative field or policy computed from a single semantic declaration contract, and test `camp.api`, semantic metadata, dependency reconstruction, and WIR mapping together.

### 3.3 Current beta discrepancies

#### B1. `camp-expansion` treats helpers as absent from the symbol graph

The current test explicitly verifies that `stream$asyncResume` is not found in `camp-symbols`. That is fine for an internal async resume helper, but the model has only broad helper categories and encourages applying the same rule to iterator/lifecycle/interface expansion that may be Camp-addressable.

**Resolution:** store addressable expansion declarations in the same immutable semantic symbol graph as authored declarations, with origin links. ABI-only and implementation-only records may live in related graphs but must have explicit categories.

#### B2. Placeholder names encode the wrong abstraction

Current beta descriptors synthesize `$iterNext`, `$asyncResume`, and `$prepSize`. Alpha has no corresponding names. Iterator methods follow the generated state type/member naming contract; async resume functions are implementation details; prep uses two calls to the same prep declaration and does not create a synthetic prep-size declaration.

**Resolution:** remove generic placeholder helper synthesis. Implement each language feature from its normative naming/addressability contract. In particular, do not create a semantic `$prepSize` declaration.

#### B3. The former B7 plan described lowering as if it created all structures directly toward IR

The former B7.3 wording grouped classes, arrays, delegates, interfaces,
generics, async, iterators, and attributes under "lower to IR." Read literally,
it permitted B7 to create generated types/methods only as WIR artifacts. That
would make them unavailable to earlier lookup, collision, metadata, incremental
dependency, and IDE stages. The reorganized B7 now addresses this in B7.1 and
requires later lowering to consume the resulting identities.

**Resolution:** amend the architecture and B7 plan so B7 consumes an already completed authored-plus-expanded semantic graph. B7 may choose layouts and implementation helpers, but may not first create any Camp-addressable declaration.

#### B4. The former architecture text said generated ABI helpers are never source symbols/API

That blanket statement conflicts with real generated iterator declarations and callable interface accessors.

**Resolution:** replace it with the explicit classification model below.

## 4. Required beta architecture and design changes

### 4.1 Declaration contract

Every semantic declaration should carry independent, immutable fields equivalent to:

```text
origin:
    AUTHORED | DECLARATION_EXPANSION | ABI_EXPANSION |
    IMPLEMENTATION_LOWERING | RUNTIME

addressability:
    CAMP_LOOKUP | ABI_ONLY | IMPLEMENTATION_ONLY | IR_ONLY

semantic_view:
    DECLARED | EXPANDED_CAMP | LOWERED

visibility:
    file-private | internal | public | export

availability:
    normalized requires/configured predicate

serialization:
    EXPLICIT_API_ROW | VERSIONED_RECONSTRUCTION | METADATA_ONLY |
    LOWERING_MAP_ONLY | OMIT

collision_domains:
    source namespace | type member | callable/native | component |
    C identifier/linkage

identity:
    <=32-bit SymbolId plus stable owner/origin/recipe references
```

The actual Camp API should use feature-oriented types rather than one catch-all enum if that gives stronger invariants. The essential requirement is that none of these axes be inferred from another. `DECLARATION_EXPANSION` does not imply hidden; `ABI_ONLY` does not imply public; `export` does not imply Camp-addressable under a generated native spelling.

### 4.2 Revised semantic pipeline

The target pipeline should be:

```text
parse and configure authored declarations
    -> collect authored declaration skeletons
    -> bind enough signature/owner information to select expansion rules
    -> deterministic declaration expansion
         iterator state/types/methods
         default and authored lifecycle surface
         interface accessors and addressable projections
         other language-defined addressable declarations
    -> merge authored + expanded Camp declarations
    -> reserve/check source, member, callable, component, and native names
    -> finish signature/type/conformance binding
    -> bind bodies against the merged graph
    -> compute ABI component/layout graph
    -> lower bodies and add implementation-only artifacts
    -> emit WIR/C and artifact projections
```

Some iterator state layout depends on body analysis (lifted locals and yield state). Split this into an **early public skeleton** and a **late private layout completion**. The state type, callable members, ownership, visibility, and collision identities must exist early. Private fields/state-machine labels can be completed later without changing the public identity.

### 4.3 Module responsibilities

#### `camp-symbols`

- Own the combined authored and Camp-addressable expanded declaration graph.
- Assign stable 32-bit-or-smaller IDs.
- Support lookup without caring whether a declaration was authored or generated.
- Preserve owner, origin, expansion recipe, visibility, availability, and collision identities.
- Keep implementation helpers out of ordinary lookup.

#### `camp-expansion`

Organize by feature rather than one monolithic ABI expander:

- expanded values and parameter components;
- iterators/generators;
- lifecycle and retained allocator;
- interfaces and virtual dispatch;
- generic capability transport;
- export/API projections;
- shared naming and collision-key construction.

The module should expose an internal transaction/coordinator that deterministically produces a complete generation or no generation. Feature helpers should remain file-private unless actually consumed across files; only the coordinator and genuinely shared contracts should be `internal`.

Use one naming service for semantic expansion, ABI shapes, metadata, `camp.api`, `camp.wir-map`, dumps, and C emission. A feature must not reconstruct names locally.

#### `camp-semantics`

- Bind types, conformance, calls, properties, `foreach`, and explicit calls against the merged graph.
- Ensure `foreach` and manual/generated method calls resolve the same SymbolId.
- Record dependency edges from authored bodies to expanded declarations.
- Preserve clean/incremental equivalence when expansion recomputes to the same result.

#### `camp-lowering`

- Consume resolved declaration and operation IDs.
- Implement authored and visible expanded declarations in WIR.
- Add only implementation-only frames, contexts, adapters, temporaries, labels, and cleanup machinery.
- Never mint a Camp-addressable name or decide a source collision.

### 4.4 Collision model

Collision checking must operate over active declarations after `requires(...)` and `configured(...)` selection, and it must distinguish:

- source namespace/type-name collisions;
- type member/invoker collisions;
- flattened callable/native symbol collisions, including out-of-scope extensions;
- expanded component collisions in signatures/storage;
- explicit `@symbol` collisions;
- C identifier and linkage collisions;
- generated ABI-only identities that share the native namespace.

All predetermined language names are reserved. A collision is diagnosed at both the authored declaration that caused expansion and the conflicting declaration where useful. The compiler must not solve it by selecting a different generated name.

The canonical iterator acceptance case should include:

```camp
class iter int getItems()
{
    yield 1;
}

// Must collide with the generated callable identity.
bool getItemsIter_next(getItemsIter* iterator, int* current)
{
    return false;
}
```

Equivalent cases should cover a true out-of-scope extension spelling, namespaces, containing types, overload selectors, `@symbol`, visibility, and mutually exclusive configurations.

### 4.5 `camp.api`, semantic metadata, and `camp.wir-map`

`camp.api` must be sufficient for a dependent Camp compilation to recreate the same semantic graph as source. For each visible expansion family, choose and document one of:

1. serialize generated declarations explicitly with origin links; or
2. serialize the authored declaration plus a schema-versioned, deterministic expansion recipe.

The recommended design is to retain concise source declarations while recording normalized expansion contracts/identities in structured semantic metadata. That preserves readable Camp APIs without making downstream correctness depend on an undocumented frontend heuristic. If the textual `camp.api` alone is the package input, its schema/version and source declaration must still deterministically recreate the identical graph.

Semantic metadata should support at least two views:

- an authored/default view for documentation and ordinary tooling;
- an expanded semantic view containing every Camp-addressable generated declaration and enough ABI-only identity information for diagnostics and conformance.

`camp.wir-map` should map WIR functions/types/fields back to authored or expanded SymbolIds and origin chains. Implementation-only artifacts map to the source operation/declaration that caused them, but do not receive fake Camp lookup identities.

### 4.6 Incremental behavior

Expansion output is a semantic query result. Its fingerprint must include:

- normalized authored declaration/signature;
- owner/namespace and effective visibility;
- active configuration predicate;
- target facts only where the semantic expansion truly varies by target;
- expansion schema/compiler version;
- dependency result fingerprints for interfaces, bases, generic constraints, and referenced shapes.

A trivia or private-body edit should reuse the expansion graph. A signature, selector, visibility, configuration, interface/base, or generator-kind edit must recompute the affected expansion and collision set. If recomputation produces an equivalent expanded result, downstream bodies should retain reuse.

### 4.7 Integrated plan changes

The pre-B7 reorganization integrates this report as follows:

1. `3-camp-compiler-architecture-plan.md` replaces the blanket generated-helper exclusion and places visible declaration expansion before body binding/lowering.
2. B7.1 is the bounded expansion-conformance stage. It corrects the graph/model without reopening the completed B6 ledger.
3. B7.1 requires direct lookup/call and collision tests for every visible expansion family.
4. B7.5 implements advanced objects and state machines from the semantic identities established in B7.1 rather than inventing WIR-only Camp declarations.
5. The `camp.api`, metadata, and `camp.wir-map` plans specify reconstruction, addressability, and origin behavior.
6. B7.2 delivers a first executable scalar lowering slice, and B7.3 immediately exposes it through basic `campc build` and `campc run` commands.

This is not a request to implement every C layout before B7. The prerequisite is the semantic identity, lookup, collision, provenance, and artifact contract. Layout and implementation-only lowering remain B7 work.

## 5. Conformance test program

All maintained tests should be Camp `@test` tests unless a particular non-`@test` boundary has a documented special justification.

### 5.1 Feature matrix

For every row in the construct inventory that creates a stable declaration/component:

- assert exact generated source/member/native/component names;
- assert positive lookup and direct call where Camp-addressable;
- assert negative lookup where ABI-only or implementation-only;
- assert collision with an authored declaration/extension/component;
- assert visibility (`file-private`, `internal`, `public`, `export`);
- assert namespace, containing-type, and static/extension behavior;
- assert mutually exclusive and simultaneously active `configured`/`requires` variants;
- assert generic and expanded-value substitutions;
- assert source compilation and dependency-via-`camp.api` produce equivalent semantic graphs;
- assert metadata and `camp.wir-map` refer to the same SymbolIds/origins.

### 5.2 Essential focused cases

- `struct iter` and `class iter`: generated type, `next`, cleanup, protocol adapter, receiver retention, generic capabilities, expanded yielded type, failure slot, direct call, and extension collision.
- interfaces: callable `getI()`, inherited accessor behavior, class slot, struct carrier non-addressability, vtable/thunk identities, and export reconstruction.
- lifecycle: explicit/default constructor and destructor, create/destroy behavior, retained readable allocator, and hidden helper boundaries.
- expanded values: arrays, optionals, delegate/once/async/iter, nested params, unnamed `argN`, default/named arguments, returns, thrown, `struct(T)`, fixed-array non-expansion, and exact component collision.
- overload selectors: direct concrete callable name and collision.
- prep: prove two calls target the same declaration and that no synthetic prep-size symbol enters lookup.
- async/lambda/postpone/expanded receiver: prove helper names are absent from Camp lookup while WIR origin mapping remains complete.
- namespace and `@symbol`: prove emitted identities collide correctly without becoming source aliases.
- source/API parity: compile a consumer once against source and once against generated API/package data, then compare resolved declarations, diagnostics, metadata identities, and WIR ownership.

### 5.3 Alpha oracle policy

Use the alpha compiler only as a read-only behavior oracle. Do not alter it to make a beta test pass. Where alpha behavior contradicts the normative semantic or the clarified Camp-addressability rule, record a bootstrap compiler bug with an exact minimal repro and pause dependent beta work according to protocol.

## 6. Recommended decision

Do not proceed into substantive B7 lowering with the current beta `camp-expansion` abstraction. First perform a bounded semantic expansion correction that:

- defines the addressability matrix normatively;
- replaces placeholder helpers with feature-specific contracts;
- enters visible generated declarations into `camp-symbols` before body binding;
- centralizes naming and collision identities;
- makes API/package reconstruction equivalent to source;
- proves the iterator/extension collision and direct-call cases.

This is a contained architectural correction, not a wholesale compiler rewrite. The monster in the weeds would be discovering after WIR and code generation are built that generated iterator/interface/lifecycle declarations lack stable semantic IDs and were never visible to lookup. Fixing that later would cut across symbols, semantics, incrementality, metadata, package consumption, WIR mapping, diagnostics, and C emission. Establishing the expanded semantic graph now keeps B7 a lowering phase and preserves Camp's defining rule that its language-generated declarations are real declarations when the language says they are.

## Primary references

Semantic and language contract:

- `dev/docs/semantics/01-binding-analysis-and-lowering-pipeline.md`
- `dev/docs/semantics/02-expanded-forms-and-abi-shapes.md`
- `dev/docs/semantics/06-generics-erasure-and-capabilities.md`
- `dev/docs/semantics/07-callable-lowering-and-context-ownership.md`
- `dev/docs/semantics/08-async-resumption-lowering.md`
- `dev/docs/semantics/09-interface-vtables-and-dynamic-dispatch.md`
- `dev/docs/semantics/10-construction-destruction-and-allocation.md`
- `dev/docs/semantics/11-metadata-api-surface-and-symbols.md`
- `dev/docs/semantics/14-core-expression-statement-and-access-semantics.md`
- `dev/docs/semantics/15-shadow-classes-and-foreign-extension.md`
- `dev/docs/language/06-functions-methods-and-callables.md`
- `dev/docs/language/12-interfaces-and-dynamic-dispatch.md`
- `dev/docs/language/14-iterators-foreach-and-generated-sequences.md`

Alpha implementation:

- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Passes.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Rewrite.cs`
- `dev/src/Camp.Compiler/GeneratedDeclarationFactory.cs`
- `dev/src/Camp.Compiler/BindableNode.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Expansion.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Expansion.Iterators.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Declarations.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.ParamsComponents.cs`
- `dev/src/Camp.Compiler/SymbolNameService.cs`
- `dev/src/Camp.Compiler/BindableNodeAnalyzer.Lowering.Lambdas.cs`
- `dev/src/Camp.Compiler/AbiSurface.cs`
- `dev/tests/Metadata/iterator_generator_symbols_metadata.expected.json`
- `dev/tests/Api/iterator_generator_symbols_api.expected.camp`

Beta architecture and current implementation:

- `3-camp-compiler-architecture-plan.md`
- `B7-camp-lowering-execution-and-debugging.md`
- `beta/projects/camp-compiler/modules/camp-expansion/src/camp_abi_expand.camp`
- `beta/projects/camp-compiler/modules/camp-expansion/tests/camp_abi_expansion_tests.camp`
