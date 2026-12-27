<a id="names-namespaces-visibility"></a>

# 2. Names, namespaces and visibility

This section explains how Camp finds a declaration, how namespaces contribute to ABI names and which declarations a caller can use across file and module boundaries.

## Contents

- [2.1 Names and declaration identity](#names-declaration-identity)
- [2.2 Lexical scope](#lexical-scope)
- [2.3 Namespace declarations](#namespace-declarations)
- [2.4 The global namespace](#global-namespace)
- [2.5 Namespaces and ABI names](#namespace-abi-names)
  - [2.5.1 Forming a default name](#namespace-prefix-rules)
  - [2.5.2 When distinct source names collide](#namespace-abi-collisions)
  - [2.5.3 Choosing a namespace](#choosing-namespace-depth)
- [2.6 Imports and selected imports](#imports-selected-imports)
- [2.7 Namespace aliases](#namespace-aliases)
- [2.8 Qualified and unqualified lookup](#qualified-unqualified-lookup)
- [2.9 Name conflicts and ambiguity](#name-conflicts-ambiguity)
- [2.10 File, module and public visibility](#file-module-public-visibility)
  - [2.10.1 Choosing a modifier](#visibility-modifiers)
  - [2.10.2 Types and members](#member-visibility)
  - [2.10.3 Construction and destruction](#lifecycle-visibility)
  - [2.10.4 Interface implementations and tests](#visibility-special-declarations)
- [2.11 Exported declarations](#exported-declarations)
- [2.12 Visibility across module boundaries](#visibility-across-module-boundaries)

<a id="names-declaration-identity"></a>

## 2.1 Names and declaration identity

*Lookup* finds the declaration a name refers to. *Visibility* determines whether the caller can use that declaration. For example, writing a full namespace path can resolve an ambiguity, but it cannot grant access to a private declaration.

Two types called `Box` in different namespaces are distinct types, even if they have identical fields. Conversely, when an import lets you write `Box` for `Left::Box`, both names denote the same type.

The same distinction applies to static classes and interfaces. Camp resolves a base interface in the namespace of the type that declares the relationship. A caller’s imports cannot change which interface the type implements.

A declaration must be unique under the naming rules of its scope. Mutually exclusive [configuration requirements][declaration-requirements] do not permit duplicate declarations. To choose between two implementations, give them distinct names and expose one function that selects between them.

<a id="lexical-scope"></a>

## 2.2 Lexical scope

The *scope* of a local variable is the part of the source where its name is available. It begins at the declaration, including when an [`out` argument declares the variable][output-variable-declarations]. An earlier use cannot refer to that local. If no other declaration supplies the name, the use is an error.

```camp
export int main()
{
    {
        int n = 2;
    }
    int n = 5;
    return n;
}
```

The program returns `5`. The first `n` goes out of scope at the closing brace. The second `n` has no effect on the earlier block.

A variable declared in a `for` initializer is visible in the condition, increment and body. Its scope ends with the loop. Two successive loops can each declare a counter with the same name.

A name can be in scope before the variable has a value. Reading it also requires [definite assignment][definite-assignment].

<a id="namespace-declarations"></a>

## 2.3 Namespace declarations

A `namespace` statement in the [file prelude][source-files-file-prelude] sets the default namespace for the file. A namespace block sets the namespace for the declarations inside it. The block’s path replaces the file default. The namespace that applies to a declaration is its *effective namespace*.

```camp
namespace App;

namespace Tools::Math
{
    int twice(int n) => n * 2;
}

int answer() => Tools::Math::twice(3);

namespace global
{
    export int main() => App::answer();
}
```

The program returns `6`. The block defines `Tools::Math::twice`. After the block, the file default applies again, so the next function is `App::answer`. The last block places `main` in the global namespace.

Write a multi-part path with `::`. Nesting namespace blocks is an error. Keep `using` declarations, namespace statements and file metadata outside the blocks.

A namespace declaration does not export anything.

**INVALID:** `export as` cannot introduce a file namespace. Use `namespace`.

<a id="global-namespace"></a>

## 2.4 The global namespace

A declaration at file scope belongs to the global namespace if it has neither an enclosing namespace block nor a file default. Use `namespace global` to select the root explicitly. Use `global::` to look up a name there.

```camp
int value() => 8;

namespace App
{
    int value() => 3;
    export int main() => global::value() - value();
}
```

The program returns `5`. The first call selects the function at the root. The unqualified call selects `App::value`.

<a id="namespace-abi-names"></a>

## 2.5 Namespaces and ABI names

A namespace has two effects. It gives a declaration a path for [source lookup](#qualified-unqualified-lookup), and it supplies a prefix for the declaration’s default native symbol. The native symbol is the name used at the application binary interface (ABI). Moving a declaration to another namespace can therefore break native callers even when the declaration itself is unchanged.

<a id="namespace-prefix-rules"></a>

### 2.5.1 Forming a default name

The global namespace supplies no prefix. A single namespace such as `Left` supplies its own spelling. For a multi-part path, join the components in order. Insert an underscore between each pair of namespace components **unless the preceding component ends in a lowercase letter and the next begins with an uppercase letter**. In that case, join them directly.

For example, these are the default symbols for a function named `action`. The row gives the outer namespace and the column gives the inner namespace.

| Outer namespace | `def` | `Def` | `DEF` |
|---|---|---|---|
| `abc` | `abc_def_action` | `abcDef_action` | `abcDEF_action` |
| `Abc` | `Abc_def_action` | `AbcDef_action` | `AbcDEF_action` |
| `ABC` | `ABC_def_action` | `ABC_Def_action` | `ABC_DEF_action` |

Apply the test independently at every boundary. In `ABC::Def::Item`, the first pair needs an underscore and the second joins directly. The prefix is `ABC_DefItem`.

Once the prefix is complete, the declaration determines how its name joins the prefix. For example, `Left::Inner::Box` gives `LeftInnerBox` and `Left::Inner::calculate` gives `LeftInner_calculate`. Each row shows a separate example.

| Declaration | Camp name | Default ABI name |
|---|---|---|
| Type at the root | `global::Box` | `Box` |
| Type starting with an uppercase ASCII letter | `Left::Box` | `LeftBox` |
| Type starting with any other character | `Left::box` | `Left_box` |
| Top-level function, even with an uppercase initial | `Left::Open` | `Left_Open` |
| Global variable | `Left::limit` | `Left_limit` |
| [Inline constant][inline-constants] | `Left::LIMIT` | `Left_LIMIT` |
| Method of `Left::Box` | `read` | `LeftBox_read` |

For a type, check the first character of the emitted type name before adding the prefix. Functions, global variables and inline constants always take an underscore after a nonempty prefix. The same rules apply to `extern` declarations. To bind a namespaced declaration to an unprefixed foreign name, give it an explicit symbol. An import or namespace alias has no effect on the result. For an [export projection][export-projections], the default uses the namespace and name of the projection, including any rename.

A method or static field uses its owner’s effective native name followed by an underscore and the member’s own symbol. A [static class][static-classes] supplies the same prefix even though it emits no type of its own. For an extension declared outside the type, the declaring namespace contributes the prefix and the receiver or static owner supplies the type part. An instance field belongs to the layout of its type and has no separate linker symbol.

An [explicit symbol][explicit-symbol-names] replaces the complete default name. For example, if `Left::Box` has `@symbol("Crate")`, the default symbol for its `read` method becomes `Crate_read`. A method with its own override uses that spelling in full. Generated helpers also derive their names from the effective symbol of their owner.

<a id="namespace-abi-collisions"></a>

### 2.5.2 When distinct source names collide

**INVALID EXAMPLE:** Two distinct types claim the same ABI name, `LeftBox`.

```camp
namespace Left { public struct Box { int width; } }
public struct LeftBox { int height; }

export int main() => 0;
```

The Camp types are distinct. `Left::Box` names the first type and `global::LeftBox` names the second. If the second declaration were absent, `LeftBox` would be an unknown name. Camp does not introduce a source alias for a generated ABI name.

Placing `@symbol("RootBox")` immediately before the second declaration resolves the collision. Its Camp name remains `global::LeftBox`. Changing a `using` declaration or qualifying a use cannot resolve a collision between declarations.

The same applies to a multi-part path. `Left::Inner::Box` and `LeftInner::Box` are distinct source names that both claim `LeftInnerBox` by default.

A [native symbol collision][symbol-lookup-collisions] is an error. Camp compares the module’s own names and the public names it imports after applying overrides and before any platform-specific linker decoration. [Generated names][generated-name-reservations] count too. For example, a class implementing `Reader` can claim a native name for its interface accessor even though the class body never mentions `getReader`. Even mutually exclusive configuration requirements cannot let two declarations claim the same symbol.

Methods and static fields share this space with top-level declarations. Instance field names are compared within their own type. A field `value` in a global struct `Box` can coexist with a global function `Box_value`. A method `value` on that struct would claim the function’s name.

<a id="choosing-namespace-depth"></a>

### 2.5.3 Choosing a namespace

**Rationale (non-normative).** Camp uses the familiar C-family term *namespace* for a construct that also serves the role of a C library’s symbol prefix. A single short namespace usually gives a library a recognizable prefix and helps avoid collisions with other libraries. An executable often needs none.

Prefer a shallow path. Reserve additional components for cases such as extending or adapting an existing named API. Each component becomes part of the default ABI name, and joining components can make different source paths produce the same symbol. Use [a path with `::`](#namespace-declarations) for this, as in `Tools::Math`.

<a id="imports-selected-imports"></a>

## 2.6 Imports and selected imports

A `using` declaration lets one file refer to names from another namespace. It affects lookup only in that file. It neither moves declarations into the importing namespace nor grants access to a declaration the file cannot otherwise use.

| Form | What the file gains |
|---|---|
| `using Numbers;` | Unqualified access to the visible names in `Numbers` |
| `using Numbers { twice, half };` | Unqualified access to `twice` and `half` from `Numbers` |
| `using Numbers as N;` | The qualifier `N::` for names in `Numbers` |

A selected import limits what that import contributes to unqualified lookup. A visible name omitted from the list can still be used with its full namespace path.

When the standard library is enabled, Camp implicitly imports `Std`. Any explicit import of `Std` in the file replaces that implicit import, including a selected import or an alias. Importing a child such as `Std::Math` leaves the implicit import of `Std` in place.

<a id="namespace-aliases"></a>

## 2.7 Namespace aliases

An alias gives a namespace a shorter qualifier in the current file. It does not introduce the namespace’s members as bare names.

```camp
using Numbers { twice };
using Geometry::Metrics as M;

namespace Numbers
{
    public int twice(int n) => n * 2;
}

namespace Geometry::Metrics
{
    public int width() => 4;
}

export int main() => twice(M::width());
```

The program returns `8`. The selected import makes `twice` available by itself. The alias lets `M::width` stand for `Geometry::Metrics::width`. The full path still works. Neither `width` nor the shorter qualifier `Metrics::` comes from this alias.

<a id="qualified-unqualified-lookup"></a>

## 2.8 Qualified and unqualified lookup

For an unqualified name, Camp searches from the nearest enclosing scope outward. It considers local declarations and parameters, the enclosing type’s members, the effective namespace and then imports. Type parameters are in scope within their generic declaration. A nearer declaration takes precedence unless a more specific rule applies.

Instance fields and methods require a receiver such as `this`. A bare name does not implicitly select an instance member. See [Member lookup][member-lookup].

A namespace-qualified name such as `Tools::Math::twice` searches the named namespace directly. **No `using` declaration is required.** Use the Camp namespace path even when an explicit [ABI name](#namespace-abi-names) is present.

The same lookup rules apply in types, expressions, casts, aliases, intrinsic arguments, metadata references and [export projections][export-projections]. For example, in `Util::Choice.Second`, `Choice` names an enum in `Util` and `Second` is a member of that enum. The distinction between namespace qualification and member access also applies to static members of external types.

If a bare name fails but its full path works, check the file’s imports. If the declaration is inaccessible, neither qualification nor a new import can make it accessible.

<a id="name-conflicts-ambiguity"></a>

## 2.9 Name conflicts and ambiguity

A local can hide a global or a member. It cannot reuse the name of a visible local or parameter, even in a nested block. A lambda parameter can reuse an enclosing local or parameter name, but a local in the lambda body still cannot reuse a visible local or parameter name.

The [ABI name of an inline constant][inline-constant-reservations] is reserved even in a nested scope. The same reservation applies to the ABI names of enum members.

When two imports supply distinct types with the same name, the order of the imports cannot decide which type was intended.

**INVALID EXAMPLE:** Both imports supply `Box`, so the unqualified type name is ambiguous.

```camp
using Left;
using Right;

namespace Left { public struct Box { int width; } }
namespace Right { public struct Box { int height; } }

export int main()
{
    Box item = default;
    return 0;
}
```

The declaration of `item` is ambiguous. Writing `Left::Box item = default;` selects the type with the `width` field. A type named `Box` in the effective namespace would also take precedence over both imports.

A call that could name either a function or a type constructor is also ambiguous. Qualify the intended declaration when the alternatives belong to different namespaces.

An invalid [identifier][tokens-identifiers-keywords], a duplicate declaration or a reference to an inaccessible declaration is an error.

<a id="file-module-public-visibility"></a>

## 2.10 File, module and public visibility

Visibility determines which code may use a declaration. The boundary can be a file, a [module][modules-compilation-boundaries], a group of modules linked into one executable or library, or the external API of a shared library.

<a id="visibility-modifiers"></a>

### 2.10.1 Choosing a modifier

Write at most one of `internal`, `public` and `export` on a declaration that accepts a visibility modifier. Combining or repeating modifiers is an error. For a file-private declaration, omit the modifier. There is no `private` modifier. Local variables take no visibility modifier. Their names follow [lexical scope](#lexical-scope).

The table shows where an ordinary top-level declaration is accessible by its own name. It assumes the required module references and configuration are in place. A separate [export projection](#exported-declarations) can publish a `public` declaration to shared consumers.

| Modifier | Declaring file | Other file in the module | Consumer through a static reference | Consumer through a shared reference |
|---|---|---|---|---|
| None | Yes | No | No | No |
| `internal` | Yes | Yes | No | No |
| `public` | Yes | Yes | Yes | No |
| `export` | Yes | Yes | Yes | Yes |

These boundaries apply to ordinary functions, types, aliases, global variables and inline constants. `extern` says who supplies the implementation. It grants no additional visibility.

Two files in the same namespace cannot use each other’s file-private declarations. Conversely, two files in different namespaces can share an `internal` declaration when they belong to the same module.

File privacy restricts access. It does not give each file its own namespace. Within a module, two files cannot each define the same file-private function with the same signature in the same namespace.

**History (non-normative).** Older Camp source used `public` for access within a module. The current spelling for that boundary is `internal`.

<a id="member-visibility"></a>

### 2.10.2 Types and members

Check the type and the member separately. A visible type does not make all its methods visible. A modifier on a member does not make its enclosing type visible.

```camp
export struct Point
{
    int x;
    export int read() => this.x;
    public int twice() => 2 * this.x;
    internal int triple() => 3 * this.x;
}

export int main()
{
    Point p = { 4 };
    return p.read() + p.twice() + p.triple();
}
```

The program returns `24`. The caller is in the defining module, so it can call all three methods. A static consumer can call `read` and `twice`. A shared-library consumer can call only `read`. Both consumers can access `x` because the exported struct exposes its layout.

| Declaration | Visibility rule |
|---|---|
| Ordinary method or static field | Has its own visibility. An unmodified declaration is file-private. This also applies to [static][methods-declared-outside-type] and [instance extension methods][extension-methods]. |
| [Property][property-access] | Check the getter for a read and the setter for a write. A visible getter does not grant access to the setter. |
| Instance field of a struct or class | A visibility modifier is an error. Access follows the visible [layout][fields-object-layout]. |
| Enum value | Takes no separate visibility modifier. Access follows the enum. |
| [Static class][static-classes] | The container takes no visibility modifier. Declare visibility on each static member. |
| [Override or sealed implementation][overrides] | Inherits the visibility of the overridden slot, including for a destructor. A visibility modifier on the implementation is an error. |

A class definition exposes its ordinary instance fields wherever that definition is visible, including in another file of the same module and through inheritance from a visible base. A class imported from another module is opaque. Even a static consumer cannot name its hidden fields, take its size or allocate it with `stackalloc`. It can use the methods and static members that the API exposes. The [published class declaration][published-class-methods] hides virtual and abstract modifiers and omits overrides.

A class cannot have greater declared visibility than its base, and an interface cannot have greater declared visibility than any of its base interfaces. In increasing order the levels are file-private, `internal`, `public` and `export`. For example, an `internal` base cannot have a `public` derived class. An export projection of a class need not expose its base to shared consumers. Across modules only [shadow classes][shadow-classes] can extend an imported class. An imported abstract class cannot be extended at all. A shadow class whose nearest non-shadow base belongs to its own module must be file-private or `internal`.

<a id="lifecycle-visibility"></a>

### 2.10.3 Construction and destruction

A struct’s declared constructor and destructor must each match the visibility of the struct. For a `public` struct both declarations, when present, require `public`. For a file-private struct both omit the modifier.

A class can restrict construction and destruction independently. A visible class with a file-private constructor can provide a factory in the declaring file. A caller that can construct an object may still lack access to its destructor. Such a class can provide a visible method that releases the object where the destructor is accessible. The [override rule](#member-visibility) applies to overriding destructors.

Across modules a consumer creates and deletes objects through the published [lifecycle operations][native-lifecycle-boundaries] `create` and `destroy`. An abstract class exposes no creation operation. Only the root class publishes the destruction entry point for a hierarchy. The helpers that initialize and tear down the layout are file-private for a file-private class and `internal` otherwise.

<a id="visibility-special-declarations"></a>

### 2.10.4 Interface implementations and tests

A caller with an interface pointer can call an unmodified slot on a visible interface. The [implementing method][explicit-implementation-ascription] can remain file-private. Publishing a struct’s interface conformance does not grant callers permission to call that method by name.

[Test functions][test-functions] marked `@test` or `@factorytest` must be top-level functions without a visibility modifier. `@testonly` is allowed only on file-private or `internal` top-level declarations. Production code cannot depend on a test-only declaration even when the declaration is in scope.

<a id="exported-declarations"></a>

## 2.11 Exported declarations

Direct `export` publishes the declaration itself. For example, exporting a class publishes its external identity and the members it exports. Its `public` methods remain available to static consumers without becoming part of that external API. An executable’s [entry point][program-entry-termination] can be either `public` or `export`.

An [export projection][export-projections] publishes an existing `public` declaration, possibly under another name. A projection cannot select a file-private, `internal` or already exported declaration. A type projection can select eligible `public` methods and static members. The instance fields of a projected struct always accompany its layout. The original names and visibility continue to apply inside the module.

A static client can hold a value returned by a `public` function and pass it back even if its type is file-private or `internal` to the provider. The client cannot name the hidden type or access its members. An exported signature must make its ordinary referenced types available in the same external API, directly or through projections. A configuration requirement cannot waive that rule. A type used only as an annotation on erased storage or an integer carrier need not be published. See [Visibility of referenced types][visibility-referenced-types].

<a id="visibility-across-module-boundaries"></a>

## 2.12 Visibility across module boundaries

Project and package references are static by default. A static reference passes on the public and exported declarations of its own static dependencies. Omitting the current module’s implicit standard library reference leaves explicit and indirect references intact. Their declarations still participate in ordinary name collision checks.

A shared reference exposes only the shared library’s external API, whether the consumer is an executable, a static library or a shared library. The library’s static dependencies stay inside that boundary. Even an `export` declaration in one of those dependencies does not automatically become an export of the shared library.

Suppose `Drawing` statically references `Math`. A public function in `Math` is available to `Drawing`. Whether `App` can call that function through `Drawing` depends on how it references `Drawing`.

| How `App` references `Drawing` | Can `App` call the public function in `Math` through that reference? |
|---|---|
| Static | Yes. The static dependency passes through to `App`. |
| Shared | No. `App` sees only the API that `Drawing` publishes. |

A `using` declaration can shorten a name that is already available through a reference. It cannot provide a missing dependency or turn a shared reference into a static one.

<!-- references -->

[declaration-requirements]: 1-03-configuration-availability.md#declaration-requirements
[definite-assignment]: 2-05-statements-control-flow.md#definite-assignment
[explicit-implementation-ascription]: 3-08-interfaces-dynamic-dispatch.md#explicit-implementation-ascription
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[export-projections]: 5-02-exported-apis-module-compatibility.md#export-projections
[extension-methods]: 3-02-members-methods-properties.md#extension-methods
[fields-object-layout]: 3-05-structs-classes-inheritance.md#fields-object-layout
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[inline-constant-reservations]: 2-02-expressions-operators-inference.md#inline-constant-reservations
[inline-constants]: 2-02-expressions-operators-inference.md#inline-constants
[member-lookup]: 3-02-members-methods-properties.md#member-lookup
[methods-declared-outside-type]: 3-02-members-methods-properties.md#methods-declared-outside-type
[modules-compilation-boundaries]: 1-01-source-files-program-structure.md#modules-compilation-boundaries
[native-lifecycle-boundaries]: 5-03-native-interoperability.md#native-lifecycle-boundaries
[output-variable-declarations]: 3-01-functions-parameters-calls.md#output-variable-declarations
[overrides]: 3-05-structs-classes-inheritance.md#overrides
[program-entry-termination]: 1-01-source-files-program-structure.md#program-entry-termination
[property-access]: 3-02-members-methods-properties.md#property-access
[published-class-methods]: 3-05-structs-classes-inheritance.md#published-class-methods
[shadow-classes]: 3-05-structs-classes-inheritance.md#shadow-classes
[source-files-file-prelude]: 1-01-source-files-program-structure.md#source-files-file-prelude
[static-classes]: 3-02-members-methods-properties.md#static-classes
[symbol-lookup-collisions]: 5-03-native-interoperability.md#symbol-lookup-collisions
[test-functions]: 5-01-attributes-documentation-testing.md#test-functions
[tokens-identifiers-keywords]: 1-01-source-files-program-structure.md#tokens-identifiers-keywords
[visibility-referenced-types]: 5-02-exported-apis-module-compatibility.md#visibility-referenced-types

<!-- /references -->
