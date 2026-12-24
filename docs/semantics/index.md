## Part I — Program structure and configuration

<a id="source-files-program-structure"></a>

### [1. Source files and program structure](1-01-source-files-program-structure.md)

This section describes how Camp reads source text, how files contribute declarations to a module and how an executable selects its entry point. It also gives the minimum nesting depths and chain lengths a compiler must support and explains how to read a diagnostic.

- <a id="source-text-encoding"></a>[1.1 Source text and encoding](1-01-source-files-program-structure.md#source-text-encoding)
- <a id="tokens-identifiers-keywords"></a>[1.2 Tokens, identifiers and keywords](1-01-source-files-program-structure.md#tokens-identifiers-keywords)
- <a id="whitespace-comments"></a>[1.3 Whitespace and comments](1-01-source-files-program-structure.md#whitespace-comments)
- <a id="source-files-file-prelude"></a>[1.4 Source files and the file prelude](1-01-source-files-program-structure.md#source-files-file-prelude)
- <a id="modules-compilation-boundaries"></a>[1.5 Modules and compilation boundaries](1-01-source-files-program-structure.md#modules-compilation-boundaries)
- <a id="declarations-definitions"></a>[1.6 Declarations and definitions](1-01-source-files-program-structure.md#declarations-definitions)
- <a id="program-entry-termination"></a>[1.7 Program entry and termination](1-01-source-files-program-structure.md#program-entry-termination)
- <a id="language-limits"></a>[1.8 Language limits](1-01-source-files-program-structure.md#language-limits)
- <a id="errors-warnings-diagnostic-locations"></a>[1.9 Errors, warnings and diagnostic locations](1-01-source-files-program-structure.md#errors-warnings-diagnostic-locations)

<a id="names-namespaces-visibility"></a>

### [2. Names, namespaces and visibility](1-02-names-namespaces-visibility.md)

This section explains how Camp finds a declaration, how namespaces contribute to ABI names and which declarations a caller can use across file and module boundaries.

- <a id="names-declaration-identity"></a>[2.1 Names and declaration identity](1-02-names-namespaces-visibility.md#names-declaration-identity)
- <a id="lexical-scope"></a>[2.2 Lexical scope](1-02-names-namespaces-visibility.md#lexical-scope)
- <a id="namespace-declarations"></a>[2.3 Namespace declarations](1-02-names-namespaces-visibility.md#namespace-declarations)
- <a id="global-namespace"></a>[2.4 The global namespace](1-02-names-namespaces-visibility.md#global-namespace)
- <a id="namespace-abi-names"></a>[2.5 Namespaces and ABI names](1-02-names-namespaces-visibility.md#namespace-abi-names)
- <a id="imports-selected-imports"></a>[2.6 Imports and selected imports](1-02-names-namespaces-visibility.md#imports-selected-imports)
- <a id="namespace-aliases"></a>[2.7 Namespace aliases](1-02-names-namespaces-visibility.md#namespace-aliases)
- <a id="qualified-unqualified-lookup"></a>[2.8 Qualified and unqualified lookup](1-02-names-namespaces-visibility.md#qualified-unqualified-lookup)
- <a id="name-conflicts-ambiguity"></a>[2.9 Name conflicts and ambiguity](1-02-names-namespaces-visibility.md#name-conflicts-ambiguity)
- <a id="file-module-public-visibility"></a>[2.10 File, module and public visibility](1-02-names-namespaces-visibility.md#file-module-public-visibility)
- <a id="exported-declarations"></a>[2.11 Exported declarations](1-02-names-namespaces-visibility.md#exported-declarations)
- <a id="visibility-across-module-boundaries"></a>[2.12 Visibility across module boundaries](1-02-names-namespaces-visibility.md#visibility-across-module-boundaries)

<a id="configuration-availability"></a>

### [3. Configuration and availability](1-03-configuration-availability.md)

This section explains how flags select a configuration, how Camp checks that a declaration is available wherever it is used, and how those checks work across module boundaries.

- <a id="configuration-flags"></a>[3.1 Configuration flags](1-03-configuration-availability.md#configuration-flags)
- <a id="flag-declarations-values"></a>[3.2 Flag declarations and values](1-03-configuration-availability.md#flag-declarations-values)
- <a id="configuration-expressions"></a>[3.3 Configuration expressions](1-03-configuration-availability.md#configuration-expressions)
- <a id="configured-expression"></a>[3.4 The `configured` expression](1-03-configuration-availability.md#configured-expression)
- <a id="declaration-requirements"></a>[3.5 Declaration requirements](1-03-configuration-availability.md#declaration-requirements)
- <a id="file-block-requirements"></a>[3.6 File and block requirements](1-03-configuration-availability.md#file-block-requirements)
- <a id="combining-requirements"></a>[3.7 Combining requirements](1-03-configuration-availability.md#combining-requirements)
- <a id="availability-within-expressions-statements"></a>[3.8 Availability within expressions and statements](1-03-configuration-availability.md#availability-within-expressions-statements)
- <a id="conditional-type-function-aliases"></a>[3.9 Conditional type and function aliases](1-03-configuration-availability.md#conditional-type-function-aliases)
- <a id="configuration-dependent-constants"></a>[3.10 Configuration-dependent constants](1-03-configuration-availability.md#configuration-dependent-constants)
- <a id="requirements-across-module-boundaries"></a>[3.11 Requirements across module boundaries](1-03-configuration-availability.md#requirements-across-module-boundaries)
- <a id="availability-generated-declarations"></a>[3.12 Availability of generated declarations](1-03-configuration-availability.md#availability-generated-declarations)

<a id="target-flags"></a>

### [4. Target flags and target-dependent behavior](1-04-target-flags.md)

This section explains which target flags to test for an operating system, architecture, system ABI, capability or character set. It lists their values for each built-in target.

- <a id="target-selection-target-facts"></a>[4.1 Target selection and target facts](1-04-target-flags.md#target-selection-target-facts)
- <a id="operating-system-flags"></a>[4.2 Operating system flags](1-04-target-flags.md#operating-system-flags)
- <a id="architecture-flags"></a>[4.3 Architecture flags](1-04-target-flags.md#architecture-flags)
- <a id="system-abi-flags"></a>[4.4 System ABI flags](1-04-target-flags.md#system-abi-flags)
- <a id="platform-capabilities"></a>[4.5 Platform capabilities](1-04-target-flags.md#platform-capabilities)
- <a id="character-set-variants"></a>[4.6 Character set variants](1-04-target-flags.md#character-set-variants)
- <a id="relationships-between-flags"></a>[4.7 Relationships between flags](1-04-target-flags.md#relationships-between-flags)
- <a id="target-flag-reference-table"></a>[4.8 Target flag reference table](1-04-target-flags.md#target-flag-reference-table)
- <a id="additional-implementation-provided-flags"></a>[4.9 Additional implementation-provided flags](1-04-target-flags.md#additional-implementation-provided-flags)

## Part II — Types, values and expressions

<a id="types-values-storage"></a>

### [1. Types, values and storage](2-01-types-values-storage.md)

This section explains how Camp distinguishes types, which values a program can copy and how pointers, array views and optionals refer to storage.

- <a id="types-type-identity"></a>[1.1 Types and type identity](2-01-types-values-storage.md#types-type-identity)
- <a id="primitive-types"></a>[1.2 Primitive types](2-01-types-values-storage.md#primitive-types)
- <a id="integer-floating-point-types"></a>[1.3 Integer and floating-point types](2-01-types-values-storage.md#integer-floating-point-types)
- <a id="natural-integers"></a>[1.4 Natural integers](2-01-types-values-storage.md#natural-integers)
- <a id="character-string-types"></a>[1.5 Character and string types](2-01-types-values-storage.md#character-string-types)
- <a id="values-storage-locations"></a>[1.6 Values and storage locations](2-01-types-values-storage.md#values-storage-locations)
- <a id="variables-fields"></a>[1.7 Variables and fields](2-01-types-values-storage.md#variables-fields)
- <a id="pointers-indirection"></a>[1.8 Pointers and indirection](2-01-types-values-storage.md#pointers-indirection)
- <a id="expanded-values"></a>[1.9 Expanded values](2-01-types-values-storage.md#expanded-values)
- <a id="optional-values"></a>[1.10 Optional values](2-01-types-values-storage.md#optional-values)
- <a id="default-values-null"></a>[1.11 Default values and `null`](2-01-types-values-storage.md#default-values-null)
- <a id="copyable-non-copyable-types"></a>[1.12 Copyable and non-copyable types](2-01-types-values-storage.md#copyable-non-copyable-types)
- <a id="type-aliases"></a>[1.13 Type aliases](2-01-types-values-storage.md#type-aliases)
- <a id="enumerations"></a>[1.14 Enumerations](2-01-types-values-storage.md#enumerations)
- <a id="value-newtypes"></a>[1.15 Value newtypes](2-01-types-values-storage.md#value-newtypes)

<a id="expressions-operators-inference"></a>

### [2. Expressions, operators and type inference](2-02-expressions-operators-inference.md)

This section explains how operators group and evaluate their operands, how literals and constants acquire types, and how Camp infers a type when none is written.

- <a id="expression-evaluation-side-effects"></a>[2.1 Expression evaluation and side effects](2-02-expressions-operators-inference.md#expression-evaluation-side-effects)
- <a id="operator-precedence-associativity"></a>[2.2 Operator precedence and associativity](2-02-expressions-operators-inference.md#operator-precedence-associativity)
- <a id="numeric-literals"></a>[2.3 Numeric literals](2-02-expressions-operators-inference.md#numeric-literals)
- <a id="character-string-literals"></a>[2.4 Character and string literals](2-02-expressions-operators-inference.md#character-string-literals)
- <a id="constant-expressions"></a>[2.5 Constant expressions](2-02-expressions-operators-inference.md#constant-expressions)
- <a id="inline-constants"></a>[2.6 Inline constants](2-02-expressions-operators-inference.md#inline-constants)
- <a id="arithmetic-operators"></a>[2.7 Arithmetic operators](2-02-expressions-operators-inference.md#arithmetic-operators)
- <a id="bitwise-shift-operators"></a>[2.8 Bitwise and shift operators](2-02-expressions-operators-inference.md#bitwise-shift-operators)
- <a id="equality-comparison"></a>[2.9 Equality and comparison](2-02-expressions-operators-inference.md#equality-comparison)
- <a id="logical-operators"></a>[2.10 Logical operators](2-02-expressions-operators-inference.md#logical-operators)
- <a id="conditional-expressions"></a>[2.11 Conditional expressions](2-02-expressions-operators-inference.md#conditional-expressions)
- <a id="assignment-compound-assignment"></a>[2.12 Assignment and compound assignment](2-02-expressions-operators-inference.md#assignment-compound-assignment)
- <a id="increment-decrement"></a>[2.13 Increment and decrement](2-02-expressions-operators-inference.md#increment-decrement)
- <a id="target-typing"></a>[2.14 Target typing](2-02-expressions-operators-inference.md#target-typing)
- <a id="local-type-inference-auto"></a>[2.15 Local type inference with `auto`](2-02-expressions-operators-inference.md#local-type-inference-auto)
- <a id="best-common-type"></a>[2.16 Best common type](2-02-expressions-operators-inference.md#best-common-type)
- <a id="enum-member-inference"></a>[2.17 Enum member inference](2-02-expressions-operators-inference.md#enum-member-inference)
- <a id="type-value-inspection"></a>[2.18 Type and value inspection](2-02-expressions-operators-inference.md#type-value-inspection)

<a id="conversions-casts"></a>

### [3. Conversions and casts](2-03-conversions-casts.md)

This section explains when a value can be used as another type and which conversions require an explicit cast.

- <a id="implicit-conversions"></a>[3.1 Implicit conversions](2-03-conversions-casts.md#implicit-conversions)
- <a id="explicit-conversions"></a>[3.2 Explicit conversions](2-03-conversions-casts.md#explicit-conversions)
- <a id="unsafe-conversions"></a>[3.3 Unsafe conversions](2-03-conversions-casts.md#unsafe-conversions)
- <a id="numeric-conversions"></a>[3.4 Numeric conversions](2-03-conversions-casts.md#numeric-conversions)
- <a id="literal-conversions"></a>[3.5 Literal conversions](2-03-conversions-casts.md#literal-conversions)
- <a id="enum-newtype-conversions"></a>[3.6 Enum and newtype conversions](2-03-conversions-casts.md#enum-newtype-conversions)
- <a id="pointer-conversions"></a>[3.7 Pointer conversions](2-03-conversions-casts.md#pointer-conversions)
- <a id="class-interface-conversions"></a>[3.8 Class and interface conversions](2-03-conversions-casts.md#class-interface-conversions)
- <a id="callable-conversions"></a>[3.9 Callable conversions](2-03-conversions-casts.md#callable-conversions)
- <a id="expanded-value-conversions"></a>[3.10 Expanded value conversions](2-03-conversions-casts.md#expanded-value-conversions)
- <a id="annotated-storage-conversions"></a>[3.11 Annotated storage conversions](2-03-conversions-casts.md#annotated-storage-conversions)
- <a id="raw-carriers"></a>[3.12 Raw carriers](2-03-conversions-casts.md#raw-carriers)
- <a id="conversion-through-void-fn"></a>[3.13 Conversion through `void*` and `fn*`](2-03-conversions-casts.md#conversion-through-void-fn)
- <a id="lifetime-qualifier-casts"></a>[3.14 Lifetime and qualifier casts](2-03-conversions-casts.md#lifetime-qualifier-casts)
- <a id="target-dependent-conversions"></a>[3.15 Target-dependent conversions](2-03-conversions-casts.md#target-dependent-conversions)
- <a id="conversion-reference-tables"></a>[3.16 Conversion reference tables](2-03-conversions-casts.md#conversion-reference-tables)

<a id="arrays-fixed-storage-slices"></a>

### [4. Arrays, fixed storage and slices](2-04-arrays-fixed-storage-slices.md)

This section explains when an array operation creates storage, shares elements or replaces a view. It covers fixed arrays, initialization, indexing, slicing and storage lifetime.

- <a id="array-views"></a>[4.1 Array views](2-04-arrays-fixed-storage-slices.md#array-views)
- <a id="elements-length"></a>[4.2 Elements and length](2-04-arrays-fixed-storage-slices.md#elements-length)
- <a id="fixed-arrays"></a>[4.3 Fixed arrays](2-04-arrays-fixed-storage-slices.md#fixed-arrays)
- <a id="array-literals"></a>[4.4 Array literals](2-04-arrays-fixed-storage-slices.md#array-literals)
- <a id="array-aggregate-initializer-selection"></a>[4.5 Array and aggregate initializer selection](2-04-arrays-fixed-storage-slices.md#array-aggregate-initializer-selection)
- <a id="array-initialization"></a>[4.6 Array initialization](2-04-arrays-fixed-storage-slices.md#array-initialization)
- <a id="uninitialized-storage"></a>[4.7 Uninitialized storage](2-04-arrays-fixed-storage-slices.md#uninitialized-storage)
- <a id="assignment-arrays-views"></a>[4.8 Assignment to arrays and views](2-04-arrays-fixed-storage-slices.md#assignment-arrays-views)
- <a id="indexing"></a>[4.9 Indexing](2-04-arrays-fixed-storage-slices.md#indexing)
- <a id="from-end-indexes"></a>[4.10 From-end indexes](2-04-arrays-fixed-storage-slices.md#from-end-indexes)
- <a id="ranges-slicing"></a>[4.11 Ranges and slicing](2-04-arrays-fixed-storage-slices.md#ranges-slicing)
- <a id="opaque-arrays"></a>[4.12 Opaque arrays](2-04-arrays-fixed-storage-slices.md#opaque-arrays)
- <a id="arrays-erased-values"></a>[4.13 Arrays of erased values](2-04-arrays-fixed-storage-slices.md#arrays-erased-values)
- <a id="array-equality"></a>[4.14 Array equality](2-04-arrays-fixed-storage-slices.md#array-equality)
- <a id="storage-lifetime"></a>[4.15 Storage lifetime](2-04-arrays-fixed-storage-slices.md#storage-lifetime)

<a id="statements-control-flow"></a>

### [5. Statements and control flow](2-05-statements-control-flow.md)

This section describes how Camp executes statements, introduces local names and transfers control between parts of a function.

- <a id="blocks-local-declarations"></a>[5.1 Blocks and local declarations](2-05-statements-control-flow.md#blocks-local-declarations)
- <a id="expression-statements"></a>[5.2 Expression statements](2-05-statements-control-flow.md#expression-statements)
- <a id="definite-assignment"></a>[5.3 Definite assignment](2-05-statements-control-flow.md#definite-assignment)
- <a id="conditions"></a>[5.4 Conditions](2-05-statements-control-flow.md#conditions)
- <a id="if-else"></a>[5.5 `if` and `else`](2-05-statements-control-flow.md#if-else)
- <a id="switch-case-selection"></a>[5.6 `switch` and case selection](2-05-statements-control-flow.md#switch-case-selection)
- <a id="while-do-loops"></a>[5.7 `while` and `do` loops](2-05-statements-control-flow.md#while-do-loops)
- <a id="for-loops"></a>[5.8 `for` loops](2-05-statements-control-flow.md#for-loops)
- <a id="foreach-statements"></a>[5.9 `foreach` statements](2-05-statements-control-flow.md#foreach-statements)
- <a id="break-continue"></a>[5.10 `break` and `continue`](2-05-statements-control-flow.md#break-continue)
- <a id="return"></a>[5.11 `return`](2-05-statements-control-flow.md#return)
- <a id="labels-goto"></a>[5.12 Labels and `goto`](2-05-statements-control-flow.md#labels-goto)
- <a id="intentional-discard"></a>[5.13 Intentional discard](2-05-statements-control-flow.md#intentional-discard)
- <a id="reachability-completion"></a>[5.14 Reachability and completion](2-05-statements-control-flow.md#reachability-completion)

## Part III — Functions and type declarations

<a id="functions-parameters-calls"></a>

### [1. Functions, parameters and calls](3-01-functions-parameters-calls.md)

This section describes how to declare a function, pass arguments, select an overload and return a result.

- <a id="function-declarations"></a>[1.1 Function declarations](3-01-functions-parameters-calls.md#function-declarations)
- <a id="return-types-return-values"></a>[1.2 Return types and return values](3-01-functions-parameters-calls.md#return-types-return-values)
- <a id="parameter-declarations"></a>[1.3 Parameter declarations](3-01-functions-parameters-calls.md#parameter-declarations)
- <a id="value-in-out-parameters"></a>[1.4 Value, `in` and `out` parameters](3-01-functions-parameters-calls.md#value-in-out-parameters)
- <a id="grouped-parameters"></a>[1.5 Passing views and optionals](3-01-functions-parameters-calls.md#grouped-parameters)
- <a id="argument-evaluation"></a>[1.6 Argument evaluation](3-01-functions-parameters-calls.md#argument-evaluation)
- <a id="positional-named-arguments"></a>[1.7 Positional and named arguments](3-01-functions-parameters-calls.md#positional-named-arguments)
- <a id="default-arguments"></a>[1.8 Defaults and compiler-supplied arguments](3-01-functions-parameters-calls.md#default-arguments)
- <a id="caller-information-source-capture"></a>[1.9 Caller information and source capture](3-01-functions-parameters-calls.md#caller-information-source-capture)
- <a id="output-variable-declarations"></a>[1.10 Output variable declarations](3-01-functions-parameters-calls.md#output-variable-declarations)
- <a id="overload-families"></a>[1.11 Overload families](3-01-functions-parameters-calls.md#overload-families)
- <a id="overload-selectors"></a>[1.12 Overload selectors](3-01-functions-parameters-calls.md#overload-selectors)
- <a id="concrete-overload-names"></a>[1.13 Concrete overload names](3-01-functions-parameters-calls.md#concrete-overload-names)
- <a id="generic-call-inference"></a>[1.14 Generic call inference](3-01-functions-parameters-calls.md#generic-call-inference)
- <a id="call-site-storage-temporary-values"></a>[1.15 Call-site storage and temporary values](3-01-functions-parameters-calls.md#call-site-storage-temporary-values)

<a id="members-methods-properties"></a>

### [2. Members, methods and properties](3-02-members-methods-properties.md)

This section describes how Camp finds members and how method calls, property access and indexed operations use them.

- <a id="instance-static-members"></a>[2.1 Instance and static members](3-02-members-methods-properties.md#instance-static-members)
- <a id="receivers-this"></a>[2.2 Receivers and `this`](3-02-members-methods-properties.md#receivers-this)
- <a id="member-lookup"></a>[2.3 Member lookup](3-02-members-methods-properties.md#member-lookup)
- <a id="methods-declared-outside-type"></a>[2.4 Static extension methods](3-02-members-methods-properties.md#methods-declared-outside-type)
- <a id="extension-methods"></a>[2.5 Instance extension methods](3-02-members-methods-properties.md#extension-methods)
- <a id="static-classes"></a>[2.6 Static classes](3-02-members-methods-properties.md#static-classes)
- <a id="getter-setter-recognition"></a>[2.7 Getter and setter recognition](3-02-members-methods-properties.md#getter-setter-recognition)
- <a id="property-access"></a>[2.8 Property access](3-02-members-methods-properties.md#property-access)
- <a id="property-assignment"></a>[2.9 Property assignment and updates](3-02-members-methods-properties.md#property-assignment)
- <a id="indexed-properties"></a><a id="nameless-indexers"></a>[2.10 Indexed properties](3-02-members-methods-properties.md#indexed-properties)
- <a id="index-aware-parameters"></a>[2.11 Index-aware parameters](3-02-members-methods-properties.md#index-aware-parameters)
- <a id="range-aware-parameters"></a>[2.12 Range-aware parameters](3-02-members-methods-properties.md#range-aware-parameters)
- <a id="overloaded-accessors"></a>[2.13 Overloaded accessors](3-02-members-methods-properties.md#overloaded-accessors)

<a id="constness-signature-compatibility"></a>

### [3. Constness and signature compatibility](3-03-constness-signature-compatibility.md)

This section explains which part of a type `const` and `volatile` qualify, how that affects reads, writes and copies, and how Camp compares signatures.

- <a id="mutable-constant-storage"></a>[3.1 Mutable and constant storage](3-03-constness-signature-compatibility.md#mutable-constant-storage)
- <a id="const-qualifier"></a>[3.2 The `const` qualifier](3-03-constness-signature-compatibility.md#const-qualifier)
- <a id="volatile-qualifier"></a>[3.3 The `volatile` qualifier](3-03-constness-signature-compatibility.md#volatile-qualifier)
- <a id="constness-through-pointers-views"></a>[3.4 Constness through pointers and views](3-03-constness-signature-compatibility.md#constness-through-pointers-views)
- <a id="receiver-constness"></a>[3.5 Receiver constness](3-03-constness-signature-compatibility.md#receiver-constness)
- <a id="dependent-constness-constof"></a>[3.6 Dependent constness with `constof`](3-03-constness-signature-compatibility.md#dependent-constness-constof)
- <a id="constness-anchors"></a>[3.7 Constness anchors](3-03-constness-signature-compatibility.md#constness-anchors)
- <a id="constness-inside-function"></a>[3.8 Constness inside a function](3-03-constness-signature-compatibility.md#constness-inside-function)
- <a id="constness-at-call-site"></a>[3.9 Constness at a call site](3-03-constness-signature-compatibility.md#constness-at-call-site)
- <a id="return-values-output-parameters"></a>[3.10 Return values and output parameters](3-03-constness-signature-compatibility.md#return-values-output-parameters)
- <a id="signature-compatibility"></a>[3.11 Signature compatibility](3-03-constness-signature-compatibility.md#signature-compatibility)
- <a id="input-output-variance"></a>[3.12 Input and output variance](3-03-constness-signature-compatibility.md#input-output-variance)
- <a id="override-compatibility"></a>[3.13 Override compatibility](3-03-constness-signature-compatibility.md#override-compatibility)

<a id="lifetimes-escaping-values"></a>

### [4. Lifetimes and escaping values](3-04-lifetimes-escaping-values.md)

This section describes how long a value remains valid and when a function can store, return or capture it.

- <a id="storage-duration-value-lifetime"></a>[4.1 Storage duration and value lifetime](3-04-lifetimes-escaping-values.md#storage-duration-value-lifetime)
- <a id="values-that-carry-lifetime-information"></a>[4.2 Values that carry lifetime information](3-04-lifetimes-escaping-values.md#values-that-carry-lifetime-information)
- <a id="scoped-escaped-values"></a>[4.3 Scoped and escaped values](3-04-lifetimes-escaping-values.md#scoped-escaped-values)
- <a id="unscoped-values"></a>[4.4 Unscoped values](3-04-lifetimes-escaping-values.md#unscoped-values)
- <a id="lifetime-anchors"></a>[4.5 Lifetime anchors](3-04-lifetimes-escaping-values.md#lifetime-anchors)
- <a id="default-lifetime-rules"></a>[4.6 Default lifetime rules](3-04-lifetimes-escaping-values.md#default-lifetime-rules)
- <a id="assignment-retention"></a>[4.7 Assignment and retention](3-04-lifetimes-escaping-values.md#assignment-retention)
- <a id="fields-containing-objects"></a>[4.8 Fields and containing objects](3-04-lifetimes-escaping-values.md#fields-containing-objects)
- <a id="parameters-receivers"></a>[4.9 Parameters and receivers](3-04-lifetimes-escaping-values.md#parameters-receivers)
- <a id="returned-values-output-parameters"></a>[4.10 Returned values and output parameters](3-04-lifetimes-escaping-values.md#returned-values-output-parameters)
- <a id="lifetime-relationships-at-calls"></a>[4.11 Lifetime relationships at calls](3-04-lifetimes-escaping-values.md#lifetime-relationships-at-calls)
- <a id="escaped-types"></a>[4.12 Escaped types](3-04-lifetimes-escaping-values.md#escaped-types)
- <a id="captured-values"></a>[4.13 Captured values](3-04-lifetimes-escaping-values.md#captured-values)
- <a id="suspension-lifetime-boundaries"></a>[4.14 Suspension and lifetime boundaries](3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries)
- <a id="explicit-lifetime-overrides"></a>[4.15 Explicit lifetime overrides](3-04-lifetimes-escaping-values.md#explicit-lifetime-overrides)

<a id="structs-classes-inheritance"></a>

### [5. Structs, classes and inheritance](3-05-structs-classes-inheritance.md)

This section describes how structs and classes store their fields, how inheritance and receiver lifetimes affect a call, and how virtual methods and shadow classes work across module boundaries.

- <a id="struct-declarations"></a>[5.1 Struct declarations](3-05-structs-classes-inheritance.md#struct-declarations)
- <a id="fixed-structs"></a>[5.2 Fixed structs](3-05-structs-classes-inheritance.md#fixed-structs)
- <a id="class-declarations"></a>[5.3 Class declarations](3-05-structs-classes-inheritance.md#class-declarations)
- <a id="fields-object-layout"></a>[5.4 Fields and object layout](3-05-structs-classes-inheritance.md#fields-object-layout)
- <a id="base-classes"></a>[5.5 Base classes](3-05-structs-classes-inheritance.md#base-classes)
- <a id="inherited-members"></a>[5.6 Inherited members](3-05-structs-classes-inheritance.md#inherited-members)
- <a id="abstract-classes-methods"></a>[5.7 Abstract classes and methods](3-05-structs-classes-inheritance.md#abstract-classes-methods)
- <a id="virtual-methods"></a>[5.8 Virtual methods](3-05-structs-classes-inheritance.md#virtual-methods)
- <a id="overrides"></a>[5.9 Overrides](3-05-structs-classes-inheritance.md#overrides)
- <a id="receiver-relative-types"></a>[5.10 Receiver-relative types](3-05-structs-classes-inheritance.md#receiver-relative-types)
- <a id="extern-classes"></a>[5.11 Extern classes](3-05-structs-classes-inheritance.md#extern-classes)
- <a id="shadow-classes"></a>[5.12 Shadow classes](3-05-structs-classes-inheritance.md#shadow-classes)
- <a id="shadow-storage-base-hooks"></a>[5.13 Shadow storage and base hooks](3-05-structs-classes-inheritance.md#shadow-storage-base-hooks)
- <a id="shadow-inheritance-dispatch"></a>[5.14 Shadow inheritance and dispatch](3-05-structs-classes-inheritance.md#shadow-inheritance-dispatch)

<a id="construction-allocation-destruction"></a>

### [6. Construction, allocation and destruction](3-06-construction-allocation-destruction.md)

This section describes how a program obtains storage, initializes a value and releases resources when the value is destroyed.

- <a id="construction-destination-storage"></a>[6.1 Construction and destination storage](3-06-construction-allocation-destruction.md#construction-destination-storage)
- <a id="constructors"></a>[6.2 Constructors](3-06-construction-allocation-destruction.md#constructors)
- <a id="default-construction"></a>[6.3 Default construction](3-06-construction-allocation-destruction.md#default-construction)
- <a id="field-initialization-definite-assignment"></a>[6.4 Field initialization and definite assignment](3-06-construction-allocation-destruction.md#field-initialization-definite-assignment)
- <a id="base-construction"></a>[6.5 Base construction](3-06-construction-allocation-destruction.md#base-construction)
- <a id="aggregate-initializers"></a>[6.6 Aggregate initializers](3-06-construction-allocation-destruction.md#aggregate-initializers)
- <a id="trailing-initializers"></a>[6.7 Trailing initializers](3-06-construction-allocation-destruction.md#trailing-initializers)
- <a id="dynamic-stack-allocation-stackalloc"></a>[6.8 Dynamic stack allocation with `stackalloc`](3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc)
- <a id="heap-allocation-new"></a>[6.9 Heap allocation with `new`](3-06-construction-allocation-destruction.md#heap-allocation-new)
- <a id="allocation-contexts-within"></a>[6.10 Allocation contexts and `within`](3-06-construction-allocation-destruction.md#allocation-contexts-within)
- <a id="retained-allocators"></a>[6.11 Retained allocators](3-06-construction-allocation-destruction.md#retained-allocators)
- <a id="destructors"></a>[6.12 Destructors](3-06-construction-allocation-destruction.md#destructors)
- <a id="destruction-delete"></a>[6.13 Destruction and `delete`](3-06-construction-allocation-destruction.md#destruction-delete)
- <a id="inherited-lifecycle-behavior"></a>[6.14 Inherited lifecycle behavior](3-06-construction-allocation-destruction.md#inherited-lifecycle-behavior)
- <a id="shadow-destruction"></a>[6.15 Shadow destruction](3-06-construction-allocation-destruction.md#shadow-destruction)
- <a id="allocation-destruction-failures"></a>[6.16 Allocation and destruction failures](3-06-construction-allocation-destruction.md#allocation-destruction-failures)

<a id="errors-cleanup"></a>

### [7. Errors and cleanup](3-07-errors-cleanup.md)

This section describes how functions report errors, how callers handle them and when cleanup runs as control leaves a scope.

- <a id="error-channels-thrown"></a>[7.1 Error channels and `thrown`](3-07-errors-cleanup.md#error-channels-thrown)
- <a id="throwing-an-error"></a>[7.2 Throwing an error](3-07-errors-cleanup.md#throwing-an-error)
- <a id="successful-completion-error-values"></a>[7.3 Successful completion and error values](3-07-errors-cleanup.md#successful-completion-error-values)
- <a id="catch-arguments"></a>[7.4 Catch arguments](3-07-errors-cleanup.md#catch-arguments)
- <a id="implicit-error-propagation"></a>[7.5 Implicit error propagation](3-07-errors-cleanup.md#implicit-error-propagation)
- <a id="error-conversion"></a>[7.6 Error conversion](3-07-errors-cleanup.md#error-conversion)
- <a id="try-catch"></a>[7.7 `try` and `catch`](3-07-errors-cleanup.md#try-catch)
- <a id="handler-scope"></a>[7.8 Handler scope](3-07-errors-cleanup.md#handler-scope)
- <a id="finally-statements-blocks"></a>[7.9 `finally` statements and blocks](3-07-errors-cleanup.md#finally-statements-blocks)
- <a id="cleanup-order"></a>[7.10 Cleanup order](3-07-errors-cleanup.md#cleanup-order)
- <a id="cleanup-during-control-transfers"></a>[7.11 Cleanup during control transfers](3-07-errors-cleanup.md#cleanup-during-control-transfers)
- <a id="cleanup-during-error-propagation"></a>[7.12 Cleanup during error propagation](3-07-errors-cleanup.md#cleanup-during-error-propagation)
- <a id="errors-during-construction"></a>[7.13 Errors during construction](3-07-errors-cleanup.md#errors-during-construction)
- <a id="cleanup-across-suspension"></a>[7.14 Cleanup across suspension](3-07-errors-cleanup.md#cleanup-across-suspension)

<a id="interfaces-dynamic-dispatch"></a>

### [8. Interfaces and dynamic dispatch](3-08-interfaces-dynamic-dispatch.md)

This section describes how types implement interfaces and how Camp selects an implementation for an interface call.

- <a id="interface-declarations"></a>[8.1 Interface declarations](3-08-interfaces-dynamic-dispatch.md#interface-declarations)
- <a id="interface-inheritance"></a>[8.2 Interface inheritance](3-08-interfaces-dynamic-dispatch.md#interface-inheritance)
- <a id="required-defaulted-optional-members"></a>[8.3 Required, defaulted and optional members](3-08-interfaces-dynamic-dispatch.md#required-defaulted-optional-members)
- <a id="explicit-implementation-ascription"></a>[8.4 Explicit implementation and ascription](3-08-interfaces-dynamic-dispatch.md#explicit-implementation-ascription)
- <a id="struct-implementations"></a>[8.5 Struct implementations](3-08-interfaces-dynamic-dispatch.md#struct-implementations)
- <a id="class-implementations"></a>[8.6 Class implementations](3-08-interfaces-dynamic-dispatch.md#class-implementations)
- <a id="interface-constructors-destructors"></a>[8.7 Interface constructors and destructors](3-08-interfaces-dynamic-dispatch.md#interface-constructors-destructors)
- <a id="interface-pointers"></a>[8.8 Interface pointers](3-08-interfaces-dynamic-dispatch.md#interface-pointers)
- <a id="interface-conversions"></a>[8.9 Interface conversions](3-08-interfaces-dynamic-dispatch.md#interface-conversions)
- <a id="dynamic-dispatch"></a>[8.10 Dynamic dispatch](3-08-interfaces-dynamic-dispatch.md#dynamic-dispatch)
- <a id="interface-tables"></a>[8.11 Interface tables](3-08-interfaces-dynamic-dispatch.md#interface-tables)
- <a id="constructed-generic-interfaces"></a>[8.12 Constructed generic interfaces](3-08-interfaces-dynamic-dispatch.md#constructed-generic-interfaces)
- <a id="typed-witnesses"></a>[8.13 Typed witnesses](3-08-interfaces-dynamic-dispatch.md#typed-witnesses)
- <a id="interactions-virtual-methods"></a>[8.14 Interactions with virtual methods](3-08-interfaces-dynamic-dispatch.md#interactions-virtual-methods)

## Part IV — Generic and callable behavior

<a id="generics-representations-capabilities"></a>

### [1. Generics, representations and capabilities](4-01-generics-representations-capabilities.md)

This section describes how generic declarations use type arguments, how Camp represents generic values and which operations require capabilities.

- <a id="generic-declarations"></a>[1.1 Generic declarations](4-01-generics-representations-capabilities.md#generic-declarations)
- <a id="type-parameters-arguments"></a>[1.2 Type parameters and arguments](4-01-generics-representations-capabilities.md#type-parameters-arguments)
- <a id="type-argument-eligibility"></a>[1.3 Type argument eligibility](4-01-generics-representations-capabilities.md#type-argument-eligibility)
- <a id="representation-selection"></a>[1.4 Representation selection](4-01-generics-representations-capabilities.md#representation-selection)
- <a id="void-integer-representations"></a>[1.5 Void and integer representations](4-01-generics-representations-capabilities.md#void-integer-representations)
- <a id="type-substitution"></a>[1.6 Type substitution](4-01-generics-representations-capabilities.md#type-substitution)
- <a id="generic-inference"></a>[1.7 Generic inference](4-01-generics-representations-capabilities.md#generic-inference)
- <a id="erased-storage-void-v"></a>[1.8 Erased storage with `void<V>`](4-01-generics-representations-capabilities.md#erased-storage-void-v)
- <a id="integer-carriers"></a>[1.9 Integer carriers](4-01-generics-representations-capabilities.md#integer-carriers)
- <a id="copying-placement"></a>[1.10 Copying and placement](4-01-generics-representations-capabilities.md#copying-placement)
- <a id="size-capabilities"></a>[1.11 Size capabilities](4-01-generics-representations-capabilities.md#size-capabilities)
- <a id="type-name-capabilities"></a>[1.12 Type-name capabilities](4-01-generics-representations-capabilities.md#type-name-capabilities)
- <a id="interface-witness-capabilities"></a>[1.13 Interface witness capabilities](4-01-generics-representations-capabilities.md#interface-witness-capabilities)
- <a id="capability-forwarding-retention"></a>[1.14 Capability forwarding and retention](4-01-generics-representations-capabilities.md#capability-forwarding-retention)
- <a id="generic-local-storage"></a>[1.15 Generic local storage](4-01-generics-representations-capabilities.md#generic-local-storage)
- <a id="generic-ascription"></a>[1.16 References to generic functions and methods](4-01-generics-representations-capabilities.md#generic-ascription)
- <a id="generic-results-calling-contracts"></a>[1.17 Generic results and calling contracts](4-01-generics-representations-capabilities.md#generic-results-calling-contracts)

<a id="callables-lambdas-captures"></a>

### [2. Callable values, lambdas and captures](4-02-callables-lambdas-captures.md)

This section describes how functions and lambdas become callable values, what they capture and how long their context remains valid.

- <a id="callable-types"></a>[2.1 Callable types](4-02-callables-lambdas-captures.md#callable-types)
- <a id="function-pointers"></a>[2.2 Function pointers](4-02-callables-lambdas-captures.md#function-pointers)
- <a id="delegates"></a>[2.3 Delegates](4-02-callables-lambdas-captures.md#delegates)
- <a id="single-use-callables"></a>[2.4 Single-use callables](4-02-callables-lambdas-captures.md#single-use-callables)
- <a id="callable-newtypes"></a>[2.5 Callable newtypes](4-02-callables-lambdas-captures.md#callable-newtypes)
- <a id="function-method-references"></a>[2.6 Function and method references](4-02-callables-lambdas-captures.md#function-method-references)
- <a id="bound-receivers"></a>[2.7 Bound receivers](4-02-callables-lambdas-captures.md#bound-receivers)
- <a id="lambda-expressions"></a>[2.8 Lambda expressions](4-02-callables-lambdas-captures.md#lambda-expressions)
- <a id="lambda-target-typing"></a>[2.9 Lambda target typing](4-02-callables-lambdas-captures.md#lambda-target-typing)
- <a id="capturing-variables"></a>[2.10 Capturing variables](4-02-callables-lambdas-captures.md#capturing-variables)
- <a id="scoped-escaped-captures"></a>[2.11 Scoped and escaped captures](4-02-callables-lambdas-captures.md#scoped-escaped-captures)
- <a id="context-ownership-destruction"></a>[2.12 Context ownership and destruction](4-02-callables-lambdas-captures.md#context-ownership-destruction)
- <a id="partial-application-postpone"></a>[2.13 Partial application with `postpone`](4-02-callables-lambdas-captures.md#partial-application-postpone)
- <a id="callable-compatibility-ascription"></a>[2.14 Callable compatibility and ascription](4-02-callables-lambdas-captures.md#callable-compatibility-ascription)

<a id="prepared-results-string-interpolation"></a>

### [3. Prepared results and string interpolation](4-03-prepared-results-string-interpolation.md)

This section describes how callers provide storage for prepared results and how string interpolation uses that storage to build text.

- <a id="prepared-result-declarations"></a>[3.1 Prepared result declarations](4-03-prepared-results-string-interpolation.md#prepared-result-declarations)
- <a id="buffer-required-length"></a>[3.2 The buffer and required length](4-03-prepared-results-string-interpolation.md#buffer-required-length)
- <a id="full-transformed-calls"></a>[3.3 Full and transformed calls](4-03-prepared-results-string-interpolation.md#full-transformed-calls)
- <a id="measuring-prepared-result"></a>[3.4 Measuring a prepared result](4-03-prepared-results-string-interpolation.md#measuring-prepared-result)
- <a id="evaluation-order"></a>[3.5 Evaluation order](4-03-prepared-results-string-interpolation.md#evaluation-order)
- <a id="temporary-prepared-storage"></a>[3.6 Temporary prepared storage](4-03-prepared-results-string-interpolation.md#temporary-prepared-storage)
- <a id="allocated-prepared-results"></a>[3.7 Allocated prepared results](4-03-prepared-results-string-interpolation.md#allocated-prepared-results)
- <a id="prepared-calls-through-callable-values"></a>[3.8 Prepared calls through callable values](4-03-prepared-results-string-interpolation.md#prepared-calls-through-callable-values)
- <a id="interpolated-string-syntax"></a>[3.9 Interpolated string syntax](4-03-prepared-results-string-interpolation.md#interpolated-string-syntax)
- <a id="constant-interpolation"></a>[3.10 Constant interpolation](4-03-prepared-results-string-interpolation.md#constant-interpolation)
- <a id="runtime-interpolation"></a>[3.11 Runtime interpolation](4-03-prepared-results-string-interpolation.md#runtime-interpolation)
- <a id="formatting-tostring"></a>[3.12 Formatting with `toString`](4-03-prepared-results-string-interpolation.md#formatting-tostring)
- <a id="result-types-destinations"></a>[3.13 Result types and destinations](4-03-prepared-results-string-interpolation.md#result-types-destinations)
- <a id="evaluation-lifetime-interpolated-values"></a>[3.14 Evaluation and lifetime of interpolated values](4-03-prepared-results-string-interpolation.md#evaluation-lifetime-interpolated-values)

<a id="iterators-generators"></a>

### [4. Iterators and generators](4-04-iterators-generators.md)

A generator is shorthand for a state type, a factory and three operations on that state. Calling the factory saves the inputs. Each `yield` supplies a value and saves the place to resume. A `foreach` loop advances the state and arranges to destroy it on exit.

- <a id="iterator-values"></a>[4.1 Iterator values](4-04-iterators-generators.md#iterator-values)
- <a id="iterator-state"></a>[4.2 Iterator state and generated symbols](4-04-iterators-generators.md#iterator-state)
- <a id="advancing-an-iterator"></a>[4.3 Advancing an iterator](4-04-iterators-generators.md#advancing-an-iterator)
- <a id="current-values-completion"></a>[4.4 Current values and completion](4-04-iterators-generators.md#current-values-completion)
- <a id="iterator-factories"></a>[4.5 Iterator factories](4-04-iterators-generators.md#iterator-factories)
- <a id="struct-generators"></a>[4.6 Struct generators](4-04-iterators-generators.md#struct-generators)
- <a id="class-generators"></a>[4.7 Class generators](4-04-iterators-generators.md#class-generators)
- <a id="yield-yield-break"></a>[4.8 `yield` and `yield break`](4-04-iterators-generators.md#yield-yield-break)
- <a id="enumeration-foreach"></a>[4.9 Enumeration with `foreach`](4-04-iterators-generators.md#enumeration-foreach)
- <a id="errors-during-iteration"></a>[4.10 Errors during iteration](4-04-iterators-generators.md#errors-during-iteration)
- <a id="state-lifetime"></a>[4.11 State lifetime](4-04-iterators-generators.md#state-lifetime)
- <a id="early-termination-cleanup"></a>[4.12 Early termination and cleanup](4-04-iterators-generators.md#early-termination-cleanup)
- <a id="iterator-newtypes"></a>[4.13 Iterator newtypes](4-04-iterators-generators.md#iterator-newtypes)

<a id="asynchronous-functions"></a>

### [5. Asynchronous functions](4-05-asynchronous-functions.md)

This section describes how asynchronous calls start, suspend, resume and report completion or failure.

- <a id="asynchronous-declarations"></a>[5.1 Asynchronous declarations](4-05-asynchronous-functions.md#asynchronous-declarations)
- <a id="completion-callbacks"></a>[5.2 Completion callbacks](4-05-asynchronous-functions.md#completion-callbacks)
- <a id="calling-an-asynchronous-function"></a>[5.3 Calling an asynchronous function](4-05-asynchronous-functions.md#calling-an-asynchronous-function)
- <a id="awaiting-result"></a>[5.4 Awaiting a result](4-05-asynchronous-functions.md#awaiting-result)
- <a id="suspension-resumption"></a>[5.5 Suspension and resumption](4-05-asynchronous-functions.md#suspension-resumption)
- <a id="resumer-selection"></a>[5.6 Resumer selection](4-05-asynchronous-functions.md#resumer-selection)
- <a id="awaitwith-resumeasync"></a>[5.7 `@awaitwith` and `resumeAsync`](4-05-asynchronous-functions.md#awaitwith-resumeasync)
- <a id="non-suspending-asynchronous-functions"></a>[5.8 Non-suspending asynchronous functions](4-05-asynchronous-functions.md#non-suspending-asynchronous-functions)
- <a id="state-storage-across-suspension"></a>[5.9 State and storage across suspension](4-05-asynchronous-functions.md#state-storage-across-suspension)
- <a id="asynchronous-error-propagation"></a>[5.10 Asynchronous error propagation](4-05-asynchronous-functions.md#asynchronous-error-propagation)
- <a id="completion-cleanup"></a>[5.11 Completion and cleanup](4-05-asynchronous-functions.md#completion-cleanup)
- <a id="asynchronous-callable-values"></a>[5.12 Asynchronous callable values](4-05-asynchronous-functions.md#asynchronous-callable-values)

## Part V — Program boundaries and special facilities

<a id="attributes-documentation-testing"></a>

### [1. Attributes, documentation and testing](5-01-attributes-documentation-testing.md)

An attribute can describe a declaration, change how a caller may use it or determine whether it participates in a program. This section explains where attributes go, how documentation reaches the right declaration and how Camp discovers, runs and measures tests.

- <a id="attribute-syntax-placement"></a>[1.1 Attribute syntax and placement](5-01-attributes-documentation-testing.md#attribute-syntax-placement)
- <a id="attribute-arguments"></a>[1.2 Attribute arguments](5-01-attributes-documentation-testing.md#attribute-arguments)
- <a id="built-in-attributes"></a>[1.3 Built-in attributes](5-01-attributes-documentation-testing.md#built-in-attributes)
- <a id="documentation-comments"></a>[1.4 Documentation comments](5-01-attributes-documentation-testing.md#documentation-comments)
- <a id="documentation-targets-inheritance"></a>[1.5 Documentation targets and inheritance](5-01-attributes-documentation-testing.md#documentation-targets-inheritance)
- <a id="production-test-declarations"></a>[1.6 Production and test declarations](5-01-attributes-documentation-testing.md#production-test-declarations)
- <a id="test-functions"></a>[1.7 Test functions](5-01-attributes-documentation-testing.md#test-functions)
- <a id="test-only-declarations-requirements"></a>[1.8 Test-only declarations and requirements](5-01-attributes-documentation-testing.md#test-only-declarations-requirements)
- <a id="factory-tests"></a>[1.9 Factory tests](5-01-attributes-documentation-testing.md#factory-tests)
- <a id="test-names-skipped-tests"></a>[1.10 Test names and skipped tests](5-01-attributes-documentation-testing.md#test-names-skipped-tests)
- <a id="test-dependencies-visibility"></a>[1.11 Test dependencies and visibility](5-01-attributes-documentation-testing.md#test-dependencies-visibility)
- <a id="test-execution-failure-propagation"></a>[1.12 Test execution and failure propagation](5-01-attributes-documentation-testing.md#test-execution-failure-propagation)
- <a id="source-coverage-semantics"></a>[1.13 Source coverage semantics](5-01-attributes-documentation-testing.md#source-coverage-semantics)

<a id="exported-apis-module-compatibility"></a>

### [2. Exported APIs and module compatibility](5-02-exported-apis-module-compatibility.md)

A module can offer one set of declarations to code linked with it and a smaller set to clients of a shared library. This section explains how to select those declarations, what a consumer can see and which parts of the contract must survive separate compilation.

- <a id="public-exported-surfaces"></a>[2.1 Public and exported surfaces](5-02-exported-apis-module-compatibility.md#public-exported-surfaces)
- <a id="direct-exports"></a>[2.2 Direct exports](5-02-exported-apis-module-compatibility.md#direct-exports)
- <a id="export-projections"></a>[2.3 Export projections](5-02-exported-apis-module-compatibility.md#export-projections)
- <a id="projected-names-members"></a>[2.4 Projected names and members](5-02-exported-apis-module-compatibility.md#projected-names-members)
- <a id="exported-type-relationships"></a>[2.5 Exported type relationships](5-02-exported-apis-module-compatibility.md#exported-type-relationships)
- <a id="visibility-referenced-types"></a>[2.6 Visibility of referenced types](5-02-exported-apis-module-compatibility.md#visibility-referenced-types)
- <a id="hidden-representation-details"></a>[2.7 Hidden representation details](5-02-exported-apis-module-compatibility.md#hidden-representation-details)
- <a id="generic-contracts-across-modules"></a>[2.8 Generic contracts across modules](5-02-exported-apis-module-compatibility.md#generic-contracts-across-modules)
- <a id="configuration-dependent-apis"></a>[2.9 Configuration-dependent APIs](5-02-exported-apis-module-compatibility.md#configuration-dependent-apis)
- <a id="preservation-defaults-attributes"></a>[2.10 Preservation of defaults and attributes](5-02-exported-apis-module-compatibility.md#preservation-defaults-attributes)
- <a id="generated-declarations"></a>[2.11 Generated declarations](5-02-exported-apis-module-compatibility.md#generated-declarations)
- <a id="metadata-identity-source-representation"></a>[2.12 Metadata identity and source representation](5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation)
- <a id="compatibility-between-declarations-consumers"></a>[2.13 Compatibility between declarations and consumers](5-02-exported-apis-module-compatibility.md#compatibility-between-declarations-consumers)

<a id="native-interoperability"></a>

### [3. Native interoperability and calling conventions](5-03-native-interoperability.md)

Native code needs to know which symbol to bind, how to pass each argument and where to find the result. This section describes those parts of Camp’s application binary interface (ABI), including target-specific conventions, dispatch tables, lifecycle operations and atomic intrinsics.

- <a id="external-declarations"></a>[3.1 External declarations](5-03-native-interoperability.md#external-declarations)
- <a id="native-symbols-default-naming"></a>[3.2 Native symbols and default naming](5-03-native-interoperability.md#native-symbols-default-naming)
- <a id="explicit-symbol-names"></a>[3.3 Explicit symbol names](5-03-native-interoperability.md#explicit-symbol-names)
- <a id="symbol-lookup-collisions"></a>[3.4 Symbol lookup and collisions](5-03-native-interoperability.md#symbol-lookup-collisions)
- <a id="calling-convention-specifiers"></a>[3.5 Calling convention specifiers](5-03-native-interoperability.md#calling-convention-specifiers)
- <a id="type-specifiers"></a>[3.6 Type specifiers](5-03-native-interoperability.md#type-specifiers)
- <a id="specifier-aliases-defaults"></a>[3.7 Specifier aliases and defaults](5-03-native-interoperability.md#specifier-aliases-defaults)
- <a id="target-dependent-sizes-alignment"></a>[3.8 Target-dependent sizes and alignment](5-03-native-interoperability.md#target-dependent-sizes-alignment)
- <a id="storage-representation"></a>[3.9 Storage representation](5-03-native-interoperability.md#storage-representation)
- <a id="expanded-parameters-results"></a>[3.10 Expanded parameters and results](5-03-native-interoperability.md#expanded-parameters-results)
- <a id="callable-interface-representation"></a>[3.11 Callable and interface representation](5-03-native-interoperability.md#callable-interface-representation)
- <a id="generic-calling-conventions"></a>[3.12 Generic calling conventions](5-03-native-interoperability.md#generic-calling-conventions)
- <a id="native-lifecycle-boundaries"></a>[3.13 Native lifecycle boundaries](5-03-native-interoperability.md#native-lifecycle-boundaries)
- <a id="reserved-intrinsic-identities"></a>[3.14 Reserved intrinsic identities](5-03-native-interoperability.md#reserved-intrinsic-identities)
- <a id="atomic-operations"></a>[3.15 Atomic operations](5-03-native-interoperability.md#atomic-operations)
- <a id="implementation-defined-abi-behavior"></a>[3.16 Implementation-defined ABI behavior](5-03-native-interoperability.md#implementation-defined-abi-behavior)

## Part VI — Editorial policies

<a id="appendix"></a>

### [1. Appendix](6-01-appendix.md)

This appendix explains how to write, verify and maintain the Camp language reference. It covers sources of authority, terminology, examples and navigation.

- <a id="purpose-audience"></a>[1.1 Purpose and audience](6-01-appendix.md#purpose-audience)
- <a id="scope-language-semantics"></a>[1.2 Scope of the language semantics](6-01-appendix.md#scope-language-semantics)
- <a id="sources-authority"></a>[1.3 Sources of authority](6-01-appendix.md#sources-authority)
- <a id="numbering-filenames-navigation"></a>[1.4 Part and section numbering, filenames and navigation](6-01-appendix.md#numbering-filenames-navigation)
- <a id="terminology-notation"></a>[1.5 Terminology and notation](6-01-appendix.md#terminology-notation)
- <a id="writing-style"></a>[1.6 Writing style](6-01-appendix.md#writing-style)
- <a id="describing-language-requirements"></a>[1.7 Describing language requirements](6-01-appendix.md#describing-language-requirements)
- <a id="implementation-defined-unspecified-behavior"></a>[1.8 Implementation-defined and unspecified behavior](6-01-appendix.md#implementation-defined-unspecified-behavior)
- <a id="code-examples-verification"></a>[1.9 Code examples and verification](6-01-appendix.md#code-examples-verification)
- <a id="anchors-links-rule-ownership"></a>[1.10 Published index anchors, internal reference-style links and ownership of rules](6-01-appendix.md#anchors-links-rule-ownership)
- <a id="handling-conflicting-evidence"></a>[1.11 Handling conflicting evidence](6-01-appendix.md#handling-conflicting-evidence)
- <a id="maintaining-indexes-references"></a>[1.12 Maintaining indexes and references with `node doctool.mjs check` and `node doctool.mjs update`](6-01-appendix.md#maintaining-indexes-references)
