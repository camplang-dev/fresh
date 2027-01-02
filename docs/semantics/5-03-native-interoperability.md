<a id="native-interoperability"></a>

# 3. Native interoperability and calling conventions

Native code needs to know which symbol to bind, how to pass each argument and where to find the result. This section describes those parts of Camp’s application binary interface (ABI), including target-specific conventions, dispatch tables, lifecycle operations and atomic intrinsics.

The [Camp API][exported-apis-module-compatibility] preserves the source information a Camp caller needs before making that call.

## Contents

- [3.1 External declarations](#external-declarations)
  - [3.1.1 External storage](#external-data)
- [3.2 Native symbols and default naming](#native-symbols-default-naming)
- [3.3 Explicit symbol names](#explicit-symbol-names)
- [3.4 Symbol lookup and collisions](#symbol-lookup-collisions)
  - [3.4.1 Names introduced by a declaration](#generated-name-reservations)
  - [3.4.2 Reserved native names](#reserved-native-names)
- [3.5 Calling convention specifiers](#calling-convention-specifiers)
- [3.6 Type specifiers](#type-specifiers)
- [3.7 Specifier aliases and defaults](#specifier-aliases-defaults)
  - [3.7.1 When a name looks like a specifier](#specifier-positions)
  - [3.7.2 Resolving alternatives](#specifier-resolution)
  - [3.7.3 Explicit defaults and inheritance](#explicit-abi-defaults)
- [3.8 Target-dependent sizes and alignment](#target-dependent-sizes-alignment)
- [3.9 Storage representation](#storage-representation)
- [3.10 Expanded parameters and results](#expanded-parameters-results)
  - [3.10.1 Argument order](#native-argument-order)
  - [3.10.2 Passing an expanded destination](#native-output-parameters)
  - [3.10.3 Result order](#native-result-order)
  - [3.10.4 Component names](#native-component-names)
- [3.11 Callable and interface representation](#callable-interface-representation)
  - [3.11.1 Call pointers and contexts](#native-callable-components)
  - [3.11.2 Asynchronous calls and completions](#native-async-completion)
  - [3.11.3 Interface and witness receivers](#native-interface-receivers)
  - [3.11.4 Table layout and forwarding](#native-table-layout)
  - [3.11.5 Forwarding through a virtual slot](#native-virtual-forwarding)
  - [3.11.6 Dispatch and witness symbols](#native-dispatch-names)
- [3.12 Generic calling conventions](#generic-calling-conventions)
  - [3.12.1 Written outputs and generated result storage](#generic-result-argument-order)
- [3.13 Native lifecycle boundaries](#native-lifecycle-boundaries)
  - [3.13.1 Allocator parameters](#native-lifecycle-allocators)
  - [3.13.2 Foreign objects](#foreign-lifecycle)
- [3.14 Reserved intrinsic identities](#reserved-intrinsic-identities)
- [3.15 Atomic operations](#atomic-operations)
- [3.16 Implementation-defined ABI behavior](#implementation-defined-abi-behavior)

<a id="external-declarations"></a>

## 3.1 External declarations

`extern` declares a function, storage location or type supplied elsewhere. It determines who provides the implementation. [Visibility][visibility-modifiers] determines who may use the declaration. An external function declares the signature and ends with a semicolon. Its provider must implement the specified native contract.

```camp
@import("c")
@symbol("abs")
extern int absolute(int value);

export int main() => absolute(-7);
```

On a host providing the C function `abs` with this signature, the program returns `7`. Camp calls the source function `absolute`. `@symbol` binds it to `abs`.

`@import` accepts exactly one unnamed string literal on an external declaration. It names a logical provider. A runtime that binds declarations dynamically may use that name to distinguish providers. The attribute is metadata. It does not change the symbol, supply a library or guarantee that the provider exists.

<a id="external-data"></a>

### 3.1.1 External storage

An external variable designates storage owned by its provider. Reads and writes access that storage under the declared qualifiers. Even an external constant cannot have an initializer in the importing declaration.

**INVALID EXAMPLE:** The declaration attempts to initialize storage supplied by another provider.

```camp
extern int counter = 3;
```

Removing `= 3` leaves a declaration of `counter`. A reference to an imported variable’s address has a further restriction. The address may first become available when the program loads. On every target it is an error to use it in a global’s initial data, including inside an aggregate.

**INVALID EXAMPLE:** The initial value of `saved` requires the address of imported storage.

```camp
extern int counter;
int* saved = &counter;
```

A function can take the address after loading.

```camp
extern int counter;
int* saved;

void remember() { saved = &counter; }
```

Calling `remember` stores the address of the provider’s variable. On Windows, a native data symbol exported by a selected shared library binds as a shared import. Otherwise the declaration is an ordinary external reference that can bind static storage. If both supply the symbol, the shared definition takes precedence.

<a id="native-symbols-default-naming"></a>

## 3.2 Native symbols and default naming

Camp resolves a declaration by its source name. It then uses the declaration’s *effective native symbol* for the binding. An [explicit name](#explicit-symbol-names) replaces the default. Platform-specific linkage decoration is applied after that choice.

| Declaration | Default name |
|---|---|
| Root declaration | Its own name, using the concrete callable name for an overload |
| Namespaced function, global or inline constant | [Namespace prefix][namespace-prefix-rules], underscore, declaration name |
| Namespaced type | Prefix followed directly by a name starting with an uppercase ASCII letter, otherwise joined with an underscore |
| Method, static field or enum value | Effective owner name, underscore, member name |
| Member of a static class | Same owner rule, even though the container has no separate native type |
| Extension outside a type | The declaring namespace supplies the prefix. The receiver or static owner supplies the type part of the member name. |

For an overload, append the selector’s [type fragment][selector-name-fragments] to the family name before forming the member or namespace name. Moving the selector past an ordinary parameter does not change that fragment. For example, the `int` entry of the [two-argument `write` family][metadata-identity-source-representation] has the callable name `writeInt`.

A projection uses the projected namespace, owner and selected member names for its defaults. A renamed function can require a forwarding entry. An import alias or a `using` declaration never changes a default. Even an `extern` in a namespace receives the namespace prefix. Place the declaration at the root or supply `@symbol` when a foreign name must stay unprefixed.

Generated names derive from the effective name of the owning declaration. This includes lifecycle and dispatch entries, callable adapters, async and formatting helpers. For a generator, append `Iter` to the effective factory symbol. Its `next`, `destroy` and `op_iter` helpers use that state symbol as their prefix. See [generated iterator names][generator-symbols] for the exact spellings and the effect of a factory override.

<a id="explicit-symbol-names"></a>

## 3.3 Explicit symbol names

`@symbol` supplies the complete native spelling. Apply it to a class, struct, interface, newtype, enum or enum value, global or static storage including inline constants, instance field, function, method or parameter of a function or method. It is an error on an alias or generic parameter.

```camp
namespace Ink;

@symbol("pigment")
export struct Colour
{
    @symbol("r") int red;
    export int intensity() => this.red;
}

export int main()
{
    Colour c = { 7 };
    return c.intensity();
}
```

The program returns `7`. Native code sees the type `pigment`, its field `r` and the method `pigment_intensity`. The method still uses `this.red`. An override on the method itself would replace the entire `pigment_intensity` name. A parameter override names the native parameter, leaving Camp calls and the body free to use the source name. Neither a parameter nor an instance field has independent linkage.

Supply one string literal or a conditional choice of literals using `configured`. Each condition must be a configuration query. Check the flag expressions in every alternative. Apply native name checks to the selected spelling.

A field or parameter must have one native name across targets. A conditional choice for either must be settled by library configuration. Leaving a target or variant to choose between names is an error. A function entry point can retain a target-dependent choice.

```camp
@symbol(configured(OS_WINDOWS) ? "win_count" : "count")
export int count(int n) => n;

export int main() => count(4);
```

The program returns `4`. The binding is `win_count` on Windows and `count` elsewhere. The [portable API][configuration-dependent-apis] retains the target choice.

The spelling must be a valid native identifier. A Camp keyword or a known specifier such as `_targettype` can be a native name if the target accepts it. A C keyword cannot. An external **function** symbol may also contain `$` on targets supporting such suffixes, as in `readdir$INODE64`. This exception does not extend to types, data or Camp-defined functions.

An override does not change source lookup, overload selection, interface conformance, callable ascription, metadata identity or documentation targets. [`symbolof`][attribute-arguments] obtains the emitted name in metadata.

<a id="symbol-lookup-collisions"></a>

## 3.4 Symbol lookup and collisions

Check emitted identifiers independently of source lookup, before linker decoration. Include the module’s declarations, the public names of its imports, projections, overrides, expanded components and required generated declarations. Distinct declarations cannot claim the same native name in the same scope, even if their requirements are mutually exclusive.

**INVALID EXAMPLE:** The functions have different source names but both bind `same`.

```camp
@symbol("same")
int first() => 1;
@symbol("same")
int second() => 2;
```

Changing the second override to `@symbol("other")` gives the functions distinct symbols.

Instance field names compete within the layout of the same type. An instance field `value` of `Box` can coexist with a free `Box_value`. Static fields and methods compete at global scope. This difference does not change the field’s identity for metadata.

Check the [generated names](#generated-name-reservations) that a declaration requires, even when they are absent from the Camp API. A conflict is an error at the source declaration responsible for the name. Removing an unused definition during code generation cannot make a conflicting declaration valid.

An [inline constant][inline-constant-reservations] or enum value also reserves its emitted macro name against parameters, locals, lambda parameters and instance fields. This includes imported and overridden names. Enum values remain scoped to their enum in Camp. It is the emitted name that competes with a constant or local.

**INVALID EXAMPLE:** A parameter reuses the emitted name of the inline constant.

```camp
inline int LIMIT = 4;
int scale(int LIMIT) => LIMIT * 2;
```

Renaming the parameter and its use to `n` leaves the constant available. Ordinary lexical shadowing cannot protect an identifier from macro substitution.

<a id="generated-name-reservations"></a>

### 3.4.1 Names introduced by a declaration

One Camp declaration can require several C declarations. For example, a function that accepts an array needs a parameter for its length. A class implementing an interface can need a field in each object, a function to obtain the interface view and a variable pointing to a table shared by all instances.

**Rationale (non-normative).** These names matter even to a program written entirely in Camp. Two names that are unambiguous in Camp can denote competing declarations in the same C scope. Choosing a different name in one compilation could also leave a separately compiled caller looking for the original symbol.

| Where the name is reserved | What to include |
|---|---|
| Local scope or parameter list | The [components](#native-component-names) of each binding, including a [prepared buffer][prepared-result-declarations], and the receiver, context, allocator, [error][error-channels-thrown], capability, completion and result slots the signature needs |
| Object or state layout | Expanded fields, [retained allocator][retained-allocators] and [capability fields][capability-forwarding-retention], class and interface table pointers, and fields inherited in the same layout |
| Table or temporary carrier | The slots of that table, base tables, or the fields of the [carrier](#native-table-layout) used for a view |
| Module and public imports | Expanded global and static storage, [lifecycle functions](#native-lifecycle-boundaries), [dispatch and witness declarations](#native-dispatch-names), [iterator types and methods][generator-symbols] and any required [export forwarding entries][generated-declarations] |

Reserve a name only when the corresponding declaration is required. For example, a written `destroy` method on a class without a destructor suppresses the implicit helper. Only the written method claims that name. Where Camp requires a particular name, changing it to avoid a conflict is an error.

A reservation alone does not make a name available to Camp code. For example, `items_length` is reserved for a view named `items`. The program reads the count through `items.length`. Other features expressly introduce names that a program can use, including [iterator types][generator-symbols] and [class interface accessors][class-implementations]. Publication follows the [consumer’s contract][generated-declarations].

A compiler also needs private names for such things as lambda functions and capture types, bound receiver adapters, saved calls, async frames and continuations, formatting temporaries and storage for erased values. It must keep these declarations distinct from each other and from program declarations. A private spelling chosen for a temporary creates no Camp binding or general reservation on names that resemble it.

<a id="reserved-native-names"></a>

### 3.4.2 Reserved native names

Check [source keywords][reserved-words] before constructing a native name. Check the resulting identifier against C keywords, the target’s reservations, leading underscores and the fixed set of standard names below.

- A root name beginning with an underscore is an error, including a root namespace that would supply such a prefix. An owner or namespace prefix can make an underscored member or nested name safe. Bare parameters, locals and instance fields have no such protection.
- External declarations and their fields and parameters are exempt from the leading-underscore rule. An explicit `@symbol` can also start with an underscore. Only an explicit external binding to an existing entity may use a reserved standard name as its override.
- Aliases emit no identifier and are exempt from the underscore and standard-name checks. Keyword restrictions still apply. The discard `_` emits no name. Declared configuration flags follow the keyword, underscore and standard-name restrictions.
- An implementation must also avoid conflicts introduced by its own helper names, header guards and includes. If its C output keeps a configuration flag as a macro, a flag with the name of another macro that the output defines for a module is an error. A public declaration, one of its parameters or an interface slot cannot take the C name of a constant’s macro, of a macro for a condition used in the header, or of a support macro of the generated headers. The implementation chooses an include guard that conflicts with none of them.

The same 131 standard names are reserved on every target. In this list replace `N` with each of `8`, `16`, `32` and `64`. Join each prefix in a row with each suffix in that row.

| Prefixes | Suffixes |
|---|---|
| `int`, `uint`, `int_least`, `uint_least`, `int_fast`, `uint_fast` | `N_t` |
| `intptr`, `uintptr`, `intmax`, `uintmax` | `_t` |
| `INTN_`, `INT_LEASTN_`, `INT_FASTN_`, `INTPTR_`, `INTMAX_`, `PTRDIFF_`, `SIG_ATOMIC_`, `WCHAR_`, `WINT_` | `MIN`, `MAX`, `WIDTH` |
| `UINTN_`, `UINT_LEASTN_`, `UINT_FASTN_`, `UINTPTR_`, `UINTMAX_`, `SIZE_` | `MAX`, `WIDTH` |
| `INTN_`, `UINTN_`, `INTMAX_`, `UINTMAX_` | `C` |

The remaining names are `size_t`, `ptrdiff_t`, `max_align_t`, `nullptr_t`, `wchar_t`, `NULL`, `offsetof`, `unreachable` and `NDEBUG`. The list excludes `rsize_t` and `RSIZE_MAX`.

<a id="calling-convention-specifiers"></a>

## 3.5 Calling convention specifiers

A *calling convention specifier* (callspec) selects how the native caller and callee transfer control, arguments and results. A [type specifier](#type-specifiers) selects a representation for one carrier. A function pointer can need both choices.

```camp
_targetcall int twice(int n) => 2 * n;

export int main()
{
    fn _targetcall int(int) _targettype f = twice;
    return f(3);
}
```

This returns `6`. The leading `_targetcall` applies to `twice`. In the variable’s type, the specifier after `fn` describes the call and `_targettype` after the parameter list describes the pointer itself.

A function or method takes its callspec before the result type. A type declaration can take a leading callspec. In a concrete `fn`, `delegate`, `async` or `once` signature, including the underlying signature of a callable newtype, write it immediately after the callable keyword. A raw `fn*` has no signature and cannot have a callspec.

Only one callspec is allowed per declaration or concrete callable. Two leading specifiers cannot stand for a call convention and a carrier. A variable cannot take a leading callspec. Its type can contain a callable with a callspec of its own.

These are the built-in callspecs. Each use needs a proof of the requirement beside it.

| Callspec | Requirement |
|---|---|
| `_cdecl` | `OS_WINDOWS \|\| (OS_LINUX && ARCH_X86)` |
| `_stdcall` | `OS_WINDOWS` |
| `_fastcall` | `OS_WINDOWS && !ARCH_X16` |
| `_pascal` | `OS_WINDOWS && ARCH_X16` |
| `_sysv` | `ARCH_X64 && (OS_LINUX \|\| OS_MACOSX)` |
| `_msabi` | `ARCH_X64` |

`_thiscall` is reserved for the convention of C++ member functions on 32-bit Windows. No target offers it yet.

A requirement says where source can name a callspec. It does not say that the convention differs there from the default: on x64 Windows `_cdecl`, `_stdcall`, `_fastcall` and `_msabi` all call as a function without a callspec does, and code shared with 32-bit Windows still writes them.

A target description can add callspecs of its own, and can offer a built-in one on a target of its own. A use then needs a proof of any one of the requirements under which the callspec is offered. When a target is selected, it must also offer every callspec that active code uses.

[`_winapi`](#specifier-aliases-defaults) is a library alias. Whether the target implements two conventions identically does not remove the requirement to check the declaration against the contract it implements.

<a id="type-specifiers"></a>

## 3.6 Type specifiers

A *type specifier* (typespec) follows the carrier it describes. Each eligible pointer level or wrapper has its own position. Applying a specifier to the outer carrier leaves the inner types unchanged.

| Written type | Where a typespec can go |
|---|---|
| `nint`, `nuint`, `string`, `wstring`, `astring` | Immediately after the type |
| Pointer, including `void*` and raw `fn*` | After that `*` |
| Array view or optional | After `[]` or `?` |
| Concrete `fn`, `delegate`, `async` or `once` | After the parameter list |
| Other primitives, `untyped`, fixed array or generic construction itself | No position |
| Named type, generic parameter, alias or reference to a callable newtype | No position on the name itself |

Eligibility depends on the type as written. An alias of a pointer does not acquire a specifier position by resolving to a pointer. A surrounding pointer still has its own position. An eligible position also needs a specifier that the target permits for that carrier.

On a target supporting near pointers, `int[] _near` applies the domain to the elements pointer and natural count of the view. In `(int* _near)[]` the elements are near pointers and the view itself has the ordinary representation. In `byte* _far * _near` the outer pointer is near and the pointer it addresses is far.

**INVALID EXAMPLE:** A fixed-width `int` has no typespec position.

```camp
int read(int _targettype value) => value;
```

Removing `_targettype` makes the declaration valid.

**INVALID EXAMPLE:** The alias and the explicit default both occupy the same pointer’s specifier position.

```camp
alias _plain = _targettype;
int read(int* _plain _targettype p) => *p;
```

Keeping only `_plain` is valid. Duplicate checks precede alias expansion and normalization of defaults for compatibility. Even identical specifiers cannot occupy one position twice.

<a id="specifier-aliases-defaults"></a>

## 3.7 Specifier aliases and defaults

Camp recognizes specifier syntax by spelling and position. The name starts with one underscore and a lowercase ASCII letter. Continue with lowercase ASCII letters or digits, optionally separated into groups by single underscores. A trailing underscore or adjacent underscores are invalid in a specifier name.

Known specifiers are reserved even in inactive target variants. An unknown name with that spelling can be an ordinary identifier where the grammar and [native name rules](#reserved-native-names) allow it. The names available for resolution come from visible specifier aliases, then the language defaults, then the supplied target catalogue. Other target descriptions do not contribute names.

<a id="specifier-positions"></a>

### 3.7.1 When a name looks like a specifier

A leading word is a callspec only when a result type and declarator remain. After a callable keyword, a result type must remain. Thus in `fn _a()` the word `_a` occupies the result position. After a type, a specifier-shaped word before another name or continued type structure occupies a typespec position, even if the carrier will be rejected.

A variable declaration that requires a name reserves the final identifier before `;`, `=` or `,` for that name. A cast has no name position. In a parameter list the name can be omitted. An eligible carrier’s open typespec position takes priority before `)`, `,` or `=`. A plain named type or fixed array has no such position.

**INVALID EXAMPLE:** With no specifier named `_value`, the pointer parameter has an unknown typespec.

```camp
extern int read(int* _value);
```

Fill the position to give the external parameter that name.

```camp
extern int read(int* _targettype _value);
```

Now `_targettype` selects the ordinary pointer representation and `_value` names the parameter. The same parsing distinction applies to callable parameters and callable newtype declarations.

<a id="specifier-resolution"></a>

### 3.7.2 Resolving alternatives

A specifier-shaped alias name must denote a specifier. An ordinary alias cannot denote one. Chaining is allowed. Cycles are errors. Conditional aliases need exactly one unguarded final fallback. Check the kind of **every** alternative even when its condition is false. Mixing a callspec and a typespec is an error.

```camp
alias _api = configured(OS_WINDOWS): _stdcall, _targetcall;

_api int twice(int n) => n * 2;
export int main() => twice(3);
```

The call returns `6`. The alias chooses `_stdcall` on Windows and the target default elsewhere. The first matching choice wins. Resolving the kind of an unselected alternative does not require proof that it is available. Using the selected alternative requires its availability and any guard on the alias itself.

A namespace path, namespace alias or `global::` can qualify a specifier wherever one is allowed, including an alias alternative. Only the final name must have specifier spelling. Failed qualification cannot fall back to the same unqualified name. An API must preserve the binding across different imports.

A known but unavailable specifier is distinct from an unknown one. Diagnose an unknown name, wrong kind, invalid placement, unsuitable carrier, unmet requirement or repetition at the relevant occurrence. Only selected uses need a native spelling or equivalent target support.

The standard library declares `_winapi` as an alias of `_stdcall`, including on 16-bit Windows. The alias adds no guard, but every use needs `OS_WINDOWS`. Without that library, use the target convention directly or declare a suitable alias.

<a id="explicit-abi-defaults"></a>

### 3.7.3 Explicit defaults and inheritance

`_targetcall` and `_targettype` are always available, even without a target catalogue or standard library. They cannot be shadowed, configured or redefined. They do not introduce domains, widths, ordering or conversion endpoints. They request the normal target choices, including distinct data and code pointer defaults and the selected variants. They introduce no native annotation of their own.

For an ordinary callable, spelling the default gives the same effective convention as omission. In an implementation of a slot, **omission** can inherit the convention required by that slot. **Explicit** `_targetcall` commits to the target default and must match. An alias selecting `_targetcall` makes the same commitment. Preserve that distinction in [published signatures][preservation-defaults-attributes].

<a id="target-dependent-sizes-alignment"></a>

## 3.8 Target-dependent sizes and alignment

Use the selected target’s widths and alignment when laying out storage, evaluating `sizeof`, folding constants and checking [pointer conversions][target-dependent-conversions]. A compiler running on a wider machine cannot substitute its host widths. A target can distinguish data pointers, code pointers and natural integers and assign widths by domain.

```camp
export int main()
{
    return (int)sizeof(nuint);
}
```

This returns `8` on the built-in x64 targets and `4` on x86. It measures the unsigned [natural integer][natural-integers]. A pointer with an explicit domain can have a different size. For example, built-in Windows X16 has two-byte `_near` and four-byte `_far` and `_huge` pointers. The [memory model][character-set-variants] selects the unannotated defaults. X16 supports declaration and representation checks only.

For the built-in Windows and Linux x86 targets and WASI, the ordinary data pointer occupies four bytes with four-byte alignment. On the built-in x64 and Arm64 targets it occupies eight bytes with eight-byte alignment. These figures do not describe an explicitly selected pointer domain or a struct containing a pointer.

The implementation documents target-specific size, alignment and padding choices. Use the alignment of the actual type at a storage boundary. Equal byte counts alone cannot establish compatible layout or make it valid to read one type through a pointer to another.

<a id="storage-representation"></a>

## 3.9 Storage representation

The native representation must preserve the [primitive type][primitive-types] contract, including integer width and sign, floating-point format and the units of characters and strings. The native spelling of a Boolean, natural integer or pointer depends on the target. Using a primitive unsupported by the selected target is an error at the use.

| Camp storage | What native code receives |
|---|---|
| Enum | Integer representation of its declared carrier, with a named constant for each value |
| Inline constant | Typed constant, with no mutable storage or independent address |
| [Fixed array][fixed-arrays] | Inline storage for its declared extent |
| Struct | The selected [field layout][fields-object-layout], including exposed expanded components |
| Imported class | Opaque identity. Only the provider knows the instance layout. |
| String | A pointer to zero-terminated code units in the declared representation |
| Array view | An elements pointer and a natural-width element count, including for `void[]` |

A C interface uses an integer typedef and value constants for an enum so a native compiler’s enum-width choice cannot change the carrier. A value’s name derives from the effective enum symbol unless individually overridden.

The header publishes every exported enum, newtype, interface table and inline constant, whether or not a function uses it. An inline constant that holds a `wstring` or a pointer to `wchar` or `uchar` text has no macro, because C99 has no literal for it. A declaration that isn’t exported stays out.

An [expanded value][expanded-values] can occupy several independent locations. There is no general adjacency guarantee. An address of a view carries the addresses of the elements slot and the length slot. A pointer to the first component alone cannot identify both. Adding element constness keeps the same two addresses. It does not add another pointer level. [Erased whole storage][erased-storage-void-v] instead holds one complete value.

For example, a pointer to a view of integers needs the address of a pointer and the address of a count. A pointer to one [whole view in erased storage][converting-whole-storage] needs only the address of that object. Converting the latter to the former locates the two components within the object. Passing its address twice would make both arguments refer to the same bytes.

Native producers of raw storage must initialize all the bits the contract requires. Reading uninitialized storage is invalid. Byte order, padding, pointer representation and numeric formats can differ, so a native object’s bytes do not define a portable serialized value.

<a id="expanded-parameters-results"></a>

## 3.10 Expanded parameters and results

Bind source arguments, resolve defaults and determine the actual receiver before expanding values. Each source argument is evaluated once. The order of native slots does not impose an [evaluation order][argument-evaluation] on the source expressions.

<a id="native-argument-order"></a>

### 3.10.1 Argument order

1. Supply the receiver or closure context when the call needs one. An expanded receiver contributes each of its components here.
2. Replace each ordinary parameter in place by its components in order. An `in` or `out` reference passes the address of each required component. A written output stays where it was declared.
3. Pass the allocator, error destination and capability arguments that the contract requires in their [declared order][parameter-declarations]. With an error destination, the allocator precedes it and capabilities follow it. Without a `thrown` parameter a capability can precede the allocator. The native call preserves that order too.
4. Append any destinations generated for the result. An [async call](#native-async-completion) delivers the outcome through a completion instead.

The same order applies to direct calls, constructors, methods, function pointers, delegates, exported entry points, table slots and forwarding code. A default occupies the same position as an explicit argument.

| Parameter | Native components in order |
|---|---|
| `int[] items` | `items` pointing to the elements, `items_length` of type `nuint` |
| `int? value` | `value`, Boolean `value_specified` |
| `int[]? items` | `items`, `items_length`, `items_specified` |
| Delegate, `once`, async callable or iterator named `action` | `action` holding the call pointer, `action_context` |
| Optional delegate newtype named `action` | `action`, `action_context`, `action_specified` |

```camp
export int read(int[]? items, int fallback)
{
    return items.specified ? (int)items.length : fallback;
}

export int main()
{
    int[] items = { 1, 2 };
    return read(items, 4) + read(default, 4);
}
```

This returns `6`. The first call passes the elements, count `2`, presence `true` and fallback `4`. The second passes a missing view, so `read` uses `4`. The presence flag follows the complete payload even when the payload has several components.

Preserve the association between components when passing a slice, converting a string to a character view or forwarding under different parameter names. A computed length belongs to its pointer. The next numeric argument cannot supply that length. A parameter containing the letters `context` does not thereby identify a context component.

A [program entry][program-entry-termination] taking `string[]` receives a pointer to the strings and a natural-width count. The native entry borrows the C runtime’s narrow argument strings, including the program name, for the duration of the call without copying or transcoding them.

<a id="native-output-parameters"></a>

### 3.10.2 Passing an expanded destination

A view passed by value contributes a pointer and a count. To replace the caller’s view, the callee needs the address of each of those two locations.

```camp
export void replace(int[] items, out scoped(items) int[] dest) { dest = items; }

export int main()
{
    int[] values = { 3, 5 };
    int[] view;
    replace(values, out view);
    return view[1] + (int)view.length;
}
```

This returns `7`. The native call passes four arguments in order.

| Component | Value passed |
|---|---|
| `items` | Pointer to the first integer |
| `items_length` | Count `2` |
| `dest` | Address of the caller’s elements pointer |
| `dest_length` | Address of the caller’s count |

Assigning `dest` updates both locations. The two views now refer to the same integers. The function copies no elements and returns native `void`. The [lifetime dependency][returned-values-output-parameters] prevents the caller from keeping `view` longer than its backing allows.

An `in` parameter of the same view type also receives both component addresses. The [input rules][passing-inputs] prohibit replacing the argument through them. A parameter of type `int[]*` carries both addresses, with the access and lifetime rules of the declared pointer. Equal native shapes do not make these signatures interchangeable.

<a id="native-result-order"></a>

### 3.10.3 Result order

A scalar result uses the native return position. An ordinary expanded result returns its first component there. The caller supplies writable addresses for the remaining components at the end of the call. Use `result_length`, `result_context` and `result_specified` as applicable, in the same component order as a parameter.

```camp
export scoped(values) int[] tail(int[] values, thrown int)
{
    return values[1..];
}

export int main()
{
    int[] a = { 2, 4, 6 };
    int[] b = tail(a, catch int error);
    return error == 0 ? b[0] + (int)b.length : 0;
}
```

This returns `6`. The call passes the elements pointer, length `3`, the address of `error` and finally the address for the returned length. `tail` returns the pointer to the element `4` and writes length `2`. For an optional array result, a further address for the presence flag would follow the length address.

A synchronous `thrown` slot receives an error destination even when it is forwarded implicitly. Capture the error and all result components before forwarding a successful result. [Prepared calls][prepared-result-declarations] use an ordinary mutable view parameter and a scalar length result. Temporary storage for an omitted buffer adds no native overload.

A result can be absent without the call having failed. The following function has three outcomes.

```camp
export scoped(values) int[]? choose(int[] values, int pick, thrown int)
{
    if (pick < 0) throw 9;
    if (pick == 0) return default;
    return values;
}

export int main()
{
    int[] values = { 7 };
    int[]? part = choose(values, 1, catch int fault);
    if (fault != 0 || !part.specified) return 1;
    int[]? absent = choose(values, 0, catch fault);
    if (fault != 0 || absent.specified) return 2;
    int[]? failed = choose(values, -1, catch fault);
    return fault == 9 ? 0 : 3;
}
```

This returns `0`. The first three arguments carry the input pointer, length and `pick`. The next three are addresses, in the order `error`, `result_length`, `result_specified`. The elements pointer occupies the native return position.

| `pick` | Error | Presence | Usable result |
|---|---|---|---|
| `1` | `0` | True | The view of one integer |
| `0` | `0` | False | An absent optional |
| `-1` | `9` | No usable flag | None |

Check the error before testing presence, then check presence before using the view. Even a caller that ignores the entire result must supply both output addresses at this boundary. The callee sees the same signature on all three paths.

An [erased whole result](#generic-calling-conventions) uses one final destination for the complete object and a native `void` return. Keep this distinct from an expanded result with several separate outputs.

<a id="native-component-names"></a>

### 3.10.4 Component names

The primary component takes the binding’s effective native name. Append `_length` for the array count, `_context` for a callable’s context and `_specified` for an optional’s presence flag, in [component order](#native-argument-order). The same rule applies to expanded storage. For example, the field `@symbol("payload") int[]? items;` needs `payload`, `payload_length` and `payload_specified` in its containing type. Camp code still uses `items`.

An implicit receiver uses `this`, a closure uses `context` and an unnamed [callable parameter][parameter-declarations] takes `arg` followed by its zero-based position, counting any context. An unnamed capability derives its name from its operand, as in `sizeof_T`. The [capability name][capability-arguments] can select a named argument. An extra component of an argument cannot.

**INVALID EXAMPLE:** `items_length` is already needed for the count of `items`.

```camp
int total(int[] items, int items_length) => items_length;
```

Changing the second parameter and its use to `count` resolves the collision. Camp never renames a generated component to avoid a source conflict. Reserve only names actually needed. The name `result` is reserved for a generated whole-result destination. It is available as an ordinary parameter when the result travels in the return position.

<a id="callable-interface-representation"></a>

## 3.11 Callable and interface representation

<a id="native-callable-components"></a>

### 3.11.1 Call pointers and contexts

A `fn` value is a function pointer. A delegate, `once` value, async callable or iterator supplies both a call pointer and a context. Passing the value places the call pointer first. Invoking its target places the **context** first.

```camp
export int apply(delegate int(int) f, int n) => f(n);

export int main()
{
    int extra = 2;
    return apply((int n) => n + extra, 4);
}
```

This returns `6`. `apply` receives a target, the context holding `extra` and the integer `4`. The target receives the context and `4`. Its own signature determines how to expand its arguments and result.

A compatible [nominal ascription][callable-compatibility-ascription] keeps the named function’s actual signature. Where only the checked carrier spelling differs, initialization, assignment, passing or return can convert the pointer to the nominal callable representation without a new adapter. The [limits on native casts](#implementation-defined-abi-behavior) still apply.

A function returning a `fn` returns a single pointer even if the pointed-to signature resembles a delegate’s target. An [iterator factory][iterator-factories] returning an iterator value returns the advance pointer and receives a final `void** result_context`. If the factory is itself a delegate, its incoming context stays first. Subsequent advances return a Boolean and take the new context first, then the current-value destinations and any error destination. A directly yielded view needs two destinations. An erased element needs one destination for the whole element. For a [throwing iterator][errors-during-iteration], check the error before interpreting a false result as exhaustion. Returning concrete generator state uses that state’s representation instead.

<a id="native-async-completion"></a>

### 3.11.2 Asynchronous calls and completions

An [async operation][completion-callbacks] returns native `void`. After the receiver or context, argument components and supplied slots, pass the completion’s call pointer and context. Invoke the completion with its own context first, the components of any success value and any error **by value**. There is no synchronous error destination in the call to the operation.

```camp
@noawait
export async int firstAsync(int[] items, thrown int)
{
    if (items.length == 0) throw 9;
    return items[0];
}

int observed;

export int main()
{
    int[] values = { 6, 7 };
    firstAsync(values, (int value, thrown int error) => {
        observed = error == 0 ? value : -1;
    });
    return observed;
}
```

This returns `6`. The two native calls use different signatures.

| Call | Arguments in order | Native return |
|---|---|---|
| `firstAsync` | Elements pointer, count `2`, completion pointer, completion context | `void` |
| Completion | Its context, success value `6`, error value `0` | `void` |

The error slot belongs to the completion even here, where the operation finishes immediately. An awaited call supplies the same pair on the caller’s behalf. The caller’s [resumption machinery][async-method-lowering] remains private. The [published Camp declaration][preservation-defaults-attributes] still returns `int` and declares `thrown int`.

<a id="native-interface-receivers"></a>

### 3.11.3 Interface and witness receivers

For an interface `I`, a Camp `I*` points to an instance’s table-pointer slot. If the native type `I` represents the table, that address has the physical indirection of `I**`. A [witness][typed-witnesses] for a concrete type instead accepts the address of that type’s object.

```camp
interface Readable { int read(); }

struct Meter : Readable
{
    int value;
    int read(): Readable => this.value;
}

int viaWitness<T>(T* p, vtableof(T: Readable)) => p.read();

export int main()
{
    Meter m = default;
    m.value = 7;
    Readable* view = &m;
    return view.read() + viaWitness<Meter>(&m);
}
```

This returns `14`. `view.read()` uses the interface slot address. Its entry recovers the struct receiver. `viaWitness` passes the address of `m` directly to the witness entry. Both calls reach the same method. The [separately compiled example][published-interface-dispatch] uses the same two calls through a shared library.

One native table layout serves an interface ABI shape. Ordinary method receivers and pointer-valued constructor results use erased pointers in the shared C declaration. The receiver’s meaning still depends on the table. Pair an instance table with its interface slot and a witness table with the concrete pointer. There is no runtime tag to repair a wrong pairing.

A constructor slot has no receiver. A witness constructor returns a concrete pointer. An interface constructor that promises an interface view must produce the required carrier. A witness destructor takes the concrete pointer. An instance-table destructor may need a receiver adjustment before calling [`destroy`](#native-lifecycle-boundaries). Taking an ordinary slot by itself gives an unbound `fn`. The caller supplies the appropriate receiver explicitly. A [bound reference][dynamic-dispatch] keeps the selected entry and receiver together.

<a id="native-table-layout"></a>

### 3.11.4 Table layout and forwarding

A derived table holds the whole [table of each direct base][interface-tables] in declaration order, then the interface’s own slots. An inherited slot is not repeated among those. In a diamond each base’s table keeps its own copy of the shared ancestor’s slots, and all copies hold the same implementation. A witness for any base can therefore be taken directly from the table. C code that fills such a table fills every copy. Preserve the original declaring receiver of each inherited slot.

A class can store an interface slot in the object or provide it through an accessor. An inherited implementation uses the base that owns the slot. A [shadow class][shadow-inheritance-dispatch] can keep it in a separate attachment. A scoped struct view carries a pointer back to the struct. Copying the struct’s fields into a new receiver would change where an update takes effect.

Converting an interface view to a base evaluates the view once. Preserve null. A base reached through first bases alone uses the same pointer. Any other base comes from the [accessor][interface-inheritance] that the derived interface declares, which is an ordinary slot in the table. The tables store no offsets, so C code can implement an interface from its slots. The new view still refers to the original instance. A witness conversion selects the base subtable directly and calls no accessor.

Preserve slot count, conventions, declared errors, allocator arguments and every expanded component. A virtual implementation still follows [class dispatch][virtual-call-abi]. A generic struct adapter binds both the implementer’s and method’s parameters. Rewrite the capability operands and carrier arguments with those substitutions. A matching class implementation can use a direct entry.

An adapter must perform any required receiver adjustment or result transfer. For example, after substitution of a [generic interface’s owner argument][constructed-generic-interfaces], the implementation may return an integer directly while the slot still requires caller storage. The adapter writes the integer to that destination. A function-pointer cast alone cannot perform the write. This adaptation does not permit a plain integer implementation of a slot explicitly declared with a `void<int>` result. Externally required tables and adapters keep stable symbols and slot order even if the producer has no local call to them. Changing file order or filtering metadata cannot change that order.

<a id="native-virtual-forwarding"></a>

### 3.11.5 Forwarding through a virtual slot

The same forwarding rule applies to [virtual class slots][class-dispatch-tables]. The receiver for an inherited slot uses the class that introduced it. The table selects the implementation for the actual object.

```camp
virtual class Base
{
    virtual scoped(values) int[] pick(int[] values) => values;
}
sealed class Derived : Base
{
    override scoped(values) int[] pick(int[] values) => values[1..];
}
export int main()
{
    int[] values = { 2, 4, 6 };
    Derived* item = new Derived() finally delete;
    Base* p = item;
    int[] result = p.pick(values);
    return result[0] + (int)result.length;
}
```

This returns `6`. The call through `Base` carries the base receiver, the pointer to `2`, the count `3` and the address for the result count. The override returns a pointer to `4` and writes `2` to that address. Selecting the override must preserve the input count as well as the result destination. An interface entry for a virtual method must still reach the correct override.

For a [prepared call][prepared-calls-through-callable-values] through a table, capture the receiver, table and required evidence once. If preparing the result takes a sizing call and a writing call, both use the same selected slot.

<a id="native-dispatch-names"></a>

### 3.11.6 Dispatch and witness symbols

Start with the resolved type and interface. For example, [`Meter` implementing `Reader`][class-implementations] needs the following distinct names with default naming at the root.

| Name | Role |
|---|---|
| `Reader` | The native table type shared by the interface and its witnesses. `read` names a slot inside this type. |
| `Meter_read` | The implementing method. Its own visibility still applies. |
| `_vt_Reader` | A field in a `Meter` object pointing to the instance table. |
| `Meter_getReader` | The accessor that returns the address of the object’s slot. |
| `Meter_Reader` | The pointer to the table for `vtableof(Meter: Reader)`. Its ordinary method entries take a `Meter*` receiver. |
| `Meter_Reader_view` | The pointer to the table for an interface view of a struct. Its entries recover the struct from the view. |

Form the witness name from the effective implementing type and interface symbols joined by an underscore. The field and the Camp accessor instead use the interface’s declared name after `_vt_` and `get`. The accessor follows the ordinary method naming rule. With `@symbol("Gauge")` on `Meter` the accessor becomes `Gauge_getReader`, the witness becomes `Gauge_Reader` and the view’s table pointer becomes `Gauge_Reader_view`. The field stays `_vt_Reader`.

**INVALID:** Adding a free function `int Meter_getReader() => 0;` to the example claims the symbol of the generated accessor. Removing the function leaves the accessor available.

For a [struct implementation][struct-implementations] the witness still has its own name. The view’s `_vt` and `ctx` belong to a temporary carrier. A [foreign class](#foreign-lifecycle) gets an implied accessor without requiring Camp to define a field or table for it.

The witness pointer and the storage holding its entries have separate identities. An instance call can use the same table when every entry accepts the same receiver representation. Otherwise the implementation needs separate entries for the view. For example, a native layout can place the witness table in `Meter_Reader__storage` and point `Meter_Reader` at it. The backing name is private.

A slot needing a receiver adjustment, a default body or a different result representation can require an additional function. In the [`Plain` and `Sink` example][required-defaulted-optional-members], calling `write` through the view needs an adapter to recover the struct from the temporary. The witness can call `Plain_write` directly. For `twice`, the witness uses `Plain_Sink_twice_witness_default` to call the default with a view of the struct.

Apply the [collision checks](#symbol-lookup-collisions) to the table variables, backing objects and required adapters. Preserve every symbol another module needs. A private backing object does not need a separate export merely because the pointer to it crosses the boundary. [Class dispatch][class-dispatch-tables] has its own table and private implementation names.

See [direct access to generated dispatch names][dispatch-lookup] for the open questions about reservation, lookup and mutation in Camp source and the current behavior of Fresh.

<a id="generic-calling-conventions"></a>

## 3.12 Generic calling conventions

A generic declaration uses one native implementation for its supported constructions. The [representation][void-integer-representations] chosen by the definition determines the slots. Substituting a concrete type does not give callers a newly specialized calling convention.

Let `T` be a type parameter, `V` the supplied type and `C` the declared integer representation when there is one.

| Source contract | Native contract |
|---|---|
| Pointer to void-represented `T` | Opaque pointer with the required access |
| View of void-represented `T` | Opaque elements pointer and natural-width element count |
| `in T` or `out T` with void representation | Read-only or writable pointer to a complete value |
| Void-represented `T` or `void<V>` as result | Native `void` and one final writable `void*` for caller storage |
| `T: C` or `C<V>` as a value | The declared integer `C`, including its signedness and width |
| Pointer to `C<V>` or view of `C<V>` | Pointer to `C`, followed by a count for the view |

An eligible pointer carried in a natural integer converts to the integer representation on each store and back on each load. Preserve all components of a whole object in erased storage. For instance, if `T` stands for a view, returning `T` writes one complete view to the caller’s storage. Returning `T[]` instead returns a pointer and writes a separate count.

```camp
export T keep<T>(in T value, sizeof(T)) => value;

export int main()
{
    int n = 7;
    return keep<int>(n);
}
```

This returns `7`. `keep` receives a read-only address, the size of `int` in bytes and a writable destination, in that order. It copies the value into the destination. The source call reads that object as an `int`. The internal result name is `result`. The [projected API][hidden-representation-details] uses `__result` when hiding a private annotation.

[Capability arguments][capability-arguments] retain their declared order. `sizeof` supplies a natural unsigned size, `typenameof` a name string and `vtableof` a pointer to the appropriate read-only witness table. The [Camp contract][generic-contracts-across-modules] identifies the operands even where the native carrier omits them.

A constructed callable newtype uses the definition’s erased function-pointer signature. Preserve the integer or pointer slots and every capability. When a validated binding requires a pointer conversion, convert the original symbol to that signature. Never use an apparent match between erased carriers to bypass type argument or witness checks.

<a id="generic-result-argument-order"></a>

### 3.12.1 Written outputs and generated result storage

Compare two functions that copy the same integer. The first returns `T` and declares both an allocation context and an error channel.

```camp
export T copy<T>(in T value, within void* allocator, thrown int, sizeof(T), typenameof(T))
{
    return value;
}

export int main()
{
    int n = 7;
    int answer = copy<int>(n, null, catch int fault);
    return fault == 0 ? answer : 0;
}
```

This returns `7`. Although the call reads as an integer expression, `copy` returns native `void`. Substituting `int` tells the caller what storage to supply. The definition still uses its erased contract.

| Position | Argument passed to `copy` |
|---|---|
| 1 | Read-only address of `n` |
| 2 | Null allocator |
| 3 | Writable address of `fault` |
| 4 | Size of `int` in bytes |
| 5 | Name of `int` as a string |
| 6 | Writable storage for the complete returned integer |

The second function declares an output and returns a Boolean.

```camp
export bool copy<T>(in T value, out T dest, sizeof(T))
{
    dest = value;
    return true;
}

export int main()
{
    int n = 7;
    int result;
    return copy<int>(n, out result) ? result : 0;
}
```

This also returns `7`. The native call takes the address of `n`, the address of `result` and the size, in that order. The Boolean occupies the return position. The written `out` stays ahead of the size, whereas the compiler-generated output in the first function follows every capability.

An erased return remains part of the [callable contract][callable-compatibility-ascription] even if a written output would produce identical native arguments. A caller cannot omit a written `out` or bind a generated destination by name.

<a id="native-lifecycle-boundaries"></a>

## 3.13 Native lifecycle boundaries

For an ordinary class, initialization and teardown work on existing storage. Complete creation and destruction also own allocation and release.

| Operation | Responsibility |
|---|---|
| `op_initnew` | Initialize the instance in the selected storage, including the required base initialization |
| `create` | Obtain storage for the complete object and initialize it |
| `op_delete` | Run destruction and cleanup without freeing the storage |
| `destroy` | Run the required destruction and release owned storage once |

`create` allocates as `new` does, and `destroy` releases as `delete` does. So a class needs `malloc` in scope at its declaration if other modules can create it, and `free` if they can delete it. A type that implements an interface constructor needs `malloc`, and one that implements an interface destructor needs `free`. Other classes need neither. A struct has `create` only if `malloc` is in scope at its declaration, and `destroy` only if `free` is in scope there.

Append an underscore and the operation name to the effective class symbol. For example, the default creation entry for `Box` is `Box_create`. The storage-only helpers are file-private for a file-private class and module-internal otherwise. The latter visibility allows a derived class in another file of the same module to initialize its base. These helpers and destructor bodies remain inside the module.

The same suffixes identify the corresponding operations on a struct. For example, constructing a `Box` in existing storage can call `Box_op_initnew`. The owning operation `Box_create` returns a pointer to allocated storage. Teardown alone and teardown with release likewise use distinct entries. With a visible `Box(int x)` constructor and `~Box()` destructor, `auto b = Box.create(7);` obtains an owned pointer. A call to `b.destroy()` destroys the object and releases the allocation.

Check the operations actually generated for the type, including [default construction][default-construction]. A static class has no instance lifecycle.

A local [`delete`][destruction-delete] uses the appropriate teardown and releases only owned storage. An external consumer uses the published `create` and `destroy` operations. Only the root publishes destruction for a hierarchy. Convert a derived receiver to the root for that call. The root entry dispatches to the correct destructor inside the provider and frees the complete object. There is no exported override entry or second release by the caller.

For example, consider this provider and a separate shared client with no allocator slot in the published signature.

```camp
export class Box
{
    int value;
    export Box(int n) { this.value = n; }
    export int read() => this.value;
    export ~Box() { }
}
```

The client sees a constructor, `read` and a destructor on an opaque `Box`. The provider alone knows where `value` resides.

```camp
export int main()
{
    Box* p = new Box(7);
    int value = p.read();
    delete p;
    return value;
}
```

This returns `7`. The client calls `Box_create` with `7` and receives a pointer to the complete object. It supplies that pointer to `Box_read` and then to `Box_destroy`. It needs neither the size of `Box` nor the address of its field. Calling `Box_op_delete` alone would leave the allocation unreleased. Freeing the pointer after `Box_destroy` would release it twice.

<a id="native-lifecycle-allocators"></a>

### 3.13.1 Allocator parameters

For an ordinary class without allocator retention, the two generated owning operations agree on allocator participation.

| Provider’s contract | Allocator slots |
|---|---|
| A constructor or destructor requires `within` | Both owning operations take an allocator. |
| Neither requires one and the effective policy is explicit | Both take an allocator when the provider can name `Allocator`. |
| Neither requires one and the effective policy is implicit | Neither takes an allocator. |

An implementation cannot invent an unnameable policy-only slot. An explicitly declared allocator type must be visible and serializable wherever that contract is exposed. Use the supplied allocator for the complete allocation and release. A consumer follows the published signature, even if its own allocation policy differs.

With a [retained allocator][retained-allocators], `op_initnew` saves the context before the constructor body runs. This also initializes the field when the storage was selected by the caller. Derived constructors forward the allocator to the root. Destruction takes no allocator argument. The owning path runs `op_delete` and releases the complete allocation through the saved context, including the default path for null. It must use the original allocation address, even if dispatch began through a base or an interface. Stack storage needs teardown alone. An interface or witness entry that calls `destroy` must not free again.

<a id="foreign-lifecycle"></a>

### 3.13.2 Foreign objects

An ordinary [external class][extern-classes] has no Camp instance fields or implicit ownership. Its declared external constructors and destructors specify the available creation and release operations. Preserve their declared allocator parameters. Like any other [constructor][constructors], an external constructor cannot declare a `thrown` slot. An absent destructor gives no deletion operation. A matching symbol alone grants no ownership or allocator retention.

An `extern` class that lists an interface implicitly declares a native accessor. The provider implements the interface behind that accessor. Camp does not look for implementations of the individual slots on the class.

```camp
export interface Reader { int read(); }
export extern class Native : Reader { }

export int readValue(Native* item)
{
    Reader* view = item;
    return view == null ? 0 : view.read();
}
```

Here the provider must supply `Native_getReader`. It takes the class pointer and returns the [interface slot address](#native-interface-receivers). A null `item` converts to a null view without calling the accessor. For a non-null object the caller obtains the view through the accessor and calls `read` through the table when the view is non-null.

The same rule applies to each base interface. A conversion straight from the class to a base interface uses that base’s accessor. Camp cannot insert fields into the foreign object or synthesize the provider’s tables, default entries or adapters.

A [shadow extension][shadow-module-layers] is the only supported way to derive across this boundary. Its attachment and the base object have separate [cleanup rules][shadow-destruction]. Releasing an attachment cannot release another module’s attachment or the host a second time. A [shadow interface view][shadow-inheritance-dispatch] addresses a slot in the attachment. Its entry recovers the attachment and the original object pointer before invoking the implementation.

<a id="reserved-intrinsic-identities"></a>

## 3.14 Reserved intrinsic identities

Two native identities have reserved meanings, `__intrinsic_atomic_exchange` and `__intrinsic_atomic_compare_exchange`. Camp recognizes them by the exact `@symbol` value. The source function name is independent.

Each requires a bodyless, receiverless, ordinary `extern` function with the default calling convention. It cannot be generic, async or an iterator. Resolve aliases before checking the signature. For a value type `V` of `nint`, `nuint` or `void*`, the result must be `V` and the first parameter must be a mutable `V*`. The remaining parameters are ordinary values of `V`. No special passing mode is allowed.

```camp
@symbol("__intrinsic_atomic_exchange")
extern nint exchange(nint* dest, nint value);
```

The declaration binds signed natural integer exchange. When the value itself is `void*`, the first parameter must be `void**`.

**INVALID EXAMPLE:** The destination points to a read-only integer.

```camp
@symbol("__intrinsic_atomic_exchange")
extern nint exchange(const nint* dest, nint value);
```

Removing `const` restores the writable destination. Wrong arity, mismatched operands, a different result or applying either identity to a non-function is also an error.

Ordinary [overload selection][overload-selectors] still applies. The Camp API and metadata keep the reserved identity. Native declarations, calls, function references and collision checks use the operation and value type together.

| Value type | Exchange | Compare-exchange |
|---|---|---|
| `nint` | `atomicExchangeNInt` | `atomicCompareExchangeNInt` |
| `nuint` | `atomicExchangeNUInt` | `atomicCompareExchangeNUInt` |
| `void*` | `atomicExchangePtr` | `atomicCompareExchangePtr` |

<a id="atomic-operations"></a>

## 3.15 Atomic operations

An exchange reads the old value and stores the replacement as one indivisible operation. A compare-exchange takes the destination, expected value and replacement, in that order. It stores the replacement only when the old value equals the expected value. Both operations return the **old value**, including on a failed comparison.

The following program uses the standard library on a target with [`HAS_ATOMIC`][target-atomic-support].

```camp
export int main()
{
    nint n = 3;
    nint old = atomicExchange(&n, 5);
    nint hit = atomicCompareExchange(&n, 5, 8);
    nint miss = atomicCompareExchange(&n, 5, 9);
    return old == 3 && hit == 5 && miss == 8 && n == 8 ? 42 : 0;
}
```

This returns `42`. The exchange replaces `3` with `5`. The first comparison sees `5` and stores `8`. The second sees `8` and leaves it there. A caller detects success by comparing the return value with the expected value.

The standard declarations require `HAS_ATOMIC`. A separate load followed by a store, even through a volatile pointer, does not satisfy the indivisibility requirement.

<a id="implementation-defined-abi-behavior"></a>

## 3.16 Implementation-defined ABI behavior

The following choices are **implementation-defined** for each supported target and variant. The implementation must document its native spellings and availability of primitive types, pointer domains and alignment, calling conventions, register and stack placement, linkage decoration and the conditions under which erased function pointers are compatible.

For an invalid target-owned flag assignment, unsupported primitive, invalid specifier, prohibited conversion or reserved name, identify the source use and the target or variant responsible for the restriction.

Those choices must preserve the specified component order, result mechanism, representation widths and [module contracts][compatibility-between-declarations-consumers]. A shared library’s calls to code absorbed from a static dependency must bind to its own copy. Another linked copy, possibly built with different settings, cannot intercept those calls by appearing first.

A direct function-pointer conversion at a dispatch boundary requires a validated target and compiler configuration. Check the source contract first. The native call must agree in argument count, expansion, address spaces, calling convention, hidden slots and return mechanism. A pointer cast alone cannot correct a variadic mismatch, a scalar of a different representation or an incompatible aggregate return.

An implementation supporting strict indirect-call checks must account for those checks explicitly. It must supply a compatible entry or adapter, or document the configuration as unsupported. It cannot silently turn off the checks or assume compatibility from the compiler family alone.

<!-- references -->

[argument-evaluation]: 3-01-functions-parameters-calls.md#argument-evaluation
[async-method-lowering]: 4-05-asynchronous-functions.md#async-method-lowering
[attribute-arguments]: 5-01-attributes-documentation-testing.md#attribute-arguments
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[capability-arguments]: 3-01-functions-parameters-calls.md#capability-arguments
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[character-set-variants]: 1-04-target-flags.md#character-set-variants
[class-dispatch-tables]: 3-05-structs-classes-inheritance.md#class-dispatch-tables
[class-implementations]: 3-08-interfaces-dynamic-dispatch.md#class-implementations
[compatibility-between-declarations-consumers]: 5-02-exported-apis-module-compatibility.md#compatibility-between-declarations-consumers
[completion-callbacks]: 4-05-asynchronous-functions.md#completion-callbacks
[configuration-dependent-apis]: 5-02-exported-apis-module-compatibility.md#configuration-dependent-apis
[constructed-generic-interfaces]: 3-08-interfaces-dynamic-dispatch.md#constructed-generic-interfaces
[constructors]: 3-06-construction-allocation-destruction.md#constructors
[converting-whole-storage]: 2-03-conversions-casts.md#converting-whole-storage
[default-construction]: 3-06-construction-allocation-destruction.md#default-construction
[destruction-delete]: 3-06-construction-allocation-destruction.md#destruction-delete
[dispatch-lookup]: 3-05-structs-classes-inheritance.md#dispatch-lookup
[dynamic-dispatch]: 3-08-interfaces-dynamic-dispatch.md#dynamic-dispatch
[erased-storage-void-v]: 4-01-generics-representations-capabilities.md#erased-storage-void-v
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[errors-during-iteration]: 4-04-iterators-generators.md#errors-during-iteration
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[exported-apis-module-compatibility]: 5-02-exported-apis-module-compatibility.md#exported-apis-module-compatibility
[extern-classes]: 3-05-structs-classes-inheritance.md#extern-classes
[fields-object-layout]: 3-05-structs-classes-inheritance.md#fields-object-layout
[fixed-arrays]: 2-04-arrays-fixed-storage-slices.md#fixed-arrays
[generated-declarations]: 5-02-exported-apis-module-compatibility.md#generated-declarations
[generator-symbols]: 4-04-iterators-generators.md#generator-symbols
[generic-contracts-across-modules]: 5-02-exported-apis-module-compatibility.md#generic-contracts-across-modules
[hidden-representation-details]: 5-02-exported-apis-module-compatibility.md#hidden-representation-details
[inline-constant-reservations]: 2-02-expressions-operators-inference.md#inline-constant-reservations
[interface-inheritance]: 3-08-interfaces-dynamic-dispatch.md#interface-inheritance
[interface-tables]: 3-08-interfaces-dynamic-dispatch.md#interface-tables
[iterator-factories]: 4-04-iterators-generators.md#iterator-factories
[metadata-identity-source-representation]: 5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation
[namespace-prefix-rules]: 1-02-names-namespaces-visibility.md#namespace-prefix-rules
[natural-integers]: 2-01-types-values-storage.md#natural-integers
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[passing-inputs]: 3-01-functions-parameters-calls.md#passing-inputs
[prepared-calls-through-callable-values]: 4-03-prepared-results-string-interpolation.md#prepared-calls-through-callable-values
[prepared-result-declarations]: 4-03-prepared-results-string-interpolation.md#prepared-result-declarations
[preservation-defaults-attributes]: 5-02-exported-apis-module-compatibility.md#preservation-defaults-attributes
[primitive-types]: 2-01-types-values-storage.md#primitive-types
[program-entry-termination]: 1-01-source-files-program-structure.md#program-entry-termination
[published-interface-dispatch]: 5-02-exported-apis-module-compatibility.md#published-interface-dispatch
[required-defaulted-optional-members]: 3-08-interfaces-dynamic-dispatch.md#required-defaulted-optional-members
[reserved-words]: 1-01-source-files-program-structure.md#reserved-words
[retained-allocators]: 3-06-construction-allocation-destruction.md#retained-allocators
[returned-values-output-parameters]: 3-04-lifetimes-escaping-values.md#returned-values-output-parameters
[selector-name-fragments]: 3-01-functions-parameters-calls.md#selector-name-fragments
[shadow-destruction]: 3-06-construction-allocation-destruction.md#shadow-destruction
[shadow-inheritance-dispatch]: 3-05-structs-classes-inheritance.md#shadow-inheritance-dispatch
[shadow-module-layers]: 3-05-structs-classes-inheritance.md#shadow-module-layers
[struct-implementations]: 3-08-interfaces-dynamic-dispatch.md#struct-implementations
[target-atomic-support]: 1-04-target-flags.md#target-atomic-support
[target-dependent-conversions]: 2-03-conversions-casts.md#target-dependent-conversions
[typed-witnesses]: 3-08-interfaces-dynamic-dispatch.md#typed-witnesses
[virtual-call-abi]: 3-05-structs-classes-inheritance.md#virtual-call-abi
[visibility-modifiers]: 1-02-names-namespaces-visibility.md#visibility-modifiers
[void-integer-representations]: 4-01-generics-representations-capabilities.md#void-integer-representations

<!-- /references -->
