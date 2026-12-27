---
title: "Waystone IR: An Immutable, Interpretable, and AOT-Compilable MIR for C99"
subtitle: "Draft Implementer's Specification"
author: "Design draft prepared from the Waystone IR design discussion"
date: "Draft 0.2 - September 2026"
lang: en-CA
toc: true
toc-depth: 3
numbersections: true
---

# Status and intended audience

This document specifies **Waystone IR**, a compact, typed, register-based medium-level intermediate representation designed to serve three roles at once:

1. the output of a C99 compiler front end;
2. an immutable instruction image that a non-JIT runtime can interpret directly and efficiently; and
3. the input to an ahead-of-time compiler that produces ordinary target-native object files or executables.

The document is intended to be sufficient for independent implementers of:

- a C or C-like front end that emits Waystone IR;
- a verifier, loader, target binder, and interpreter;
- an AOT compiler and native linker integration;
- a debugger and diagnostic toolchain; or
- a target-extension package for modern, legacy, segmented, Harvard, banked, or embedded systems.

This is a design specification, not a ratified language standard. Items marked **required** define the proposed portable contract. Items marked **recommended** describe the expected high-performance implementation. Items marked **optional** are extension points or optimizations that do not alter the canonical Waystone semantics.

# Abstract

Waystone occupies a deliberately unusual point in a compiler pipeline. It is lower than an abstract syntax tree and lower than a source-language semantic graph: C promotions, expression sequencing, lvalue/rvalue conversion, control flow, and most source-level type checking have already been performed. It is nevertheless higher than a conventional virtual-machine ISA: pointer widths, aggregate layout, field offsets, native calling conventions, address-space encodings, near/far pointer representations, and some target-dependent constants may remain unresolved.

A Waystone module contains a fixed-width, 32-bit register instruction stream plus symbolic type, field, function, constant-expression, constraint, initializer, and extension metadata. The instruction bytes are immutable and may be mapped directly from read-only storage. A target binder creates a comparatively small mutable module instance containing type layouts, field access plans, bound constants, switch tables, symbol bindings, extension bindings, and interpreter dispatch selections. It does not normally translate or duplicate the instruction stream.

The interpreter executes the canonical MIR directly. Globally target-dependent operations such as `ADD.INT` are specialized by selecting an appropriate handler once, while per-entity properties such as `offsetof(struct S, member)` are obtained through compact resolved side tables. An AOT compiler performs the same binding and validation, lifts register code into a control-flow graph and SSA form, optimizes it, applies the target ABI, and emits native artifacts.

The design therefore avoids both extremes:

- it does not force native compilation through a fully specified virtual machine with a fixed pointer width and VM ABI; and
- it does not require an interpreter to execute an optimizer-centric SSA language or to allocate a second lowered bytecode image.

# 1. Normative language and notation

The key words **must**, **must not**, **required**, **shall**, **shall not**, **should**, **should not**, **recommended**, **may**, and **optional** are to be interpreted as requirements or recommendations within this design.

C source examples use C99 syntax unless an implementation extension is explicitly shown. The term **target** means the complete binding environment selected for either interpretation or AOT compilation. It includes the data model, object layout rules, pointer models, address spaces, calling conventions, runtime services, and linker-facing symbol model.

The term **semantic profile** means the portion of the C implementation model fixed before or during front-end compilation. The term **target binding** means the later operation that resolves the properties intentionally left symbolic in the Waystone image.

Instruction operands are written as follows:

```text
rN       virtual register N
#N       table or descriptor index N
+N/-N    relative instruction displacement
T        TypeId
F        FieldId
G        GlobalId
C        ConstantId or ConstantExprId
```

Unless stated otherwise, branch offsets are measured in 32-bit instructions and are relative to the instruction following the branch.

# 2. Design goals

Waystone has the following primary goals.

## 2.1 One canonical executable representation

The same immutable module should be usable by an interpreter and by an AOT compiler. Debug PCs, stack traces, coverage information, and source mappings should refer to that same instruction stream.

## 2.2 Efficient interpretation without a JIT

The representation should minimize dispatch count and per-instruction secondary decoding. It uses fixed-width instructions, virtual registers, specialized operations, contiguous call arguments, and optional compare-and-branch forms. The originating bytecode design identified fixed-width decoding and register operands as the central performance choices: fixed-width instructions avoid instruction-length decoding, while register operations perform more useful work per dispatch than a pure operand stack. [R1]

## 2.3 No required code-image translation

A runtime should be able to map the instruction image read-only and execute it directly. Target binding may allocate small metadata tables, but it should not normally allocate, rewrite, or expand every instruction.

## 2.4 Native-quality AOT outcomes

The representation must preserve enough semantic information for a native compiler to apply a target's own pointer representation, aggregate layout, calling convention, object format, address-space rules, and vendor extensions. AOT compilation should not be forced to emulate an unrelated VM ABI.

## 2.5 Support modern, legacy, and embedded C targets

Waystone must represent flat 32- and 64-bit platforms, segmented near/far/huge pointer models, Harvard program/data spaces, banked memories, tagged generic pointers, special placement classes, interrupt functions, and other target-defined C extensions without treating them as opaque annotations.

## 2.6 Late target validation

A module may be structurally valid Waystone IR but impossible to instantiate for a particular target. Examples include a target-dependent array bound that becomes zero, duplicate `case` values after target binding, an unsupported far-pointer conversion, or an object too large for the selected address model. Such failures are first-class binding diagnostics.

## 2.7 Debugging and replaceable functions

The runtime model should support explicit VM frames, reliable stack traces, source-level local and global inspection, checked read-before-write diagnostics, breakpoints, and stable function identities whose current implementation may be replaced without invalidating active frames.

## 2.8 Deterministic verification

Malformed modules must be rejectable without executing them. The verifier must be able to validate instruction boundaries, register and descriptor ranges, static types, control-flow targets, object references, call signatures, extension requirements, and metadata integrity.

# 3. Non-goals

Waystone deliberately does not attempt the following.

## 3.1 It is not a preserved C preprocessor program

Waystone does not retain arbitrary alternative token streams selected by target-dependent preprocessor conditions. All properties visible to preprocessing must either be fixed by the semantic profile or cause the front end to emit a profile-specific module or multiple variants.

## 3.2 It is not an LLVM-style optimizer IR

Waystone is mutable-register code without explicit phi instructions. An AOT compiler is expected to construct a CFG and SSA form internally. The canonical form is optimized for compact direct execution, not for expressing every optimizer invariant in the instruction grammar.

## 3.3 It is not a fixed virtual hardware platform

Waystone does not define one mandatory pointer width, one aggregate layout, one native ABI, one endianness, or one near/far model. A module may fix some of these through its semantic profile, but the representation itself does not require it.

## 3.4 It is not a JIT design

Nothing prevents a separate implementation from compiling functions lazily, but JIT compilation is not needed for conformance and does not shape the core format.

## 3.5 It is not a general constraint solver

The constraint language is a small set of declarative predicates and construct-specific aggregate checks. It is intentionally not an arbitrary Boolean program, theorem prover, or SMT input language.

## 3.6 It is not a memory-safe language

C undefined behaviour, implementation-defined behaviour, unspecified behaviour, object representations, volatile effects, and extension-defined pointer conversions remain relevant. Checked runtimes may diagnose many violations, but the core representation does not turn C into a safe language.

## 3.7 It does not standardize every vendor extension

The core defines semantic extension categories and a binding protocol. Extension families provide namespaced definitions for individual address spaces, pointer flavours, placement classes, calling classes, and intrinsics.

# 4. Architectural overview

The principal pipeline is:

```text
                         immutable Waystone module
                                  |
                    +-------------+-------------+
                    |                           |
              target binder                target binder
                    |                           |
        small runtime instance state      AOT compiler state
                    |                           |
              direct interpreter       CFG -> SSA -> optimize
                                                |
                                       ABI and machine lowering
                                                |
                                         native artifact
```

The front end performs source-language work that should not be repeated by either consumer:

- preprocessing under the selected semantic profile;
- parsing and declaration resolution;
- C type checking and diagnostic rules independent of late target values;
- integer promotions and usual arithmetic conversions;
- lvalue-to-rvalue, array-to-pointer, and function-to-pointer conversions;
- sequence and control-flow construction;
- lowering of expressions to typed virtual-register operations;
- construction of symbolic types, initializers, constant expressions, and constraints; and
- preservation of source-level debug and extension metadata.

The target binder performs work whose answer depends on the selected execution or native environment:

- binding address spaces, pointer flavours, placement classes, and calling classes;
- selecting sizes, alignments, object representations, and access mechanisms;
- laying out structures, unions, arrays, bit-fields, local objects, and globals;
- evaluating late constant-expression DAGs;
- checking late constraints;
- building switch dispatch tables and bit-field access plans;
- resolving imports, stable function slots, globals, and read-only objects;
- materializing target-endian static initializers for interpretation; and
- selecting interpreter handlers or AOT lowering rules.

The interpreter and AOT compiler share those semantic results but use them differently. The interpreter stores them in module-instance side tables. The AOT compiler normally folds them away into native constants, offsets, relocations, sections, instructions, and ABI decisions.

# 5. Why a shared MIR is useful

A shared representation is valuable only if it preserves information that both execution paths need while avoiding commitments that belong solely to the interpreter.

The following are useful shared facts:

- the operation is C signed addition rather than generic bit-vector addition;
- a value is a pointer to `struct Node` in a named address space;
- a memory access denotes field `Node.next`, not merely byte offset 12;
- a call has a C function type and source parameter list;
- a constant denotes `sizeof(pointer-to-ROM-char)`;
- a switch case denotes a symbolic integer constant expression;
- a pointer conversion was implicit, explicit, or extension-provided;
- an object requires a placement class; and
- a function requires a calling class.

The following are not useful canonical commitments when native AOT is a first-class outcome:

- arguments occupy VM register numbers according to a fixed external ABI;
- all pointers are 64-bit integers;
- a structure field is permanently offset 16;
- a far pointer is represented as one particular segment:offset layout;
- aggregate return always uses the interpreter's hidden-result convention; or
- an imported C function uses the host process ABI of the machine that produced the module.

Waystone therefore defines semantic calls, pointer operations, fields, types, and target extensions. The interpreter implements those semantics using its own frames and runtime representation; each AOT backend independently selects the actual native ABI and machine representation.

# 6. Semantic profile and target binding boundary

## 6.1 Semantic profile

Every module declares a **SemanticProfileId**. A profile fixes every implementation property that the front end or preprocessor was allowed to observe. At minimum it specifies:

- `CHAR_BIT`;
- the widths, ranges, signedness rules, and representations of `_Bool`, `char`, `signed char`, `unsigned char`, `short`, `int`, `long`, and `long long`;
- whether plain `char` is signed;
- the floating formats and evaluation rules for `float`, `double`, and `long double`;
- the right-shift rule for negative signed integers, if the profile makes it determinate;
- supported C99 optional features such as complex or imaginary types;
- preprocessor-visible predefined macros and header model;
- implementation-defined enumeration rules not left to target binding; and
- any source-dialect extension families recognized by the front end.

A recommended broadly useful profile fixes ordinary primitive arithmetic types but leaves pointer and aggregate properties late-bound. For example:

```text
CHAR_BIT      = 8
short         = 16-bit two's-complement
int           = 32-bit two's-complement
long          = 64-bit two's-complement
long long     = 64-bit two's-complement
float         = IEEE binary32
double        = IEEE binary64
long double   = profile-defined fext or binary64
pointer size  = late-bound
pointer align = late-bound
aggregate layout = late-bound
native ABI    = late-bound
```

This permits preprocessing of conditions involving `LONG_MAX` while preserving pointer-dependent `sizeof`, `alignof`, and `offsetof` values.

## 6.2 Preprocessor boundary

A conventional C preprocessor runs with a selected implementation environment. If the source tests a macro whose value depends on pointer width, address spaces, or another intentionally late property, one post-preprocessing Waystone body cannot represent both alternatives.

A producer must choose one of the following:

1. fix the property in the semantic profile;
2. emit separate module variants selected before binding; or
3. reject the request for a target-neutral module.

Waystone does not attempt to preserve arbitrary `#if` branches as executable MIR.

## 6.3 Late target properties

Subject to the semantic-profile rule, the following may remain target-defined:

- data and function pointer widths and alignments;
- pointer null representations;
- pointer address spaces and pointer flavours;
- `size_t`, `ptrdiff_t`, `intptr_t`, and `uintptr_t` concrete widths;
- byte order and scalar storage order;
- scalar alignment requirements;
- aggregate and bit-field layout;
- maximum object size and addressable ranges;
- calling conventions and aggregate argument/return classification;
- stack and frame alignment;
- global, TLS, section, bank, overlay, and placement rules;
- code and data memory access instructions;
- symbol decoration and object-file relocations; and
- target-extension conversion rules and runtime helpers.

## 6.4 Binding compatibility

A target may instantiate a module only if it supports the module's semantic profile and every required semantic extension. A target may collapse distinctions when doing so preserves all observable semantics. For example, a flat 64-bit target may map near and far data pointers to the same representation if range, conversion, comparison, null, and access semantics remain correct.

A target must reject a module when it cannot preserve a required semantic distinction. It must not silently erase an address space, pointer flavour, placement requirement, or calling class that affects program behaviour.

# 7. Conformance roles

## 7.1 Producer

A conforming producer emits a structurally valid module whose instructions and metadata satisfy the static typing, control-flow, descriptor, and semantic-profile rules in this specification. It records every target-dependent fact that remains unresolved and emits all required late constraints.

## 7.2 Verifier

A verifier checks the immutable image without relying on trusted pointers or executing module code. Successful structural verification does not imply that the module can bind to every target.

## 7.3 Target binder

A target binder implements one target environment. It binds semantic types and extensions, evaluates constants, completes layouts, checks constraints, resolves symbols, and either returns a ready module instance or a precise binding failure.

## 7.4 Interpreter runtime

A conforming interpreter executes the canonical instruction stream according to the bound semantics. It may use any internal value and memory representation that preserves those semantics.

## 7.5 AOT compiler

A conforming AOT compiler processes the same module under a selected target binding and emits native code whose observable behaviour matches interpreted execution for defined C programs under that target.

# 8. Core semantic entities

A module is composed of indexed immutable entities. The exact binary records are specified later, but the semantic graph includes:

- strings and source files;
- semantic profiles and extension requirements;
- types;
- fields and bit-fields;
- literal constants;
- late constant-expression nodes;
- constraints;
- globals and read-only objects;
- symbolic initializer trees;
- functions and function types;
- function-local register types, local objects, reference tables, callsites, and switches;
- imports and exports; and
- debug scopes, variables, line maps, and location lists.

All canonical cross-references are integer IDs or function-local table indexes. Raw process pointers never appear in the serialized module.

# 9. Type system

Waystone is statically typed. Every virtual register, local object, global, field, function, constant expression, and memory access has a type known to the verifier. Values do not carry dynamic type tags.

## 9.1 Type identity

A `TypeId` identifies a structural or nominal type record. Structure, union, and enumeration tags are nominal identities even when their members happen to match. Qualified and unqualified variants have distinct type records where the distinction affects semantic checks.

The type table is a graph and may contain forward references where C permits incomplete types. The verifier must reject illegal cycles such as a structure containing itself by value.

## 9.2 Primitive semantic types

Recommended core type kinds are:

| Kind | Meaning |
|---|---|
| `void` | no value |
| `b1` | internal canonical Boolean, values 0 and 1 |
| `c_bool` | source `_Bool` object type |
| `c_char`, `c_schar`, `c_uchar` | semantic C character types |
| `c_short`, `c_ushort` | semantic C short integer types |
| `c_int`, `c_uint` | semantic C int types |
| `c_long`, `c_ulong` | semantic C long types |
| `c_llong`, `c_ullong` | semantic C long long types |
| `i8`, `u8` | signed and unsigned 8-bit integers, size 1 byte, C data model alignment |
| `i16`, `u16` | signed and unsigned 16-bit integers, size 2 bytes, C data model alignment |
| `i32`, `u32` | signed and unsigned 32-bit integers, size 4 bytes, C data model alignment |
| `i64`, `u64` | signed and unsigned 64-bit integers, size 8 bytes, C data model alignment |
| `c_size`, `c_ptrdiff`, `c_intptr`, `c_uintptr` | target-sized semantic integer types |
| `nint`, `nuint` | signed and unsigned natural integers with pointer-model width |
| `f32`, `f64`, `fext` | floating semantic classes |
| `stackmark` | opaque dynamic-frame mark |

The target's C data model sets the sizes and alignments of the `c_*` arithmetic types. Exact-width integers have fixed sizes and take the alignment of the corresponding `<stdint.h>` type in the target's C data model. Their `TYPES` primitive byte values are 17 through 24 in the order `i8`, `u8`, `i16`, `u16`, `i32`, `u32`, `i64`, `u64`. Portable C spells them `int8_t` through `uint64_t` from `<stdint.h>`. Target-sized semantic integer types follow the target's pointer model.

### 9.2.1 Bound-width integer types

A bound-width integer is an integer scalar whose primitive the target chooses at binding from an ordered list of arms. It is two type kinds in the `TYPES` section: `BOUND_INT` (kind 6), the type that fields, registers, parameters, return types and array elements name, and `BOUND_ARM` (kind 7), one arm. A `BOUND_INT` record's `relatedType` is the first arm and its other slots are zero. A `BOUND_ARM` record carries a C, natural or exact-width integer primitive in its primitive slot, the next arm in `relatedType` (zero for the last arm) and a type condition (conditions v1, kind 1, owner 0) holding the arm's predicate. The last arm has no condition and is therefore active on every target.

Binding takes the first arm of the list whose condition is active and binds the head as a primitive of that arm's primitive, with that primitive's size, alignment and execution class on the target. Nothing after binding sees a bound-width integer. A list with no active arm is the bind error `BOUND_TYPE_NO_ARM`. An arm is never bound, referenced by a register, field, parameter, return, pointer or array type, or named by more than one list; the verifier reports `BOUND_TYPE_INVALID` for these, for an arm that is neither an integer primitive nor `f32` or `f64`, for a list that mixes integer and floating arms, for a list longer than 16, and for an arm other than the last without a condition. The reference rule of conditions v1 does not apply to the list link: a head never needs its arms active.

A list whose arms are `f32` and `f64` makes the head a bound floating-point type. It is a floating scalar wherever a floating instruction accepts a register, field, parameter or return of type `f32` or `f64` and the instruction's result type does not depend on the width: `FADD`, `FSUB`, `FMUL`, `FDIV`, `FNEG` and `FCMP_*` take heads of one type, `FEXT` and `FTRUNC` convert between a head and any other floating type or head, and `ITOF_*` and `FTOI_*` convert between a head and an integer. The width of a conversion between a head and a fixed floating type is the target's: it extends, truncates or keeps the value, as the bound arm and the fixed type decide. A `LITERAL` constant expression whose type is a bound floating head holds the bits of its value at the lowest precision among all the head's arms, active or not: `f32` bits when some arm is `f32`, `f64` bits when every arm is `f64`. Binding keeps those bits for an `f32` arm and widens them exactly to `f64` bits for an `f64` arm, so the value is rounded once, to the lowest precision, whichever arm the target selects.

A bound-width integer's signedness is the signedness its arms agree on. `LOG` of kind signed or unsigned requires it; the kinds hex and bool accept any list. A list that mixes signed and unsigned arms is not accepted by the instructions that depend on signedness.

### 9.2.2 Bound struct types

A bound struct is a struct whose aggregate the target chooses at binding from an ordered list of arms, as a bound-width integer chooses its primitive. It is two type kinds in the `TYPES` section: `BOUND_STRUCT` (kind 8), the type that fields, registers, parameters, return types, pointers and array elements name, and `BOUND_STRUCT_ARM` (kind 9), one arm. A `BOUND_STRUCT` record's `relatedType` is the first arm and its other slots are zero. A `BOUND_STRUCT_ARM` record names a `STRUCT` type in its `firstField` slot, the next arm in `relatedType` (zero for the last arm) and a type condition (conditions v1, kind 1, owner 0) holding the arm's predicate; its other slots are zero. The last arm has no condition and is therefore active on every target. The struct an arm names is an ordinary struct and may be named elsewhere.

Binding takes the first arm of the list whose condition is active and binds the head as a struct with the size, alignment, execution class and field range of that arm's struct. A field is named through the struct that owns it, so a block that reads or writes a field of one arm through a register typed by the head or a pointer to it holds only where that arm's effective condition holds: its own condition and the negation of every earlier arm's condition (conditions v1, bound struct arms). The verifier proves this and reports `BOUND_ARM_UNPROVEN` otherwise. Nothing after binding sees a bound struct. A list with no active arm is the bind error `BOUND_TYPE_NO_ARM`. An arm is never bound, referenced by a register, field, parameter, return, pointer or array type, or named by more than one list; the verifier reports `BOUND_TYPE_INVALID` for these, for an arm that does not name a struct, for a list longer than 16, and for an arm other than the last without a condition.

`b1` is an internal value type, not an addressable C object type. Comparisons and Boolean conversions produce `b1`. Storing to a `_Bool` object uses conversion to `c_bool` and the target's object representation.

## 9.3 Enumerations

An enumeration type record contains its tag identity and enumerator constant expressions. The semantic profile determines whether the underlying representation is fixed before binding or selected during binding from an allowed set. Enumerator values may be late-bound if they depend on permitted target constants.

When the profile requires each enumerator to be representable as `int`, the producer attaches a `REPRESENTABLE(value, c_int)` constraint. Duplicate enumerator values are permitted by C and are not a uniqueness error.

### 9.3.1 Named types

A named type gives a primitive or pointer type a C name without changing its representation, so a public C header can declare `typedef uint32_t Mode;` and write `Mode` in a parameter, return, field or `Mode *` slot where the module declares an enumeration or integer newtype. It is one `TYPES` record of kind `NAMED` (11): `relatedType` is the named `PRIMITIVE` or `POINTER` type (never another named type), the primitive slot is `NONE`, the `countExpr` slot holds the name as a `StringId`, and `firstField`/`fieldCount` select a run of the optional `NAMED_VALUES` section (kind 41). Each `NAMED_VALUES` record is 16 bytes: the owning named type's ID (4), the constant's name as a `StringId` (4) and its signed 64-bit value (8). The producer chooses both names; the format carries no source-language name.

Every named type is a distinct record, so two enumerations over the same primitive stay distinct, and a named type is the type it names for every rule except its name: a register, field or function slot of a named type verifies and executes as the underlying type. The verifier reports `NAMED_TYPE_INVALID` for a name that is zero, a named type over anything but a primitive or pointer, or an enumerator run that is out of range or owned by another type. Binding settles a named type to a copy of its underlying bound type, so nothing after binding sees it. Only a public header writer reads the record, from the image as it was written, to emit the typedef, a guarded `#define` per enumerator and the name wherever the type is used.

## 9.4 Pointer types

A pointer type is:

```text
PointerType {
    pointee_type: TypeId
    address_space: AddressSpaceId
    pointer_flavour: PointerFlavourId
    qualifiers: const/volatile/restrict-compatible flags
}
```

The address space describes **what storage domain the pointer designates**. The pointer flavour describes **how that pointer is represented and operated upon**. They are separate because a source spelling such as `far` may mean a wider representation within one storage domain, while a spelling such as `rom` may identify a distinct read-only program-memory space.

A data pointer's type record may also carry a spelling for the C writer: that the pointee is written `char`, and that the pointee is `const`. `const` is recorded at every pointer level. Where the pointee is itself a pointer, it qualifies that pointer value and is written after its `*`, as in `char * const *`. A pointee that is a function type carries no `const`. The spelling does not change the runtime representation.

Data pointers and function pointers need not have the same representation. A pointer to a function type can name a code address space and a code-pointer flavour.

The target binding supplies, for each bound pointer type or pointer class:

- value width and object alignment;
- null representation and null test;
- address range and one-past representation rules;
- load/store access class;
- element-address arithmetic;
- comparison and subtraction rules;
- normalization requirements;
- integer-conversion behaviour;
- supported conversions to and from other pointer classes; and
- an interpreter value representation or an AOT lowering rule.

## 9.5 Arrays

An array type contains:

```text
ArrayType {
    element_type: TypeId
    count_kind: fixed | late_constant | incomplete | flexible | runtime_vla
    count: integer | ConstantExprId | VLA descriptor
}
```

A fixed or late-constant complete array count must be greater than zero unless the semantic profile explicitly admits a zero-length extension. An incomplete array is legal only in C contexts that permit it. A flexible array member is represented explicitly and participates in structure layout according to the target rules.

A runtime VLA descriptor identifies the element type and the function-local registers or compiler expressions from which the bound and total byte size are obtained. Runtime VLA bounds are not part of the load-time constant system.

## 9.6 Structures and unions

A structure or union record contains field identities and source order but no canonical byte offsets:

```text
AggregateType {
    kind: struct | union
    tag: StringId
    fields: [FieldId]
    packing_requirement: optional target extension
    alignment_requirement: optional constant expression
}
```

Each ordinary field contains a declared type and qualifiers. Each bit-field additionally contains a width constant expression, optional zero-width status, and the source declaration details needed by the target layout algorithm.

The target binder produces a `BoundAggregateLayout` containing:

- size and alignment;
- each field's byte offset;
- each bit-field's storage unit, bit offset, mask, signed extraction rule, and update plan;
- padding ranges if checked interpretation needs them; and
- whether the type can be represented on the target.

The canonical MIR normally names a field through a `FieldId` or function-local field-access descriptor rather than embedding a byte offset.

## 9.7 Function types

A function type contains:

```text
FunctionType {
    return_type: TypeId
    parameters: [TypeId]
    variadic: bool
    calling_class: CallingClassId
    code_address_space: AddressSpaceId
    code_pointer_flavour: PointerFlavourId
}
```

The calling class is semantic whenever it affects type compatibility, function-pointer calls, register-bank selection, interrupt entry/return, stack cleanup, banking, far calls, or any other observable property. The native argument registers, stack locations, and aggregate classification are not encoded in the canonical function type; those are backend decisions.

## 9.8 Qualified types

`const`, `volatile`, and `restrict` are represented according to their semantic role:

- `const` constrains source modification and can guide placement but does not by itself require a distinct runtime representation;
- `volatile` affects memory-access semantics and must survive to `VLOAD`/`VSTORE` or an equivalent access descriptor;
- `restrict` is represented as alias-scope metadata associated with pointer-producing parameters, objects, and accesses. It has no direct interpreter opcode but is valuable to AOT optimization.

Target-defined semantic qualifiers must use the extension facets in Section 11, not an opaque string list.

## 9.9 Complex and imaginary types

C99 complex values are represented semantically as `complex<f32>`, `complex<f64>`, or `complex<fext>`. The canonical instruction set does not require dedicated complex arithmetic opcodes in version 1.

A producer may lower:

- complex addition and subtraction to component scalar operations;
- multiplication to scalar operations when doing so meets the profile's numerical requirements; and
- division, exceptional cases, transcendental operations, or target-specific extended precision to namespaced intrinsics.

In memory, the target binder defines the object representation. At call boundaries, a function type retains the complex type so the AOT backend can apply the native ABI. The interpreter may store components in two scalar registers internally or in an addressable temporary. Optional C99 imaginary types are represented through a semantic-profile extension.

# 10. Registers, values, and frames

## 10.1 Virtual registers

Each function declares between 0 and 65535 registers. The function record stores the count in two bytes. Register numbers are zero-based, and every register has one static `TypeId` for the entire function version. A register above 255 is named by a register bank prefix (section 20.7); the instruction itself keeps its one-byte operands. A function's parameter count, and the argument count of a callsite, stay below 256.

Registers hold scalar values, pointers, function pointers, `b1`, stack marks, or implementation-defined opaque scalar handles. Aggregate values reside in memory and are manipulated through addresses.

The 255-register limit is an intentional interpreter-oriented compromise. A producer may use typed local spill objects when a function requires more simultaneously live values. An AOT compiler should recognize compiler spill objects and promote them back to SSA where possible.

## 10.2 Register value representation

The canonical MIR does not prescribe an in-memory interpreter `ValueSlot`. A runtime may use:

```c
typedef uint64_t ValueSlot;
```

when all bound scalar and pointer values fit, or a larger union/128-bit slot/opaque-handle representation when required by the selected target. The register's static type determines interpretation.

A flat target may represent ordinary pointers as host addresses; Waystone's interpreter does. A checked or segmented runtime may use a packed object identifier plus offset. Harvard, banked, or tagged generic pointers may use an opaque target-specific value. The only requirement is preservation of the bound pointer semantics.

## 10.3 Per-invocation register banks

Every function invocation receives a distinct register bank. There is no Waystone caller-saved or callee-saved register convention. All caller registers remain preserved because the caller frame remains live while the callee executes; only the call's designated result location changes.

A recommended frame is conceptually:

```c
struct Frame {
    FunctionVersion *version;
    uint32_t pc;
    uint32_t call_pc;
    struct Frame *caller;

    uint32_t register_base;
    uint8_t result_register;
    VMAddress aggregate_result_destination;

    VMAddress fixed_local_base;
    VMAddress dynamic_stack_base;
    VMAddress dynamic_stack_top;

    /* Optional checked/debug state. */
    uint64_t register_initialized[4];
};
```

A high-performance runtime should allocate register banks and frame records from contiguous VM stacks rather than performing one heap allocation per call.

## 10.4 Parameters

The callee's source parameters occupy `r0` through `r(n-1)` in declaration order. Scalar arguments are copied as values. An aggregate parameter is represented to the callee by an address to a callee-owned by-value copy, preserving C parameter-object semantics without consuming a variable number of registers.

The canonical parameter-register convention is internal to interpreted Waystone execution. An AOT backend is not required to retain it and normally maps source parameters directly to the target ABI.

## 10.5 Indeterminate register state

A register may be marked indeterminate by `UNDEF`, function entry, or lifetime transitions. Reading an indeterminate scalar where C does not permit it is undefined behaviour. A normal interpreter may avoid tracking this state; a checked interpreter uses a per-frame initialization bitmap and traps with a source diagnostic.

Bytewise copying of object representations, including indeterminate padding, is handled in memory and does not require treating each byte as a typed register value.

# 11. Object and memory model

## 11.1 Objects and lvalues

Waystone lowers an lvalue to an address or symbolic object reference. Addressable objects include:

- globals and static locals;
- read-only string and constant objects;
- fixed local objects;
- compiler spill objects;
- aggregate parameter copies;
- dynamic VLA and `alloca` objects; and
- runtime heap objects obtained through library or intrinsic calls.

Loads and stores carry enough static type and access information to preserve alignment, object representation, address-space, volatile, and alias semantics.

## 11.2 Byte-addressed storage

Within each address space, ordinary object storage is byte-addressed according to the target's `CHAR_BIT` and access rules. In the Waystone interpreter an object pointer is a host address, and interpreted code and native code share one address space. Typed loads and stores apply the target's byte order, alignment, scalar representation, and special-memory access mechanism.

## 11.3 Pointer abstract value

Semantically, an object pointer identifies:

```text
(address space, pointer flavour, storage object/subobject, offset, one-past state)
```

A target may encode this as a flat numeric address, segment:offset pair, bank plus offset, tagged generic pointer, capability, or runtime handle. This abstract interpretation is important for checked execution and for preserving C pointer arithmetic and comparison rules across non-flat targets.

Pointer addition is in units of the pointed-to type. Pointer subtraction produces an element count and is defined only for appropriate pointers into the same array object or one past it. Relational comparisons are valid where the C semantic profile permits them. Outside the defined domain, behaviour is undefined even if a physical target happens to provide a numeric ordering.

## 11.4 Effective type, aliasing, and alignment

A memory access descriptor may carry:

- the accessed C type;
- known alignment;
- a type-based alias class;
- restrict/alias-scope identity;
- volatile status;
- atomicity or extension-specific flags, if supported; and
- source location for diagnostics.

The interpreter may ignore optimization-only alias metadata, but a checked interpreter may validate alignment and object bounds. The AOT compiler should preserve this information as target optimizer metadata.

## 11.5 Padding and object copies

`OBJECT.COPY` copies one complete object representation according to a type and may use target-specialized small copies. `MEMCPY` and `MEMMOVE` copy raw bytes, including padding and indeterminate bytes, without treating their source as a typed read.

A checked runtime that tracks initialization shadow state must copy shadow bits with `OBJECT.COPY`, `MEMCPY`, and `MEMMOVE`. `MEMSET` marks all written bytes initialized.

## 11.6 Volatile accesses

A volatile access is represented explicitly by `VLOAD` or `VSTORE`, or by an access descriptor whose opcode is guaranteed to retain volatile semantics. The interpreter must perform exactly the required access through the bound address-space mechanism. The AOT compiler must emit a volatile operation and preserve source-required ordering.

## 11.7 Trap representations and invalid values

A target binding may declare scalar trap representations or invalid pointer encodings. Reading such a representation through a typed load has the C-defined or implementation-defined consequence for the semantic profile. A checked interpreter should diagnose it; an optimizing AOT compiler may use the corresponding undefined-behaviour assumption.

# 12. Target-defined semantic extensions

Waystone defines four first-class extensibility categories. They must not be replaced by opaque attributes when they can affect type identity, layout, conversions, accesses, or calls.

## 12.1 Address spaces

An `AddressSpaceId` answers: **what storage domain does a pointer designate?**

Examples include:

```text
core:data
core:code
avr:flash
avr:memx
8051:data
8051:idata
8051:xdata
8051:pdata
8051:code
pic:rom
pic:eeprom
```

An address-space binding provides read/write permissions, address range, access operations, pointer compatibility, and code-generation rules.

## 12.2 Pointer flavours

A `PointerFlavourId` answers: **how is a pointer represented, normalized, compared, and advanced?**

Examples include:

```text
core:default
openwatcom-x86:near
openwatcom-x86:far
openwatcom-x86:huge
8051:generic-tagged
msp430:large
```

Near and far pointers may designate the same conceptual data space but use different widths, ranges, and conversions. Huge pointers may require normalization after arithmetic so equivalent addresses compare consistently.

## 12.3 Placement classes

A `PlacementClassId` answers: **where must this object or function itself be allocated?**

Examples include:

```text
core:default
pic:near-data
pic:eeprom-object
pic:persistent
8051:overlay
banked:bank3
section:.boot
```

Placement is distinct from pointer target type. A pointer object may reside in ordinary RAM while designating ROM; conversely, an ordinary integer object may itself be placed in near RAM or EEPROM.

## 12.4 Calling classes

A `CallingClassId` answers: **what semantic call, entry, return, stack, banking, or interrupt discipline applies to this function type?**

Examples include:

```text
core:default
x86:cdecl
x86:pascal
x86:far-call
8051:using-register-bank-2
embedded:interrupt
banked:call-gate
```

A calling class belongs to a function type whenever it affects compatibility or indirect calls. Pure implementation hints that do not affect observable behaviour may remain non-semantic attributes.

## 12.5 Namespacing and versioning

Every extension identifier consists of:

```text
namespace
name
semantic version or compatibility range
category
required capability flags
```

The source spelling is preserved for diagnostics but is not the semantic identity. The same token `far` can have different meanings in different compiler families or architectures.

## 12.6 Target binding contract

For each required extension entity, the target must return one of:

- **native binding**: implemented directly by the target;
- **collapsed binding**: mapped to a core class with proven equivalent semantics;
- **helper binding**: implemented through runtime helpers or special access operations; or
- **unsupported**: binding fails.

A binding record may specify:

```text
size and alignment
value representation
null representation
load/store handler family
arithmetic and normalization handler family
comparison rules
implicit and explicit conversion matrix
object placement allocator/section
function prologue/epilogue and call lowering
AOT machine instruction or helper lowering
```

## 12.7 Pointer conversion descriptors

Every conversion whose legality or implementation can depend on target extensions uses a conversion descriptor. It records:

```text
source pointer type
destination pointer type
conversion origin: implicit | explicit_cast | integer_roundtrip | extension
required diagnostics already issued by front end
source location
```

The target binds the descriptor to one of:

- identity;
- representation-preserving retag;
- widening;
- narrowing with profile-defined truncation;
- checked narrowing;
- normalization;
- runtime helper;
- null-only conversion; or
- forbidden.

An unsupported or forbidden conversion is a target-binding failure if the instruction is reachable in the module's semantic body. A future optional variant mechanism may allow target-bound dead sections to be discarded before this check, but version 1 treats all referenced semantic entities as binding requirements.

# 13. Functions, symbols, and replacement

## 13.1 Stable function identity

Calls and function pointers refer to stable `FunctionSlot` identities rather than directly to one code version:

```c
struct FunctionSlot {
    SymbolId symbol;
    _Atomic(FunctionVersion *) current;
};
```

An active frame retains the exact `FunctionVersion` that supplied its code and debug metadata. Replacing the slot's current version affects new calls but not frames already executing. This follows the stable-function-indirection approach in the originating bytecode design. [R1]

## 13.2 Global identity

A global symbol similarly resolves through a stable `GlobalSlot` or link binding containing its current storage address, type, size, placement, visibility, and module identity. This supports debugger lookup, relocation, module replacement, and targets where placement is not a flat address.

A global may be flagged read-only: no code stores to it, and its storage holds its initial value for the life of the
image, so an implementation may place it in read-only memory. The `GLOBALS` record then has a flags word whose bit 0 is
that flag (see [container-v1.md](container-v1.md)). Its initializer, if it has one, gives the whole value, as every
global's static initializer does (section 15); `STORE.GLOBAL` to it is invalid. A store through an address computed from
a read-only global is undefined; the verifier does not detect it.

## 13.3 Imports and exports

Imports name a symbol, kind, semantic type, extension requirements, linkage, and optional version. A runtime import may bind to:

- another interpreted function or global;
- an AOT-compiled implementation;
- a native library thunk;
- a runtime intrinsic; or
- a target-provided device or firmware symbol.

Exports expose stable function/global identities. AOT output maps them to the native object format and may generate wrappers when the external ABI differs from internal optimized calling conventions.

A global that a `WIR_MODULE` import names is the storage of the provider's global of that link name: the importing module declares a global of the same shape without an initializer, and a loaded program holds one instance of the storage, in the provider. An import that names no export, an export of another kind, or a global of another shape fails the link before any initializer runs (`MISSING_IMPORT`, `IMPORT_TYPE_MISMATCH`). The imported global is flagged read-only exactly when the export is; any other pairing is a global of another shape.

A global that a `NATIVE_LIBRARY` import of kind `SYMBOL_GLOBAL` names is a data symbol of that library, such as a C `extern int counter;`: the importing module declares a global of the symbol's type without an initializer, and reads, writes and address-of use the symbol's own storage. The record names the library and the symbol; its calling convention is `CDECL` and its flags are zero. The verifier refuses an initializer, a missing library name or entry name, and any other convention or flag (format 0.8).

A native build for Windows reads the exports of the selected shared libraries to declare such a global. A symbol one of them exports is declared `dllimport`; any other is a plain external declaration, which binds a static library's data. When a selected shared library and a static library on the link both define the symbol, the shared library's definition is the one bound. The declaration follows the libraries selected for the build that compiles it: a static library that itself refers to a shared library's data needs that shared library given to its own build.

## 13.4 Native and interpreted interoperation

Mixed execution uses typed thunks at the boundary. A thunk marshals Waystone semantic arguments and results to the selected native ABI or vice versa. The function slot remains stable regardless of whether its current implementation is interpreted, AOT-compiled, or native-imported.

## 13.5 ABI bridge descriptors

Waystone should not require a general "naked function" facility in source-level
Camp or in ordinary portable WIR. Native boundary code that needs a special
prologue, callback entry, hidden return pointer handling, register capture, or
ABI-specific argument classification is represented as an **ABI bridge
descriptor** plus ordinary semantic code.

An ABI bridge descriptor records the intent and shape of a native boundary:

- bridge kind, such as import thunk, export wrapper, callback entry, or runtime
  dispatch bridge;
- selected calling class or native ABI family;
- semantic function/global slot;
- native parameter and return classifications;
- aggregate, floating-point, vector, pointer, and hidden-result handling
  requirements;
- trap/error policy when control crosses a native frame; and
- target feature requirements.

Interpreters may satisfy a descriptor with a precompiled catalog of entry
stubs, with artifact-specific generated helper sources, or by rejecting the
module for the selected runtime artifact. AOT compilers lower the same
descriptor to native assembly, object records, relocations, wrapper symbols, or
target-specific interworking stubs.

The canonical module stores no host process pointers, generated machine code, or
resolved native library handles. It stores enough semantic and ABI information
for a target package, interpreter artifact, package tool, or AOT backend to
decide whether the bridge can be supplied and to produce precise diagnostics
when it cannot.

# 14. Constant system

Waystone distinguishes values known by the producer from values known only when a target is selected.

## 14.1 Literal constants

Literal constants are fully determined by the semantic profile and stored in the immutable constant pool. They include:

- integer values with semantic types;
- floating values in a canonical serialized representation;
- byte strings and string-literal object data;
- null-independent bit patterns used for object representation; and
- compiler-generated exact-width constants.

`LOAD.K` loads such a value.

## 14.2 Bound constants

A bound constant denotes a pure target-dependent expression such as:

```text
sizeof(pointer type)
alignof(struct S)
offsetof(struct S, field)
bit-width(pointer flavour)
sizeof(target-sized integer)
number of elements derived from target layout
```

The canonical module stores the expression, not its eventual numeric result. The target binder evaluates it into a mutable `bound_constants[]` table. `LOAD.BC` loads the already evaluated value.

## 14.3 Link constants

A link constant is a relocatable symbolic value such as:

```text
address(global) + addend
address(function)
address(rodata object) + addend
address(field within static object)
```

The interpreter resolves it to a bound VM address or function-slot value. The AOT compiler emits or resolves the corresponding native relocation.

## 14.4 Constant-expression DAG

Late constants are represented as a typed, side-effect-free directed acyclic graph. The required node classes are:

| Node | Operands | Semantics |
|---|---|---|
| `LITERAL` | typed literal | immutable scalar value |
| `SIZEOF` | `TypeId` | bound object size in target bytes |
| `ALIGNOF` | `TypeId` | bound required alignment |
| `OFFSETOF` | `FieldId` | bound byte offset within containing aggregate |
| `BITWIDTH` | `TypeId` | value width in bits |
| `PREDICATE` | predicate ID | 1 when the predicate of the image's predicate pool holds on the bound target, else 0 (`b1`) |
| `SPECWIDTH` | image string | width in bytes the bound target gives the type specifier of that name; the natural width (pointer size) when the target lists none |
| `ADDRESS`, `FUNCTION_ADDRESS` | | retired kinds 9 and 10; a verifier rejects them |
| `INIT_STORE`, `INIT_GLOBAL_ADDRESS`, `INIT_FUNCTION_ADDRESS` | value node or entity identity, destination path | typed initializer step that stores a value, a global's address or a function's address in the destination its path names |
| `INIT_FIELD`, `INIT_ELEMENT` | field; index node and element type | typed source or destination path node: a field or an array element of the object the outer path names |
| `INIT_SOURCE_ADDRESS` | root global, source path, reached type | descriptor of an object inside static storage, not a scalar value |
| `INIT_GLOBAL_SUBOBJECT_ADDRESS` | source descriptor, destination path, next step | stores the address of the source object into the separate destination |
| `ADD`, `SUB`, `MUL` | two integer nodes | typed arithmetic |
| `SDIV`, `UDIV`, `SREM`, `UREM` | two nodes | typed division/remainder |
| `AND`, `OR`, `XOR`, `NOT` | integer nodes | bitwise operation |
| `SHL`, `SHR_S`, `SHR_U` | integer nodes | typed shift |
| `NEG` | integer node | typed negation |
| `EQ`, `NE`, `LT_S`, `LE_S`, `LT_U`, `LE_U` | two nodes | `b1` comparison |
| `LAND`, `LOR`, `LNOT` | Boolean nodes | pure logical operation |
| `SELECT` | condition, true, false | pure conditional value |
| `CONVERT` | value, destination type | semantic constant conversion |
| `PTR_ADD` | link value, element count | relocatable pointer arithmetic |

Kinds 9 and 10 (`ADDRESS` and `FUNCTION_ADDRESS`) were address steps whose byte offset a producer stated as a node. A verifier rejects both with `INITIALIZER_KIND_INVALID`: the typed steps of section 15 replace them.

`SPECWIDTH` (const-expr kind 38) is a late constant with no operand but a name: its data field holds the string ID of a type specifier such as `_far`, and its value is the number of bytes the bound target gives data under that specifier. A target that lists no width for the name gives it the natural width. It exists so that a constraint can state the width range a producer assumed for a specifier, the way `SIZEOF` of `nint` states the natural-width range; a verifier rejects a name that is not a string of the image. The kind is an additive extension of the constant-expression record: images that never use it are unchanged.

`PREDICATE` (const-expr kind 39) is a late constant with no operand but a predicate: its data field holds a nonzero ID of the image's predicate pool (section `PREDICATES`), and its value is 1 when the predicate holds under the fact assignment of the bound target, else 0, typed `b1`. A fact the target does not declare is the bind error `PREDICATE_UNKNOWN_FACT`, never false (the rule that conditions follow). It combines with `SELECT`, whose condition is any node, so a producer writes `configured(F) ? a : b` as `SELECT(PREDICATE(p), a, b)` and the target, not the producer, chooses the arm; every node of the table is evaluated, so both arms must evaluate. The predicate pool is read for this kind even when no entity of the image is conditioned. A verifier rejects a zero or out-of-range predicate ID and an image with no pool. The kind is an additive extension of the constant-expression record: images that never use it are unchanged. A conditioned image has no semantic `.wirs` text, so the lossless form carries the kind.

`INIT_STORE`, `INIT_GLOBAL_ADDRESS` and `INIT_FUNCTION_ADDRESS` (const-expr kinds 35, 36 and 37) are the typed initializer steps, and `INIT_FIELD` and `INIT_ELEMENT` (kinds 40 and 41) are the nodes of the destination paths they name. Section 15 defines them; the table above lists their operands. They are valid only in a global's initializer. The kinds are an additive extension of the constant-expression record: images that never use them are unchanged.

The graph must be acyclic. Nodes are memoized during binding. Evaluation must use the semantic type's rules and detect division by zero, invalid shifts, overflow where the operation has a no-overflow contract, unrepresentable conversions, missing layouts, and unresolved symbols.

AOT compilation evaluates the same graph and normally folds results into immediate operands, offsets, data bytes, or relocations.

## 14.5 Why constants are not startup MIR

The constant-expression language is intentionally separate from executable MIR because it is guaranteed pure, memoizable, dependency-transparent, and available before frames or ordinary runtime execution exist. It can be evaluated lazily or eagerly, serialized in a binding cache, and folded by an AOT compiler without control-flow analysis.

## 14.6 Bound branch destinations

A target-dependent condition that is constant for the module instance may be represented by a `BR.BOUND` descriptor. Binding evaluates the condition and stores the selected instruction target. Interpretation performs one prebound unconditional branch; AOT compilation removes the untaken path.

# 15. Static initializers

Every global has a static initial value. No code runs to set it up: the interpreter materializes it before the first instruction, and a native emitter writes it as the object's own initial data. A global's initializer is one of:

- none: the zero object, which is the target's semantic zero for each field, never an assumption that all bits zero is valid for every pointer class;
- one constant expression: the value of a scalar global, a `LITERAL` of the global's type or, for an integer or `b1` global, a late constant;
- `BYTES`: the bytes of a read-only datum for a global that is a fixed array of fixed-width integer units, the string-to-array initializer; or
- a chain of typed steps over the zero object.

A typed step is `INIT_STORE` (a constant value), `INIT_GLOBAL_ADDRESS` (the address of a global) or `INIT_FUNCTION_ADDRESS` (the address of a defined or imported function), and each names its destination. The `type` slot of a step is the destination's type, the `data` slot its value node or target entity, the `right` slot the destination path (zero: the whole global), and the `left` slot the next step; the first step of the chain is the initializer. A path is a chain of nodes from the global inward, each an `INIT_FIELD` (the `data` slot holds the field; a struct or union global or an object inside it) or an `INIT_ELEMENT` (the `data` slot holds the index node, the `type` slot the element type; an array), and the outer path is the node's `left` slot. A producer never states a byte offset: the binder evaluates a path to `OFFSETOF` of each field and `SIZEOF` of each element type times its index, so one image places the same value correctly on every target.

A verifier checks each step against the object it reaches. A path must walk a field of the struct or union it has reached (or of the bound arm the target chooses) and an element of an array whose element type it names. A store's value must be a `LITERAL` of the destination's type, or a late integer constant for an integer or `b1` destination, and the destination must be a primitive or a pointer. An address step needs a pointer destination of the stored pointer type, and an address of a global of another type keeps the producer's explicit pointer conversion in that type. Failures are `INITIALIZER_PATH_INVALID`, `INITIALIZER_TYPE_MISMATCH` and `INITIALIZER_KIND_INVALID` (a retired kind, `BYTES` beside a step, or a chain that does not end).

Format 0.9 also represents an address inside a global, without confusing its source with the destination receiving
the pointer. `INIT_SOURCE_ADDRESS` (kind 42) is a descriptor: `data` names the root global, `left` is its typed
field/element path (zero: the root), `type` is the reached object's type, and `right` is zero. It is not a scalar
constant or an initializer step. `INIT_GLOBAL_SUBOBJECT_ADDRESS` (kind 43) is the step: `data` names that descriptor,
`type` is the stored pointer type, `right` is the separate destination path, and `left` is the next step.
Both retain the 24-byte constant-expression record. The verifier resolves each path from its own root and checks
the descriptor's reached type. Binding requires every source field to be active and every source index to name an
element within its bound array, then computes the source offset from the selected layout. The runtime adds that
offset only after all globals have storage. Portable C writes the corresponding static `&global.field[index]`
expression; it never adds initialization code. Whole-global address steps remain valid. Camp accepts nested fields
and constant fixed-array indices rooted in static storage; reads through a pointer and calls are not source paths.

The Camp front ends emit only the subset C99 allows in a static initializer: constants, addresses of objects and functions, and no calls or reads of variables. A target that cannot express a supported initializer statically (a data address that is not a link-time constant, for example) reports a target-specific diagnostic and does not fall back to start-up code.

After type layout and constraints are complete, the interpreter binder allocates the target object and materializes its exact target-endian representation. BSS-equivalent zero initialization uses the target's semantic zero for each object, not an assumption that all-bits-zero is valid for every pointer class.

The AOT compiler materializes equivalent native data, zero-fill sections, and relocations.

# 16. Constraint language and late validation

## 16.1 Purpose

A late constant can affect not only a value but whether a declaration or construct is legal for the selected target. Waystone records those unresolved requirements declaratively and checks them during target binding.

Constraints are attached to the semantic object they validate and carry source locations and diagnostic text IDs. They are not executable control flow.

The locations are written into the image, in the `CONSTRAINT_ORIGINS` section: one 20-byte record per constraint that has one, in ascending constraint order, holding the constraint ID, the string ID of the source file, the line, the column, and the string ID of the message (zero for none). A binding failure of a constraint names the constraint in its record location (section `CONSTRAINTS`, record number the constraint ID), so a consumer holding only the image reports the source of the failure; nothing comes from the producer's memory.

## 16.2 Evaluation requirement

Every referenced constant-expression node has the implicit constraint:

```text
EVALUATES(expr)
```

Binding fails if evaluation encounters an unresolved dependency, invalid operation, prohibited overflow, division by zero, invalid shift, unrepresentable conversion, or target property that cannot be supplied.

## 16.3 Scalar predicates

The core scalar predicates are:

```text
EQ(a, b)       NE(a, b)
LT(a, b)       LE(a, b)
GT(a, b)       GE(a, b)
POSITIVE(a)    NONZERO(a)
IN_RANGE(a, low, high)
REPRESENTABLE(a, TypeId)
```

Operands may be literals or late expressions. Comparisons are performed after the specified semantic conversions.

## 16.4 Aggregate predicates

The core aggregate predicates are:

```text
UNIQUE_AFTER_CONVERSION(expression_list, TypeId)
INDEX_IN(index_expr, ArrayTypeId)
TYPE_COMPATIBLE(TypeId, TypeId)
INITIALIZER_VALID(InitializerId, TypeId)
```

`UNIQUE_AFTER_CONVERSION` is used for switch cases. It is not expanded into pairwise inequality constraints. The binder evaluates each case, converts it to the promoted controlling type, and inserts it into a set. A duplicate produces one binding error and identifies both source labels.

`INDEX_IN` validates an array designator after both index and array count are bound.

`TYPE_COMPATIBLE` handles declarations from one or more translation units whose late array bounds, pointer facets, calling classes, or extension properties must agree.

`INITIALIZER_VALID` checks that a symbolic initializer selects valid subobjects, satisfies union/member rules, and fits the bound object layout.

## 16.5 Structural target predicates

Some requirements are best expressed as target operations rather than arithmetic formulas:

```text
LAYOUTABLE(TypeId)
OBJECT_SIZE_REPRESENTABLE(TypeId or ObjectId)
QUALIFIER_SUPPORTED(ExtensionSemanticId)
CONVERSION_SUPPORTED(ConversionDescriptorId)
CALLING_CLASS_SUPPORTED(CallingClassId)
PLACEMENT_SUPPORTED(PlacementClassId)
```

These let the target report specific failures without exposing its entire layout algorithm as a constraint expression.

## 16.6 Common C binding failures

The following are canonical examples.

### Target-dependent array bound

```c
const char a[sizeof(void *) - 4];
```

The array type contains count expression `C = sizeof(void*) - 4` and `POSITIVE(C)`. It binds on a model where the result is positive and fails where it is zero or negative.

### Bit-field width

A named bit-field has:

```text
POSITIVE(width)
LE(width, BITWIDTH(declared_type))
```

An unnamed bit-field may permit zero and uses `GE(width, 0)` instead.

### Enumeration representability

When required by the semantic profile:

```text
REPRESENTABLE(enumerator_value, c_int)
```

### Duplicate switch cases

A switch descriptor contains all case expressions and one:

```text
UNIQUE_AFTER_CONVERSION(cases, promoted_control_type)
```

The same algorithm handles 2 cases or 20,000 cases without a quadratic constraint encoding.

### Designated initializer index

```text
INDEX_IN(index_expression, destination_array_type)
```

### Cross-declaration compatibility

```c
extern int x[sizeof(void *)];
extern int x[8];
```

The merged symbol attaches `TYPE_COMPATIBLE(type1, type2)` and may bind only where the array counts agree.

### Unsupported semantic extension

A module containing a conversion from a near pointer to a far pointer attaches or references `CONVERSION_SUPPORTED`. A target that neither implements nor faithfully collapses the classes rejects the module.

### Unrepresentable layout

An array count can be positive yet produce an object too large for the address model. `OBJECT_SIZE_REPRESENTABLE` catches this after recursive layout.

## 16.7 Constraint processing order

A recommended binder performs:

```text
1. structural image verification
2. semantic-profile compatibility
3. extension discovery and binding
4. primitive and pointer class binding
5. recursive type and bit-field layout
6. constant-expression evaluation
7. scalar and aggregate constraint checking
8. switch and initializer finalization
9. object placement and allocation
10. symbol and import resolution
```

The implementation may use lazy graph evaluation, but externally visible diagnostics should be deterministic for a given module and target.

## 16.8 No arbitrary constraint programs

The core language intentionally omits arbitrary loops, memory reads, user calls, or unrestricted Boolean composition. New constraints should normally be added as a semantically named predicate with a verifier schema and deterministic binder algorithm.

## 16.9 Module requirements

A module may carry a requirement on the facts of the target that bind it, as a condition attachment of the `MODULE_REQUIREMENT` domain (conditions v1, module requirements). Entity one is the requirement of the whole module and each later entity is one contribution to it; the record's description names the requirement or the source position of the use that needs the contribution. Binding evaluates every record and rejects the image with `MODULE_REQUIREMENT_UNSATISFIED` when one is false, naming the module, the requirement and each false contribution. A module with no requirement carries no such record, so images that never use the domain are unchanged. The check is made at binding, not when the module is built, so one image binds under every set of facts that satisfies it.

# 17. Module container format

## 17.1 General rules

A Waystone module is a position-independent, immutable binary container. The code and metadata sections may be memory-mapped read-only. Mutable target-binding state is allocated separately and never written into the canonical image.

All multi-byte integers in metadata use little-endian encoding. The instruction stream itself is byte-defined as `[opcode, A, B, C]` and therefore has the same interpretation on every host regardless of native endianness.

Every offset and size in the container is bounds-checked before use. No serialized record contains a native pointer.

## 17.2 Header

A recommended header is:

```c
struct WaystoneHeader {
    uint8_t  magic[8];          /* "WSTN\r\n\x1a\n" */
    uint16_t format_major;
    uint16_t format_minor;
    uint32_t header_size;
    uint32_t flags;

    uint64_t file_size;
    uint64_t section_dir_offset;
    uint32_t section_count;
    uint32_t semantic_profile_id;

    uint8_t  module_uuid[16];
    uint8_t  content_hash[32];
};
```

The content hash should cover every immutable section except the hash field itself. It may be used as part of a persistent target-binding cache key.

## 17.3 Section directory

Each section directory entry contains:

```c
struct WaystoneSection {
    uint32_t kind;
    uint32_t flags;
    uint64_t offset;
    uint64_t byte_size;
    uint32_t entry_count;
    uint32_t entry_size;    /* zero for variable records */
    uint32_t alignment;
    uint32_t reserved;
};
```

Sections must not overlap unless a future format explicitly defines an aliasing section. Required unknown sections cause failure. Optional unknown sections may be ignored if their flags say they do not alter semantics.

## 17.4 Standard sections

The recommended version 1 section set is:

| Section | Contents |
|---|---|
| `STRINGS` | UTF-8 names and diagnostic text |
| `FILES` | source file paths relative to the project root, and a reserved checksum slot (see [origins-v1.md](origins-v1.md)) |
| `SEMANTIC_PROFILE` | fixed C implementation properties |
| `EXTENSIONS` | required and optional semantic extension entities |
| `TYPES` | type graph |
| `FIELDS` | fields and bit-fields |
| `CONST_LITERALS` | immutable typed constants |
| `CONST_EXPR` | pure late constant DAG |
| `CONSTRAINTS` | late validation predicates |
| `RODATA` | immutable byte objects and string data |
| `GLOBALS` | global/static object declarations |
| `INITIALIZERS` | symbolic initializer trees |
| `FUNCTIONS` | function and version records |
| `REG_TYPES` | per-function register type vectors |
| `LOCAL_OBJECTS` | fixed locals, spills, parameter copies |
| `REF_TABLES` | function-local compact references |
| `CALLSITES` | direct/indirect/intrinsic call descriptors |
| `SWITCHES` | symbolic switch descriptors |
| `CODE` | 32-bit instruction stream |
| `IMPORTS` | unresolved external symbols |
| `EXPORTS` | externally visible symbols |
| `DEBUG_LINES` | PC to source mappings |
| `DEBUG_SCOPES` | lexical scopes and variables |
| `DEBUG_LOCATIONS` | variable location lists |
| `FEATURES` | required format and semantic feature bits |
| `CONSTRAINT_ORIGINS` | source file, line, column and message of each late constraint that has one |

A producer may omit empty optional sections.

## 17.5 IDs and indexes

Global IDs are unsigned 32-bit indexes into module sections unless a future large-module feature selects 64-bit IDs. ID zero may be reserved as `none` for entity kinds where a nullable reference is useful.

The hot instruction encoding uses 8- and 16-bit function-local reference indexes. Each function therefore has compact local tables that map small indexes to global `TypeId`, `FieldId`, `GlobalId`, conversion descriptors, memory-access descriptors, and other entities.

The verifier checks that each instruction's index addresses the table kind required by its opcode.

## 17.6 Function record

A function record contains at least:

```c
struct WaystoneFunction {
    FunctionId identity;
    TypeId function_type;
    uint32_t flags;

    uint32_t code_first;
    uint32_t code_count;

    uint16_t register_count;
    uint8_t parameter_count;
    uint8_t reserved;

    uint32_t reg_type_first;
    uint32_t local_object_first;   // offset 28: row index of the function's first local object
    uint32_t local_object_count;   // offset 32: at most 65535

    uint32_t ref_table_set;
    uint32_t callsite_first;
    uint32_t callsite_count;
    uint32_t switch_first;
    uint32_t switch_count;

    DebugFunctionId debug_info;
};
```

The `LOCAL_OBJECTS` rows of one function are consecutive: the record's `local_object_first` is the zero-based row of its first local object and `local_object_count` the number of rows it owns. The `LocalObjectId` in each row, and the `Bx` operand of `ADDR.LOCAL`, `LOAD.LOCAL`, `STORE.LOCAL` and `OBJECT.ZERO`, is the object's number within its function, counted from one, so two functions both have a local object 1 and a module can have more than 65535 local objects in all. A function with more than 65535 cannot be numbered. The verifier checks that each function's rows are in range, name the function and are numbered from one, and that every local operand is between 1 and the function's count.

A `FunctionVersion` at runtime points to this immutable record plus its bound side tables and any replacement generation metadata.

## 17.7 Function-local reference tables

A function may contain compact tables for:

```text
literal constants
bound constants
types
fields
field accesses
memory accesses
globals
rodata objects
functions
pointer conversions
bit-field accesses
local objects
intrinsics
```

An 8-bit table supports the common compact form. A 16-bit wide descriptor form exists for functions that reference more than 255 entities of a given hot category. A wide descriptor record is 20 bytes and holds its three register operands as 16-bit values.

## 17.8 Callsites

A callsite descriptor contains:

```text
kind: direct | indirect | intrinsic
target FunctionId or IntrinsicId for non-indirect calls
function type
argument count
variadic argument semantic types
return classification: void | scalar | aggregate
source location
required calling/extension metadata
```

Arguments are located contiguously beginning after the call-base register. The descriptor, rather than the opcode, holds details that would otherwise require variable-length instructions.

## 17.9 Switch descriptors

A switch descriptor contains:

```text
control semantic type
promoted comparison type
default target
list of (literal-or-ConstantExprId, target)
source locations
```

Binding evaluates values, performs the uniqueness check, and selects a runtime representation such as a dense table, sorted vector, perfect hash, or linear list. The canonical descriptor remains unchanged.

## 17.10 Debug records

Debug metadata is out of line and may be stripped. It includes:

- delta-compressed PC to file/line/column mappings;
- statement and lexical-scope IDs;
- local and parameter names/types;
- variable location lists;
- inline-origin records if a producer performs source-level inlining;
- macro/source provenance optionally; and
- exact function-version identity.

The originating bytecode design likewise recommends side tables rather than embedding debug records in the normal instruction stream. [R1]

# 18. Mutable module-instance state

A bound interpreter instance contains only target-dependent or process-dependent state. A recommended organization is:

```c
struct ModuleInstance {
    const WaystoneModuleImage *image;
    const TargetBinding *target;

    BoundType        *types;
    BoundField       *fields;
    BoundConstant    *constants;
    BoundSwitch      *switches;
    BoundAccess      *accesses;
    BoundConversion  *conversions;

    GlobalSlot       *globals;
    FunctionSlot     *functions;
    VMAddress        *rodata_addresses;

    DispatchFamily   *dispatch;
    DebugRuntimeState *debug;
};
```

The arrays are indexed by immutable IDs. They may use compact representations, deduplicate equivalent bindings, and be stored in a persistent cache keyed by module hash plus target-binding hash.

# 19. Structural verification

Before target binding, a verifier must check at least:

- header, section ranges, alignment, and integer-overflow safety;
- section counts and record sizes;
- UTF-8 and string-offset validity;
- type-graph legality and permitted incomplete types;
- constant-expression DAG acyclicity and operand typing;
- constraint operand kinds;
- function code ranges and 4-byte alignment;
- opcode validity and reserved bits;
- register indexes and static register types;
- that every address operand is a pointer register, a register of aggregate
  type (which holds the object's address) or an integer register at least as
  wide as a pointer (`nint`, `nuint`, `long long`, `unsigned long long`, or a
  bound-width integer whose every arm is one of these). An address operand is a
  register an instruction reads, writes or calls through, or does pointer
  arithmetic on;
- descriptor-table kinds and ranges;
- branch targets within the same function and on instruction boundaries;
- that control cannot fall off a function body;
- call argument ranges and static signature compatibility;
- legal uses of aggregate and scalar returns;
- local-object and lifetime references;
- switch target ranges;
- import/export type consistency;
- `LOG` kind/register-class/memory-pointer/counted-length validation
  (Section 31.3.2); and
- mandatory feature and extension declarations.

A verifier must not trust debug metadata to establish semantic correctness.

# 20. Instruction encoding

## 20.1 Fixed-width form

Every instruction is exactly four bytes:

```text
byte 0        opcode
byte 1        A
byte 2        B
byte 3        C
```

Equivalently, when read into a little-endian integer:

```text
bits 0..7     opcode
bits 8..15    A
bits 16..23   B
bits 24..31   C
```

This is the fixed-width `opcode/A/B/C` shape proposed by the originating design. [R1]

## 20.2 Operand formats

```text
ABC
+--------+--------+--------+--------+
| opcode |   A    |   B    |   C    |
+--------+--------+--------+--------+

ABx
+--------+--------+-----------------+
| opcode |   A    |       Bx        |
+--------+--------+-----------------+

AsBx
+--------+--------+-----------------+
| opcode |   A    | signed sBx      |
+--------+--------+-----------------+

Ax
+--------+--------------------------+
| opcode |            Ax            |
+--------+--------------------------+
```

`Bx` is unsigned 16-bit little-endian from bytes B and C. `sBx` is the corresponding signed two's-complement value. `Ax` is unsigned 24-bit from A, B, C. `sAx` is sign-extended from 24 bits.

Some `ABC` instructions interpret C as signed `sC` or unsigned `uC`; this is stated explicitly.

## 20.3 Program counter

The canonical PC is a zero-based instruction index relative to the beginning of the function. The interpreter may keep a direct pointer internally, but debug metadata and serialized branch targets use instruction indexes.

Relative branch displacement is added to the PC of the following instruction.

## 20.4 Static operand typing

Most arithmetic and memory opcodes do not encode a width. The verifier obtains the semantic type from the function's register type vector and descriptors. The target binder classifies each type into an interpreter execution class, such as:

```text
i8, i16, i32, i64
u8, u16, u32, u64
c_int, c_long, c_size
f32, f64, fext
flat pointer
near pointer
far pointer
ROM pointer
opaque target scalar
```

The interpreter can select a handler by `(opcode, execution class)` without modifying the instruction bytes.

## 20.5 Immediate and descriptor policy

The common form uses compact 8-bit function-local descriptor indexes. A producer should arrange local tables to keep common accesses in compact forms. Wide forms use `ABx` or `Ax` and a descriptor that embeds any additional register number required by the operation.

## 20.6 Instruction semantic outcomes

Execution of an instruction has one of four outcomes:

- **normal result**;
- **language undefined behaviour**, which a normal interpreter need not diagnose but a checked runtime may trap;
- **defined runtime trap**, such as explicit `TRAP`; or
- **module/runtime failure**, such as an unresolved import that should have prevented execution.

AOT optimization may exploit undefined-behaviour contracts but must preserve defined traps.

## 20.7 Register bank prefix

`BANK` (opcode `B3`, format ABC) extends the register operands of the instruction that follows it. Its A, B and C bytes are the bank of that instruction's A, B and C operand; a register operand is then `(bank << 8) | byte`, so a function can use registers 0 through 65535. An operand that is not a register is not extended. The prefix and the instruction after it are two words of the code section, and the pair executes as one instruction: a displacement counts words, and a branch may not target the word after a prefix.

The verifier rejects a prefix that is the last word of a function, that is followed by another prefix or by a wide form, that has a nonzero bank for an operand that is not a register, or whose three banks are all zero. It checks the extended register against the function's register count like any other. An instruction whose registers are all below 256 never has a prefix, so a function of that size has the code it had before the prefix existed. A compiled function treats the prefix as no operation: it names the registers of the next instruction and nothing else.

# 21. Opcode allocation summary

The following allocation is normative for draft version 1. Unlisted values are reserved.

| Range | Category |
|---|---|
| `00-0F` | core values, addresses, dynamic stack |
| `10-25` | memory, object, and baseline atomic operations |
| `30-53` | integer and Boolean operations |
| `58-60` | floating operations |
| `68-74` | conversions |
| `78-7F` | pointer operations |
| `80-8C` | control flow and traps |
| `90-97` | calls and returns |
| `A0-A2` | debug and lifetime events |
| `A3` | observable logging |
| `A8-B1` | wide descriptor forms |
| `B3` | register bank prefix |
| `F0-FE` | future standardized portable instructions |
| `FF` | invalid opcode |

## 21.1 Core opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `00` | `NOP` | ABC |
| `01` | `MOV` | ABC |
| `02` | `ZERO` | ABC |
| `03` | `UNDEF` | ABC |
| `04` | `LDI16` | AsBx |
| `05` | `LOAD.K` | ABx |
| `06` | `LOAD.BC` | ABx |
| `07` | `ADDR.LOCAL` | ABx |
| `08` | `ADDR.GLOBAL` | ABx |
| `09` | `ADDR.RODATA` | ABx |
| `0A` | `ADDR.FUNC` | ABx |
| `0B` | `STACK.MARK` | ABC |
| `0C` | `STACK.RESET` | ABC |
| `0D` | `ALLOCA.BYTES` | ABC |
| `0E` | `ALLOCA.TYPE` | ABx |
| `0F` | `ASSUME` | ABC |

## 21.2 Memory and object opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `10` | `LOAD` | ABC |
| `11` | `STORE` | ABC |
| `12` | `LOAD.X` | ABC |
| `13` | `STORE.X` | ABC |
| `14` | `VLOAD` | ABC |
| `15` | `VSTORE` | ABC |
| `16` | `ADDR.FIELD` | ABC |
| `17` | `LOAD.FIELD` | ABC |
| `18` | `STORE.FIELD` | ABC |
| `19` | `LOAD.BITFIELD` | ABC |
| `1A` | `STORE.BITFIELD` | ABC |
| `1B` | `LOAD.GLOBAL` | ABx |
| `1C` | `STORE.GLOBAL` | ABx |
| `1D` | `LOAD.LOCAL` | ABx |
| `1E` | `STORE.LOCAL` | ABx |
| `1F` | `OBJECT.COPY` | ABC |
| `20` | `OBJECT.ZERO` | ABx |
| `21` | `MEMCPY` | ABC |
| `22` | `MEMMOVE` | ABC |
| `23` | `MEMSET` | ABC |
| `24` | `ATOMIC.XCHG` | ABC |
| `25` | `ATOMIC.CMPXCHG` | ABC |

## 21.3 Integer and Boolean opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `30` | `ADD.S` | ABC |
| `31` | `ADD.W` | ABC |
| `32` | `SUB.S` | ABC |
| `33` | `SUB.W` | ABC |
| `34` | `MUL.S` | ABC |
| `35` | `MUL.W` | ABC |
| `36` | `DIV.S` | ABC |
| `37` | `DIV.U` | ABC |
| `38` | `REM.S` | ABC |
| `39` | `REM.U` | ABC |
| `3A` | `NEG.S` | ABC |
| `3B` | `NEG.W` | ABC |
| `3C` | `AND` | ABC |
| `3D` | `OR` | ABC |
| `3E` | `XOR` | ABC |
| `3F` | `NOT` | ABC |
| `40` | `SHL.S` | ABC |
| `41` | `SHL.W` | ABC |
| `42` | `SHR.S` | ABC |
| `43` | `SHR.U` | ABC |
| `44` | `ADDI.S` | ABC (`sC`) |
| `45` | `ADDI.W` | ABC (`sC`) |
| `46` | `ANDI` | ABC (`uC`) |
| `47` | `ORI` | ABC (`uC`) |
| `48` | `XORI` | ABC (`uC`) |
| `49` | `SHLI.S` | ABC (`uC`) |
| `4A` | `SHLI.W` | ABC (`uC`) |
| `4B` | `SHRI.S` | ABC (`uC`) |
| `4C` | `SHRI.U` | ABC (`uC`) |
| `4D` | `CMP.EQ` | ABC |
| `4E` | `CMP.NE` | ABC |
| `4F` | `CMP.LT.S` | ABC |
| `50` | `CMP.LE.S` | ABC |
| `51` | `CMP.LT.U` | ABC |
| `52` | `CMP.LE.U` | ABC |
| `53` | `TOBOOL` | ABC |

## 21.4 Floating opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `58` | `FADD` | ABC |
| `59` | `FSUB` | ABC |
| `5A` | `FMUL` | ABC |
| `5B` | `FDIV` | ABC |
| `5C` | `FNEG` | ABC |
| `5D` | `FCMP.EQ` | ABC |
| `5E` | `FCMP.NE` | ABC |
| `5F` | `FCMP.LT` | ABC |
| `60` | `FCMP.LE` | ABC |

## 21.5 Conversion opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `68` | `SEXT` | ABC |
| `69` | `ZEXT` | ABC |
| `6A` | `TRUNC` | ABC |
| `6B` | `ITOF.S` | ABC |
| `6C` | `ITOF.U` | ABC |
| `6D` | `FTOI.S` | ABC |
| `6E` | `FTOI.U` | ABC |
| `6F` | `FEXT` | ABC |
| `70` | `FTRUNC` | ABC |
| `71` | `BITCAST` | ABC |
| `72` | `PTR.CONVERT` | ABC |
| `73` | `PTR.TO.INT` | ABC |
| `74` | `INT.TO.PTR` | ABC |

## 21.6 Pointer opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `78` | `PADD` | ABC |
| `79` | `PADD.I8` | ABC (`sC`) |
| `7A` | `PSUB` | ABC |
| `7B` | `PCMP.EQ` | ABC |
| `7C` | `PCMP.NE` | ABC |
| `7D` | `PCMP.LT` | ABC |
| `7E` | `PCMP.LE` | ABC |
| `7F` | `PTR.CANON` | ABC |

## 21.7 Control-flow opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `80` | `JMP` | Ax (`sAx`) |
| `81` | `BR.ZERO` | AsBx |
| `82` | `BR.NONZERO` | AsBx |
| `83` | `BR.EQ` | ABC (`sC`) |
| `84` | `BR.NE` | ABC (`sC`) |
| `85` | `BR.LT.S` | ABC (`sC`) |
| `86` | `BR.LE.S` | ABC (`sC`) |
| `87` | `BR.LT.U` | ABC (`sC`) |
| `88` | `BR.LE.U` | ABC (`sC`) |
| `89` | `SWITCH` | ABx |
| `8A` | `BR.BOUND` | Ax |
| `8B` | `TRAP` | Ax |
| `8C` | `UNREACHABLE` | ABC |

## 21.8 Call and return opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `90` | `CALL.D` | ABx |
| `91` | `CALL.I` | ABC |
| `92` | `TAILCALL.D` | ABx |
| `93` | `TAILCALL.I` | ABC |
| `94` | `CALL.INTRINSIC` | ABx |
| `95` | `RET` | ABC |
| `96` | `RET.VOID` | ABC |
| `97` | `RET.OBJECT` | ABC |

## 21.9 Debug and lifetime opcodes

| Opcode | Mnemonic | Format |
|---:|---|---|
| `A0` | `DEBUG.TRAP` | Ax |
| `A1` | `LIFETIME.BEGIN` | Ax |
| `A2` | `LIFETIME.END` | Ax |

## 21.10 Wide forms

| Opcode | Mnemonic | Format |
|---:|---|---|
| `A8` | `LOAD.X.W` | ABx |
| `A9` | `STORE.X.W` | ABx |
| `AA` | `ADDR.FIELD.W` | ABx |
| `AB` | `LOAD.FIELD.W` | ABx |
| `AC` | `STORE.FIELD.W` | ABx |
| `AD` | `LOAD.BITFIELD.W` | ABx |
| `AE` | `STORE.BITFIELD.W` | ABx |
| `AF` | `PTR.CONVERT.W` | ABx |
| `B0` | `OBJECT.COPY.W` | ABx |
| `B1` | `CALL.I.W` | ABx |

A wide descriptor contains the register operands not present in the instruction and a 16- or 32-bit global reference. Wide forms have identical semantics to their compact counterparts.

## 21.11 Logging opcode

| Opcode | Mnemonic | Format |
|---:|---|---|
| `A3` | `LOG` | ABC |

`LOG` is a normal observable effect present in every build, not a debug-only
construct. It is numbered adjacent to the debug/lifetime range only because
`A3` is the next unused opcode after `LIFETIME.END`. Its full semantics are
specified in Section 31.3, deliberately placed alongside the debug/lifetime
opcodes for numeric proximity, not because it shares their optional/strippable
nature.

# 22. General instruction rules

## 22.1 Register assignment

Unless specified otherwise, an instruction that produces a value writes register `A`; source registers are `B` and `C`. Unused operand bytes must be zero in a canonical module and are ignored only for forward-compatible decoding where the opcode definition permits it.

Writing a register replaces its prior value and marks it initialized in checked mode. Reading an uninitialized register is undefined behaviour and should trap in checked mode.

## 22.2 Type agreement

The verifier checks each opcode against register and descriptor types. An implementation must not perform dynamic type coercion to make an ill-typed module execute.

Binary arithmetic operands normally have the same type and the result has that type. Comparisons produce `b1`. Conversion opcodes require the source and destination categories documented below.

## 22.3 C undefined-behaviour contracts

Waystone preserves distinctions needed by AOT optimization:

- `.S` arithmetic has a signed no-overflow contract corresponding to ordinary defined C signed arithmetic;
- `.W` arithmetic wraps modulo the destination width and is used for unsigned arithmetic, exact bit-vector work, or a source mode such as signed wrap semantics;
- invalid pointer-domain operations remain undefined;
- out-of-range floating-to-integer conversion is undefined unless an extension descriptor says otherwise; and
- `ASSUME` makes a producer assertion explicit.

A normal interpreter may produce a convenient result after undefined behaviour because the source program has left the defined domain. A checked interpreter should diagnose the first detectable violation.

## 22.4 Defined traps

`TRAP` and `DEBUG.TRAP` are defined control effects. Runtime failures such as stack exhaustion, unavailable imported services, or protection faults are reported according to the runtime environment rather than being silently treated as C undefined behaviour.

# 23. Core instruction semantics

## 23.1 `NOP` - no operation

```text
NOP
```

Performs no semantic action and advances to the next instruction. It may be used for alignment of debug locations, instrumentation slots, or future patch points. A producer should not emit long runs of `NOP` without a purpose.

## 23.2 `MOV` - scalar or pointer copy

```text
MOV rA, rB
```

Requires `rA` and `rB` to have the same type, or types declared representation-equivalent by the semantic profile. Copies the complete abstract value. It does not perform a pointer conversion, integer conversion, or aggregate copy.

If `rB` is indeterminate, `rA` becomes indeterminate in an implementation that models propagation; a checked implementation may instead diagnose the read when the source-language rules make it an invalid value access.

## 23.3 `ZERO` - semantic zero

```text
ZERO rA
```

Produces the zero value of `rA`'s type:

- integer zero for integer types;
- positive floating zero unless the semantic profile specifies another canonical zero;
- false for `b1` and `_Bool` values;
- the target-defined null pointer for pointer and function-pointer types; and
- a zero/empty opaque value only where the target explicitly defines one.

`ZERO` must not be implemented as clearing the physical value slot when the target's null pointer is not all bits zero.

## 23.4 `UNDEF` - indeterminate scalar

```text
UNDEF rA
```

Marks `rA` indeterminate. It is used for uninitialized automatic scalar state, lifetime transitions, and optimizer-visible source semantics. The instruction does not choose an arbitrary numeric value.

An AOT compiler may lower this to its internal indeterminate/poison model, but it must respect cases where C permits copying an object representation without a typed value read. Such bytewise cases should remain in memory operations rather than be represented as `MOV` of an indeterminate scalar.

## 23.5 `LDI16` - signed small immediate

```text
LDI16 rA, sBx
```

Requires an integer destination. Converts the signed 16-bit immediate to the destination semantic type using ordinary representable integer conversion. The verifier rejects a canonical use where the value cannot be represented and no wrapping conversion is intended; larger or wrapping constants use `LOAD.K`.

## 23.6 `LOAD.K` - immutable literal constant

```text
LOAD.K rA, #literal
```

Loads the referenced literal constant. Its type must equal `rA`'s type or be explicitly representation-equivalent. Link and target-bound values are not legal in the literal table.

## 23.7 `LOAD.BC` - target-bound constant

```text
LOAD.BC rA, #bound_constant
```

Loads the already evaluated value from the module instance's bound-constant table. The constant expression must have successfully bound before execution. The interpreter performs one indexed load; it does not evaluate `sizeof`, layout, or arithmetic at this instruction.

An AOT compiler treats this as a constant and normally folds it into its uses.

## 23.8 Address-producing instructions

```text
ADDR.LOCAL  rA, #local
ADDR.GLOBAL rA, #global
ADDR.RODATA rA, #object
ADDR.FUNC   rA, #function
```

`ADDR.LOCAL` yields a pointer to the current frame's named addressable local object. The local descriptor determines the target type, placement within frame storage, lifetime, and alignment. `#local` is the object's number within the current function, counted from one (section 17.6).

`ADDR.GLOBAL` yields the current stable address of a global or static object through its `GlobalSlot` binding.

`ADDR.RODATA` yields the address of an immutable module object such as a string literal. The result address space and pointer flavour must match the destination register type.

`ADDR.FUNC` yields a function-pointer value denoting the stable `FunctionSlot`, not a particular replaceable implementation version. AOT lowering may use a native symbol address, descriptor pointer, interworking thunk, or target-specific code-pointer representation.

## 23.9 `STACK.MARK` and `STACK.RESET`

```text
STACK.MARK  rA
STACK.RESET rA
```

`STACK.MARK` stores an opaque mark representing the current dynamic-local allocation state. `rA` must have type `stackmark`.

`STACK.RESET` releases dynamic local allocations made after the referenced mark and invalidates pointers into them. It is undefined to reset a mark belonging to another frame or a mark that has already been passed by an earlier reset.

These instructions support C99 VLAs and source extensions such as `alloca`. A producer must emit resets on all control-flow paths required by object lifetime rules, including abnormal paths implemented by runtime intrinsics where applicable.

## 23.10 `ALLOCA.BYTES`

```text
ALLOCA.BYTES rA, rB, #alignment
```

Allocates `rB` target bytes in the current frame's dynamic allocation area and stores the resulting pointer in `rA`. The encoded C field is an immediate alignment request. Use `0` to leave alignment unspecified. The baseline interpreter supports this form and uses its default stack alignment.

Requirements:

- `rB` is a nonnegative target-sized integer;
- a nonzero alignment request requires explicit support from the selected target implementation;
- the destination pointer's address space/flavour is the target's dynamic-local storage class; and
- size multiplication and alignment rounding performed by the producer must have defined semantics.

Allocation failure raises a defined runtime failure unless the selected runtime profile maps it to another documented behaviour.

Each allocation begins with all bytes set to zero, including when it reuses stack storage after `STACK.RESET` or a return.

## 23.11 `ALLOCA.TYPE`

```text
ALLOCA.TYPE rA, #type
```

Allocates one object of the bound type using its size and alignment. The type must be complete and layoutable at binding time. For a runtime-sized VLA, the producer uses `ALLOCA.BYTES` after computing the runtime size.

The allocated bytes begin at zero, as with `ALLOCA.BYTES`.

## 23.12 `ASSUME`

```text
ASSUME rA
```

Requires a `b1` or scalar condition. If false, program behaviour is undefined. A normal interpreter may treat it as a no-op. A checked interpreter should trap. An AOT compiler may use it as an optimization assumption and may remove code paths inconsistent with the condition.

A producer must not use `ASSUME` to suppress a diagnostic that C requires independently of execution.

# 24. Memory and object instruction semantics

## 24.1 `LOAD`

```text
LOAD rA, rB
```

Loads one scalar object of `rA`'s type from the address in `rB`.

The value in `rB` must designate a compatible object in the default access class for that pointer. The receiver may have a generic data-pointer type such as `void*` or `byte*`. The type of `rA` determines the scalar access. The operation applies target byte order, scalar representation, alignment, address-space rules, and trap-representation semantics.

Undefined behaviour includes an invalid pointer, insufficient object bounds, prohibited misalignment, lifetime violation, incompatible typed access, or read of an indeterminate/trap representation where the C rules do not permit it.

## 24.2 `STORE`

```text
STORE rA, rB
```

Stores the scalar value in `rB` to the object addressed by `rA`. The access type is derived from `rB` and the pointer/access descriptor. The target converts the semantic value to its object representation.

The operation is undefined for invalid pointers, out-of-bounds access, prohibited misalignment, incompatible effective type, read-only storage, or expired object lifetime.

## 24.3 `LOAD.X` and `STORE.X`

```text
LOAD.X  rA, rB, #access8
STORE.X rA, rB, #access8
```

`LOAD.X` loads from the address in `rB` into `rA`. `STORE.X` stores the scalar value in `rB` to the object addressed by `rA`. The function-local access descriptor identifies a non-default address space, pointer flavour, special width, helper, or device access rule.

The bound descriptor contains the concrete interpreter handler family and AOT lowering information. Examples include AVR program-memory reads, 8051 `xdata` accesses, far-memory operations, memory-mapped I/O widths, and capability loads.

The wide forms `LOAD.X.W` and `STORE.X.W` use a wide descriptor containing the source/destination register not present in the instruction.

## 24.4 `VLOAD` and `VSTORE`

```text
VLOAD  rA, rB, #access8
VSTORE rA, rB, #access8
```

These perform one volatile access through the specified access class. The access is an observable side effect. The runtime must not combine, elide, duplicate, or reorder it contrary to the semantic profile. AOT code generation uses native volatile semantics or an extension helper.

The result and pointer typing rules otherwise match `LOAD.X` and `STORE.X`. A zero access descriptor denotes the default volatile access class.

## 24.5 `ADDR.FIELD`

```text
ADDR.FIELD rA, rB, #field_access8
```

Computes the address of a named field within the aggregate object addressed by `rB`. The descriptor identifies the aggregate type, field identity, and any access qualification. Binding supplies the byte/bit layout.

The result is a pointer to the field type with the correct address space and pointer flavour. It is undefined if `rB` does not designate a live compatible aggregate or permitted one-past/subobject state.

The receiver may have a generic data-pointer type such as `void*` or `byte*`. The field descriptor supplies the aggregate and field types.

The field identity remains visible to the AOT compiler, which may preserve alias and object-path information before lowering it to a byte offset.

## 24.6 `LOAD.FIELD` and `STORE.FIELD`

```text
LOAD.FIELD  rA, rB, #field_access8
STORE.FIELD rA, rB, #field_access8
```

These fuse `ADDR.FIELD` with a scalar load or store. They are interpreter-friendly semantic superinstructions and remain decomposable for AOT.

The descriptor identifies the field. As with `ADDR.FIELD`, the receiver may have a generic data-pointer type such as `void*` or `byte*`. The value register type must match the field's scalar type. Aggregate fields use `ADDR.FIELD` plus `OBJECT.COPY`; bit-fields use the dedicated bit-field operations.

## 24.7 `LOAD.BITFIELD`

```text
LOAD.BITFIELD rA, rB, #bitfield_access8
```

Loads the containing storage unit through the bound access class, extracts the field bits using the bound bit-field plan, applies signed or unsigned interpretation, performs C integer promotion as specified by the descriptor, and writes the semantic result to `rA`.

For volatile bit-fields, the descriptor marks the containing access volatile and ensures the target-required number and width of reads.

## 24.8 `STORE.BITFIELD`

```text
STORE.BITFIELD rA, rB, #bitfield_access8
```

Converts `rA` to the bit-field's declared value domain, reads the containing storage unit if required, replaces only the field bits, and writes the resulting unit using the bound update plan.

A volatile or device target may supply a specialized helper to meet its read-modify-write rules. The binder rejects a field layout/access combination the target cannot implement correctly.

## 24.9 Direct global and local operations

```text
LOAD.GLOBAL  rA, #global
STORE.GLOBAL rA, #global
LOAD.LOCAL   rA, #local
STORE.LOCAL  rA, #local
```

These perform scalar loads/stores without a separate address-producing dispatch. The referenced object type and `rA` type must agree. Volatile or extended-space objects use an access descriptor and the extended forms rather than silently acquiring ordinary semantics.

`LOAD.LOCAL` and `STORE.LOCAL` are intended primarily for compiler spill objects and addressable scalar locals. Source-visible optimized locals may live directly in registers.

## 24.10 `OBJECT.COPY`

```text
OBJECT.COPY rA, rB, #type8
```

Copies one complete object representation of the referenced type from address `rB` to address `rA`. Source and destination may not overlap unless the target binding defines an overlap-safe implementation for this descriptor; a producer should use `MEMMOVE` when overlap is possible.

The type determines size, alignment, address spaces, and whether a special copy helper is required. Padding bytes are copied. A checked interpreter copies initialization shadow state.

`OBJECT.COPY.W` is the wide descriptor form.

## 24.11 `OBJECT.ZERO`

```text
OBJECT.ZERO #local
```

`Bx` is the number of one of the current function's local objects, counted from one within the function. `A` is zero and the instruction reads no register.

Initializes that local object to the C semantic zero-initialized state for its type. This is not necessarily equivalent to filling all bytes with zero because a pointer member may have a non-zero null representation or a target may define other non-zero semantic zero representations.

The binder may reduce this to `memset(0)` only when the complete bound type has an all-bits-zero zero representation.

## 24.12 Raw byte operations

```text
MEMCPY  rA, rB, rC
MEMMOVE rA, rB, rC
MEMSET  rA, rB, rC
```

`MEMCPY` copies `rC` target bytes from source address `rB` to destination address `rA`; overlap is undefined.

`MEMMOVE` performs the same copy with overlap permitted.

`MEMSET` stores the low `unsigned char` value from `rB` into `rC` bytes beginning at `rA`.

These are raw object-representation operations. They do not create typed scalar reads of the source. Bounds, address-space compatibility, permissions, and target byte addressing still apply.

## 24.13 Baseline atomic operations

```text
ATOMIC.XCHG    rA, rB, rC
ATOMIC.CMPXCHG rA, rB, rC
```

Both instructions operate on naturally aligned `nint`, `nuint`, or ordinary
data-pointer storage at address `rB`. The value in `rC` is the desired value.
`ATOMIC.XCHG` stores it unconditionally and writes the previous destination
value to `rA`.

For `ATOMIC.CMPXCHG`, `rA` is both the expected-value input and the
previous-value output. The instruction stores `rC` only when the destination
equals the incoming `rA`. This register constraint represents the operation's
four logical roles in one ABC instruction.

Both operations are sequentially consistent. The value, result, and pointee
types must match; typespecced and program-space pointers are not accepted. The
verifier rejects invalid operand types and the runtime traps a dynamically
misaligned address. A selected target without `HAS_ATOMIC` rejects an active
atomic instruction during binding. The binder validates its selected active
function set; for an already-pruned image, it validates every remaining
function.

These opcodes are portable WIR operations, not imports. An interpreter lock,
native instruction, compiler intrinsic, or private AOT helper may implement
them, but no helper identity is part of WIR metadata or a package ABI.

# 25. Integer and Boolean instruction semantics

## 25.1 Common rules

Integer binary instructions require operands and result to have the same integer semantic type unless stated otherwise. The semantic width comes from that type's bound execution class.

For exact-width and C unsigned types, arithmetic is modulo `2^N`. Ordinary source signed arithmetic should use `.S` forms, whose valid execution domain excludes overflow. `.W` forms express defined wraparound.

## 25.2 Addition, subtraction, and multiplication

```text
ADD.S rA, rB, rC
SUB.S rA, rB, rC
MUL.S rA, rB, rC
```

Compute the signed mathematical result. If it is not representable in the destination signed type, behaviour is undefined. A checked interpreter traps; an AOT compiler may attach no-signed-wrap semantics.

For address calculations on a flat target, `rB` and `rC` may also hold pointer-class values in the target's integer address representation. `rA` may have an integer type that can represent the result. The target's pointer and object rules apply to any subsequent memory access.

```text
ADD.W rA, rB, rC
SUB.W rA, rB, rC
MUL.W rA, rB, rC
```

Compute modulo `2^N`. They are used for unsigned C arithmetic and explicit wrapping semantics. Signed interpretation of the resulting bits is determined by later uses.

## 25.3 Division and remainder

```text
DIV.S rA, rB, rC
REM.S rA, rB, rC
DIV.U rA, rB, rC
REM.U rA, rB, rC
```

Division by zero is undefined. Signed division of the minimum representable value by `-1` is undefined when the quotient is unrepresentable. Signed division truncates toward zero and remainder satisfies the C99 quotient/remainder relationship. Unsigned operations use modulo-width unsigned values.

## 25.4 Negation

```text
NEG.S rA, rB
NEG.W rA, rB
```

`NEG.S` is undefined when negating the minimum signed value. `NEG.W` computes `0 - rB` modulo `2^N`.

## 25.5 Bitwise operations

```text
AND rA, rB, rC
OR  rA, rB, rC
XOR rA, rB, rC
NOT rA, rB
```

Operate on the semantic type's value bits. The type must use an integer representation for which the semantic profile defines these C operations. Padding bits, if any, are handled according to the profile rather than exposed as arbitrary register bits.

## 25.6 Shifts

```text
SHL.S rA, rB, rC
SHL.W rA, rB, rC
SHR.S rA, rB, rC
SHR.U rA, rB, rC
```

The shift count is interpreted as a nonnegative integer. A negative count or a count greater than or equal to the promoted left operand width is undefined.

`SHL.S` carries the C signed left-shift validity contract. `SHL.W` performs a logical modulo-width left shift.

`SHR.U` is logical right shift. `SHR.S` applies the semantic profile's signed-right-shift rule. A profile that leaves negative right shift implementation-defined must choose a rule before producing a module or represent the operation through a required extension.

## 25.7 Immediate forms

```text
ADDI.S rA, rB, sC
ADDI.W rA, rB, sC
ANDI   rA, rB, uC
ORI    rA, rB, uC
XORI   rA, rB, uC
SHLI.S rA, rB, uC
SHLI.W rA, rB, uC
SHRI.S rA, rB, uC
SHRI.U rA, rB, uC
```

These have the same semantics as their register forms after converting the 8-bit immediate to the operand type. They reduce constant loads and dispatches for common operations.

## 25.8 Integer comparisons

```text
CMP.EQ   rA, rB, rC
CMP.NE   rA, rB, rC
CMP.LT.S rA, rB, rC
CMP.LE.S rA, rB, rC
CMP.LT.U rA, rB, rC
CMP.LE.U rA, rB, rC
```

`rA` must have type `b1`. Equality compares semantic values. Signed and unsigned relational forms interpret operands accordingly. Greater-than and greater-or-equal are expressed by swapping operands and using less-than/less-or-equal.

## 25.9 `TOBOOL`

```text
TOBOOL rA, rB
```

Produces `b1` according to C scalar truth conversion:

- integer zero is false;
- positive or negative floating zero is false;
- a null pointer is false;
- every other scalar value, including a NaN, is true.

The target's null test is used for pointer types.

# 26. Floating instruction semantics

## 26.1 Execution class

`FADD`, `FSUB`, `FMUL`, `FDIV`, and `FNEG` operate on `f32`, `f64`, or `fext` according to the register types and semantic profile. The runtime must implement the profile's precision, rounding, exceptional-value, and excess-precision rules.

A host that lacks the required `fext` representation may use software floating-point or runtime helpers.

## 26.2 Arithmetic

```text
FADD rA, rB, rC
FSUB rA, rB, rC
FMUL rA, rB, rC
FDIV rA, rB, rC
FNEG rA, rB
```

These perform the semantic-profile floating operation. If the profile supports the C floating environment, the interpreter and AOT backend must preserve required rounding modes and exception flags. Otherwise the module may declare a restricted floating-environment feature set that permits more optimization.

## 26.3 Floating comparisons

```text
FCMP.EQ rA, rB, rC
FCMP.NE rA, rB, rC
FCMP.LT rA, rB, rC
FCMP.LE rA, rB, rC
```

Produce `b1` with C/IEEE-style unordered behaviour:

- equality is false if either operand is NaN;
- inequality is true if either operand is NaN;
- ordered less-than and less-or-equal are false if unordered.

Greater forms use swapped operands.

# 27. Conversion instruction semantics

## 27.1 Integer extension and truncation

```text
SEXT  rA, rB
ZEXT  rA, rB
TRUNC rA, rB
```

`SEXT` converts a narrower signed integer value to a wider integer type preserving value. `ZEXT` converts a narrower unsigned value preserving value. `TRUNC` discards high-order value bits to the destination width and is used only where the source conversion semantics permit modulo reduction or the producer has otherwise established the result.

Ordinary C conversions should be represented by the operation whose semantic result matches the source conversion, not selected merely by physical register bits.

## 27.2 Integer/floating conversions

```text
ITOF.S rA, rB
ITOF.U rA, rB
FTOI.S rA, rB
FTOI.U rA, rB
```

Integer-to-floating conversion follows the semantic profile's rounding and precision rules.

Floating-to-integer conversion truncates toward zero. If the finite truncated value is not representable in the destination domain, or the source is NaN/infinity where the C rules do not define a result, behaviour is undefined. A checked runtime should diagnose it.

## 27.3 Floating extension and truncation

```text
FEXT   rA, rB
FTRUNC rA, rB
```

Convert between floating semantic classes according to the profile. `FTRUNC` applies the required rounding.

## 27.4 `BITCAST`

```text
BITCAST rA, rB
```

Reinterprets an equal-sized scalar object representation without a semantic numeric conversion. It is intended for compiler-generated operations and implementation extensions. Source C type-punning through memory should usually remain a store/load or byte copy so effective-type and alias rules remain visible.

The verifier requires equal bound-independent representation size or an explicit target constraint proving equal size. A target-dependent equal-size bitcast uses a descriptor extension rather than relying on an unchecked assumption.

## 27.5 `PTR.CONVERT`

```text
PTR.CONVERT rA, rB, #conversion8
```

Converts pointer value `rB` to the destination pointer type of `rA` using the bound conversion descriptor. The descriptor preserves whether the source operation was implicit or explicit.

A pointer value carries its pointee type, address space, and pointer flavor.
Different pointer records represent the same type when their facets and
pointee types agree. Aggregates and arrays retain their type identity.
Loads and stores through a typed pointer use its pointee type. Field
instructions use the declared field type and its owning aggregate. A return or
direct call uses the declared function types for the values it transfers.

Use `PTR.CONVERT` or `PTR.CONVERT.W` to change a pointer type, including
conversion to or from `void*`. Use `PTR.TO.INT` or `INT.TO.PTR` for a
pointer/integer conversion with an integer operand. `BITCAST` accepts
non-pointer operands. `ZERO` and a zero literal can create a null value of an
existing pointer type.

`POINTER_TYPE_MISMATCH` identifies the instruction or initializer that used a
pointer where another type was expected. `POINTER_CONVERSION_TYPE_INVALID`
identifies a conversion with invalid source or destination types, or a literal
that tries to create a nonzero pointer.

Possible bound implementations include identity, widening, narrowing, retagging, segment construction, normalization, checked conversion, null-only conversion, or helper call. If the target cannot support the declared conversion, module binding fails before execution.

## 27.6 Pointer/integer conversions

```text
PTR.TO.INT rA, rB, #conversion8
INT.TO.PTR rA, rB, #conversion8
```

Implement the semantic profile's implementation-defined pointer/integer conversion under the selected target. The descriptor identifies the exact source and destination types, extension origin, and required diagnostics.

A target may preserve round trips without exposing a simple numeric address; a runtime whose pointers are not host addresses may encode them in `c_uintptr`. Waystone's interpreter uses host addresses, so the conversion preserves the address; the AOT backend emits native conversion instructions or helpers. Unsupported requested conversions cause binding failure.

# 28. Pointer instruction semantics

## 28.1 `PADD`

```text
PADD rA, rB, rC
```

Adds the signed element count in `rC` to pointer `rB`. Scaling uses the bound size of the pointed-to type. The result retains the destination pointer type, address space, and pointer flavour.

Defined execution requires the result to remain within the same array object or one past it, subject to source-profile extension rules. A near pointer may additionally have range restrictions. A far or huge binding may perform segment arithmetic or normalization. An AVR/8051-style pointer may use address-space-specific arithmetic.

## 28.2 `PADD.I8`

```text
PADD.I8 rA, rB, sC
```

Equivalent to `PADD` with the signed 8-bit element count. This covers common field-adjacent, iterator, and loop increments without loading a constant.

## 28.3 `PSUB`

```text
PSUB rA, rB, rC
```

Subtracts pointer `rC` from pointer `rB` and returns the element distance in a `c_ptrdiff`-compatible result type. Defined execution requires pointers into the same array object or one past it and compatible pointer classes. The target binding accounts for segmented, banked, or normalized representations.

## 28.4 Pointer equality and inequality

```text
PCMP.EQ rA, rB, rC
PCMP.NE rA, rB, rC
```

Compare semantic pointer values, including target null representations and any required canonicalization. The operands must be compatible or connected by a C-permitted comparison conversion.

## 28.5 Pointer relational comparisons

```text
PCMP.LT rA, rB, rC
PCMP.LE rA, rB, rC
```

Perform C pointer relational comparison in its defined domain. A target must not replace this blindly with unsigned comparison of raw encodings when segment, tag, bank, capability, or normalization rules make that incorrect.

## 28.6 `PTR.CANON`

```text
PTR.CANON rA, rB
```

Produces an equivalent pointer in the target's canonical representation for the same pointer type. It has no source-level value change. It exists for extension intrinsics and targets such as huge segmented pointers where explicit normalization can avoid repeated work or establish a representation invariant.

Ordinary producers should rely on pointer operations and comparisons to preserve semantics and should emit `PTR.CANON` only when required by an extension contract or verified optimization.

# 29. Control-flow instruction semantics

## 29.1 `JMP`

```text
JMP sAx
```

Transfers control unconditionally to the relative target. The verifier requires the target within the same function.

## 29.2 Zero/nonzero branches

```text
BR.ZERO   rA, sBx
BR.NONZERO rA, sBx
```

Test `rA` according to C scalar truth conversion without necessarily materializing a separate `b1`. Pointer tests use the target null predicate; floating tests treat both signed zeros as zero and NaN as nonzero.

## 29.3 Short compare-and-branch forms

```text
BR.EQ   rA, rB, sC
BR.NE   rA, rB, sC
BR.LT.S rA, rB, sC
BR.LE.S rA, rB, sC
BR.LT.U rA, rB, sC
BR.LE.U rA, rB, sC
```

Compare `rA` and `rB` and branch by signed 8-bit displacement when true. These eliminate a comparison-result register and one dispatch for nearby control flow. Pointer and floating comparisons use their dedicated compare plus branch forms unless a future standardized opcode adds a typed fused form.

A farther branch is expressed as comparison plus `BR.ZERO`/`BR.NONZERO`, or by inverting a short condition around `JMP`.

## 29.4 `SWITCH`

```text
SWITCH rA, #switch_descriptor
```

Converts `rA` to the descriptor's promoted control type and dispatches using the bound switch table. If no case matches, control transfers to the bound default target.

Binding must have evaluated every symbolic case, checked uniqueness after conversion, and selected a runtime table representation. The canonical instruction does not expose whether the bound implementation is dense, sparse, hashed, or linear.

An AOT compiler may lower it to a jump table, comparison tree, bit test, or other target form.

## 29.5 `BR.BOUND`

```text
BR.BOUND #bound_branch
```

Transfers to the target selected during module binding from a pure target-constant condition. Interpretation is equivalent to an unconditional indirect PC assignment through a compact bound table. AOT compilation chooses the target and removes unreachable alternatives.

## 29.6 `TRAP`

```text
TRAP reason
```

Raises a defined runtime trap carrying an immediate reason code and current source location. Standard reasons include explicit source trap, failed checked arithmetic, violated bounds instrumentation, unreachable import, and user assertion. Target extensions may allocate namespaced reason codes.

## 29.7 `UNREACHABLE`

```text
UNREACHABLE
```

Asserts that execution cannot reach this instruction in any defined program execution. Reaching it is undefined behaviour. Checked runtimes trap; AOT compilers may use it to terminate and optimize control flow.

# 30. Call and return semantics

## 30.1 Call-base convention

For every call, register `A` is the **call base**. Source arguments occupy contiguous caller registers:

```text
r[A+1] = argument 0
r[A+2] = argument 1
...
r[A+n] = argument n-1
```

For a scalar result, the call writes `r[A]`. For a void result, `r[A]` is not read or written unless the call descriptor uses it for an extension. For an aggregate result, `r[A]` contains the destination address before the call and remains the result-object address afterward.

The verifier ensures the contiguous range fits the caller's register count and matches the callsite signature.

## 30.2 `CALL.D`

```text
CALL.D rA, #callsite
```

Calls the direct target in the callsite descriptor. The runtime resolves the target's stable `FunctionSlot`, loads its current implementation version, creates the callee frame, copies parameters, records return state, and begins at callee PC zero.

If the current implementation is native or AOT-compiled, a typed thunk or mixed-mode entry performs equivalent marshaling.

## 30.3 `CALL.I`

```text
CALL.I rA, rB, #callsite8
```

Calls the function-pointer value in `rB` using its static function type and the argument register list in the callsite descriptor. The verifier checks the result and fixed arguments against the static signature. The target validates the code address space, pointer flavour and calling class.

`CALL.I.W` uses a wide descriptor when the compact callsite table is insufficient.

Calling through an invalid, null, incompatible, or expired function pointer is undefined or a target-defined trap according to the semantic profile.

## 30.4 Tail calls

```text
TAILCALL.D rA, #callsite
TAILCALL.I rA, rB, #callsite8
```

Semantically perform the call and return its result directly to the current caller. An interpreter may reuse or replace the current frame when safe; otherwise it may implement an ordinary call followed by return. AOT lowering may use a native tail call only when the target ABI and calling classes permit it.

## 30.5 `CALL.INTRINSIC`

```text
CALL.INTRINSIC rA, #callsite
```

Invokes a namespaced semantic intrinsic. Intrinsics are used for operations whose source semantics should remain visible but do not justify core opcodes, including:

- complex division and selected math operations;
- `va_start`, `va_arg`, `va_copy`, and `va_end` support;
- `setjmp` and `longjmp` runtime operations;
- target device or address-space helpers;
- checked arithmetic or sanitizers;
- compiler extension builtins; and
- host service calls.

An intrinsic descriptor defines side effects, memory behaviour, possible traps, and target bindings. Unsupported required intrinsics cause binding failure.

## 30.6 Scalar return

```text
RET rA
```

Returns scalar value `rA`. The type must match the function return type after permitted semantic conversion already performed by the producer. The runtime pops the frame and stores the value in the caller's call-base result register.

## 30.7 Void return

```text
RET.VOID
```

Returns from a void function or from a function whose aggregate result has already been delivered through its return protocol.

## 30.8 Aggregate return

```text
RET.OBJECT rA
```

`rA` holds the address of a complete object of the function's aggregate return type. The instruction copies that object into the destination the caller supplied (§30.1) and then releases the callee's frame; the caller's call-base register keeps the destination address. The object may be in the callee's frame, and the copy behaves as though the object were read completely before the destination is written. A tail call keeps the destination of the function that makes it.

When native code or the host calls a function with an aggregate result, there is no caller register, and the runtime supplies the destination.

`RET.OBJECT` is valid only in a function whose return type is a structure or union, and `rA` must hold an address.

This is a semantic MIR convention only. AOT backends may return small aggregates in registers, use an ABI hidden result pointer, or apply any other native classification.

## 30.9 Aggregate arguments

At the callsite, an aggregate argument register contains an address to the source object. The interpreter creates a callee-owned parameter copy before beginning execution, then places its address in the corresponding callee parameter register.

An AOT backend instead applies the native ABI's rules: direct register pieces, indirect by-value copy, stack slots, homogeneous aggregates, or another target classification.

## 30.10 Variadic calls

The callsite descriptor records the semantic types of actual variadic arguments after default argument promotions. The interpreter builds a VM varargs area and implements `va_list` through runtime intrinsics. The AOT backend classifies the same arguments according to the selected native ABI, including required register-save areas or duplicate register classes.

A native variadic import must use an ABI-aware thunk; the runtime must not pass its internal contiguous register bank as though it were a native `va_list`.

## 30.11 `setjmp` and `longjmp`

These are runtime intrinsics over the explicit VM call stack. A VM jump buffer stores enough identity to restore a frame, PC, dynamic-stack mark, and required register state. `longjmp` unwinds VM frames without relying on the host C call stack.

AOT compilation lowers to target runtime support or a compatible compiler mechanism.

# 31. Debug and lifetime semantics

## 31.1 `DEBUG.TRAP`

```text
DEBUG.TRAP reason
```

Enters the debugger or raises a configured debug event. It may represent a source breakpoint statement, instrumentation point, or compiler-generated diagnostic. Because the canonical image is intended to remain immutable, ordinary user breakpoints should normally use a per-PC breakpoint bitmap and a debug dispatch loop rather than rewriting instructions.

An implementation that maps code copy-on-write may optionally patch an instruction to `DEBUG.TRAP` and retain the displaced instruction, as suggested by the originating bytecode design, but patching is not required and forfeits some sharing benefits. [R1]

## 31.2 Lifetime events

```text
LIFETIME.BEGIN #local_object
LIFETIME.END   #local_object
```

Mark the beginning and end of an addressable local object's semantic lifetime. They support debugger availability, checked use-after-lifetime diagnostics, stack-slot reuse, and AOT lifetime intrinsics.

They do not allocate or free the fixed local object by themselves. Dynamic objects use the stack-mark/reset operations.

## 31.3 `LOG` - observable log line

```text
LOG rA, #kind, rC
```

Unlike `DEBUG.TRAP` and the lifetime markers above, `LOG` is an ordinary
observable effect present in every build, release or debug. It is placed in
this section only because opcode `A3` is numerically adjacent to the debug
and lifetime range (Section 21.11); it is not debug metadata, must never be
stripped, and must not be deleted, reordered across another observable
operation, duplicated, or speculated by an optimizer or AOT materializer.

`LOG` formats bounded host-observable text from a guest value or guest memory
and offers each completed display line to a host-supplied line sink. It is a
dedicated core opcode rather than a `CALL.INTRINSIC` (Section 30.5) because it
must keep working precisely while the systems `CALL.INTRINSIC` depends on —
import/provider discovery and binding, function and callsite descriptors,
argument-register call-base layout, call dispatch, calling conventions and
ABI marshaling, symbol lookup and dynamic-library availability, and the
standard library's own console implementation — are themselves the thing
being tested. `CALL.INTRINSIC` remains the correct home for ordinary
host-service and math intrinsics; `LOG` is a narrow, permanent core
exception to that general guidance, not a precedent for adding further core
opcodes to bypass `CALL.INTRINSIC`. `LOG` does not eliminate dependence on
register assignment, memory access, target binding, or the interpreter
itself — those are unavoidable and precisely the layers this primitive is
intended to observe.

### Operand roles

- `A` is the value register for scalar kinds, or the guest data-pointer
  register for memory kinds.
- `B` is the immediate `WirLogKind` value (Section 31.3.1). It is an
  immediate, never a register; generic ABC register-operand validation must
  not treat it as one.
- `C` is the byte/code-unit-length register for the two counted memory kinds
  (`UTF8_ARRAY`, `HEX_ARRAY`) and must be exactly zero for every other kind,
  including `UTF8_Z`. The verifier and binder treat `C` as conditional on
  `B`, not as an unconditional register operand, and must not ignore the
  counted length when it is required.

### 31.3.1 `WirLogKind`

`WirLogKind` is a public byte enum defined in `wstn-core`. Its values are
frozen and, like the `LOG` opcode number itself, must never be renumbered
after release:

| Value | Name | Required rendering |
|---:|---|---|
| 0 | `NONE` | Invalid/reserved; the verifier rejects a `LOG` naming it. |
| 1 | `REG_BOOL` | Any integer-width register: zero renders ASCII `false`, nonzero renders ASCII `true`. |
| 2 | `REG_SIGNED` | Signed integer register, signed decimal ASCII. |
| 3 | `REG_UNSIGNED` | Unsigned integer register, unsigned decimal ASCII. |
| 4 | `REG_HEX` | Integer or Boolean register, uppercase hexadecimal, no `0x` prefix, exactly `ceil(bitWidth / 4)` digits with leading zeroes; a signed input uses its declared-width bit pattern. |
| 5 | `UTF8_Z` | `A` points to zero-terminated UTF-8 code units; a null pointer renders `<NULL>`. See 31.3.4. |
| 6 | `UTF8_ARRAY` | `A` points to `C` code units; embedded zero bytes render as ASCII `<NUL>`. See 31.3.4. |
| 7 | `HEX_ARRAY` | `A` points to `C` bytes, rendered as uppercase hexadecimal display lines. See 31.3.4. |

`REG_CHAR` is deliberately absent: a single textual byte uses `UTF8_ARRAY`
and a null-terminated string uses `UTF8_Z`. Floating point, pointers,
`achar`/`astring`, `wchar`/`wstring`, objects, enums, and a dedicated newline
operation are deferred; none is implied by this opcode or by the `LOG`
intrinsic namespace generally.

Despite their names, `UTF8_Z` and `UTF8_ARRAY` express producer intent only.
`LOG` never decodes, validates, repairs, or normalizes UTF-8; a "code unit"
is one source byte throughout this section. All scalar, marker, ellipsis,
and hexadecimal rendering is ASCII. `LOG` never appends a newline to a
callback value (Section 31.3.5 covers the sink convention that appends one).

Decimal zero renders as exactly `0`. A signed negative value has one leading
`-`; a positive value has no sign and no other leading zeroes. Before scalar
rendering, the runtime normalizes the register to its selected bound width:
signed decimal sign-extends that width, while unsigned, Boolean, and hex
forms ignore bits outside it. This includes target-sized `nint`/`nuint`
values, which render at their bound target width, never a fixed host width.

### 31.3.2 Static verification

The verifier rejects a `LOG` instruction unless all of the following hold:

- `B` is a known nonzero `WirLogKind` (1-7); `NONE` (0) and any value above 7
  are rejected.
- `A` names an existing register of the class required by `B`: `REG_SIGNED`
  requires a signed integral type; `REG_UNSIGNED` requires an unsigned
  integral type; `REG_BOOL` and `REG_HEX` accept Boolean or integral types;
  `UTF8_Z`, `UTF8_ARRAY`, and `HEX_ARRAY` require a data-pointer register
  with a compatible byte/character pointee and address space (const
  qualification may already be erased from physical WIR).
- `C` is exactly zero for every kind except `UTF8_ARRAY` and `HEX_ARRAY`.
- `C` names an existing unsigned natural-width integer register for
  `UTF8_ARRAY` and `HEX_ARRAY`.

Portable natural-width values remain target-dependent; rendering always uses
the selected bound register width, never a fixed host C type width.

### 31.3.3 Runtime memory behaviour and best-effort failure

A pointer operand is a host address. The interpreter reads only the bounded
source range that the display policy in Section 31.3.4 will actually inspect,
as native formatting code would — never a full-range read.

`LOG` is best effort. A valid, verified `LOG` must never deliberately turn
any of the following into a Waystone runtime trap:

- no sink is installed;
- the sink returns `false`;
- the configured display limit truncates the value;
- a scratch allocation fails;
- `UTF8_Z` receives a null pointer; or
- a counted array (`UTF8_ARRAY`/`HEX_ARRAY`) receives a null pointer or zero
  length.

A missing sink silently discards the log. Allocation failure abandons the
current log and continues execution normally. A sink returning `false` abandons
only the remaining display lines of the *current* `LOG`; later `LOG`
instructions are still offered to the sink. This is not a promise that
arbitrary non-null pointer values are safe: the interpreter, bootstrap-generated
C, and native/AOT execution all read the named range directly and cannot
portably validate every non-null pointer before reading it, and a source expression evaluated before `LOG` begins may
trap under its own ordinary rules. A malformed `LOG` instruction remains a
verifier error, never an executable bad-input case.

### 31.3.4 Canonical line rendering

Let `L` be the normalized per-log input limit (Section 31.3.6). A scalar kind
(`REG_BOOL`, `REG_SIGNED`, `REG_UNSIGNED`, `REG_HEX`) produces exactly one
sink callback containing its canonical text, unaffected by `L`.

`UTF8_Z` (`A` points to a zero-terminated run):

1. A null pointer produces one callback containing `<NULL>`.
2. Otherwise scan at most `L + 1` code units looking for a zero byte.
3. If a zero occurs among those code units, the callback contains all
   preceding code units, capped at `L`, with no ellipsis — a terminator
   found in the `(L + 1)`th inspected position therefore represents an exact
   `L`-unit string with no truncation marker.
4. If no zero occurs in the `L + 1` inspected code units, the callback
   contains the first `L` code units followed immediately by `...`.

At the default `L = 480` this inspects at most 481 code units and displays
at most 480 source code units plus an ellipsis. No decoder is involved at
any step.

`UTF8_ARRAY` (`A` points to `C` code units):

1. `C == 0` produces one callback with an empty value; the pointer is
   ignored, even if null.
2. A null pointer with `C != 0` produces one callback containing
   `<NULL[length]>`, where `length` is `C` in unsigned decimal.
3. Otherwise, consider at most the first `L` source code units. Copy
   nonzero code units verbatim and replace every zero byte with the five
   ASCII code units `<NUL>`.
4. If `C` (the declared length) exceeds `L`, append `...` immediately after
   the rendered first `L` source code units; otherwise append nothing.

`HEX_ARRAY` (`A` points to `C` bytes):

1. `C == 0` produces one empty callback and ignores the pointer, even if
   null.
2. A null pointer with `C != 0` produces one callback containing
   `<NULL[length]>`.
3. Otherwise, consider at most the first `L` source bytes and render them
   in consecutive display lines of at most 24 bytes each. Each byte is
   exactly two uppercase hexadecimal digits; adjacent byte values have
   exactly one ASCII space between them, with no leading or trailing space.
4. Each display line is one sink callback. If `C` exceeds `L`, append `...`
   directly onto the final displayed line; no separate ellipsis-only line is
   ever emitted.

At the default limit, `HEX_ARRAY` emits at most 20 lines; a full 24-byte
line is 71 characters, and a truncated final full line is 74 characters,
before the stderr sink convention (Section 31.3.5) appends its LF. All
scalar and hexadecimal conversion is locale-independent.

Public display-line boundaries — one callback for a scalar/UTF kind, one
callback per (at most) 24-byte `HEX_ARRAY` group — are observable behavior
that every conforming consumer must reproduce identically. Internal
native-write or scratch-buffer chunking below that boundary is not public
behavior.

### 31.3.5 Host sink contract

```camp
public newtype WirLogSink: delegate bool(const char[] value);

public struct WirRuntimeHost
{
	WirNativeImportResolver nativeImportResolver;
	TargetContext* targetContext;
	TargetNativeImportSession* nativeImportSession;
	WirLogSink logSink;
}
```

The exact field order is an ordinary ABI/compatibility decision, not part of
this freeze. The semantic contract is:

- `value` is borrowed to the callback only for its duration.
- Callbacks are synchronous and ordered; callbacks from different `LOG`
  instructions never interleave within one execution.
- `LOG` never appends a newline to `value`; a newline byte already present
  in UTF input remains ordinary data.
- The standard stderr sink writes `value` verbatim and then writes exactly
  one ASCII LF after every callback — including an empty callback, which
  therefore prints a blank line. This LF is a sink convention, not a WIR
  newline operation.
- Returning `false` abandons the remaining lines of the current `LOG`
  without a trap; later `LOG` instructions remain eligible.
- A missing sink silently discards the log.
- A host sharing one sink across concurrent sessions owns any required
  external synchronization.
- A sink must not re-enter the same execution while its own callback is
  active. Existing execution-ownership/busy protection must reject such an
  attempt; a callback must not mutate guest memory underlying a borrowed
  view.

### 31.3.6 Input limit

`WirRuntimeOptions` carries `ulong logInputLimit`, in source bytes/code units
per `LOG`. Zero selects the default of 480. A positive value is rounded up
to the next multiple of 24. The implementation maximum is 1,048,584 bytes —
the smallest multiple of 24 at least 1 MiB — and a larger requested value is
rejected wherever runtime options or CLI arguments are validated.

The limit bounds how much *source* input is considered, not the size of the
rendered value: hexadecimal expansion, `<NUL>` replacement,
`<NULL[length]>`, and `...` may make a rendered callback larger than `L`
bytes. `UTF8_Z` alone may inspect one additional code unit (`L + 1`) to
distinguish an exact-limit string from a truncated one; scalar kinds are
unaffected by the limit entirely. Every size calculation in this section
uses checked arithmetic. A configuration whose bounded scratch space cannot
be allocated may cause that one log to be silently omitted (Section 31.3.3);
it never causes a deliberate trap.

### 31.3.7 Feature and format version

Any module containing `LOG` declares required `WirFeature.LOGGING = 6` — the
next unused `WirFeature` value after `CONDITIONS = 5`. This document's own
format minor advances from 0.1 to 0.2; the major version is unchanged. A
consumer that does not recognize `WirFeature.LOGGING` rejects the image
before binding or execution, exactly like any other unknown required
feature; an existing 0.1 image without `LOG` retains its current meaning
under 0.2 consumers. A producer derives the feature from actual retained
`LOG` instructions rather than requiring it in every module.

# 32. Reserved and future instructions

Opcodes `F0-FE` are reserved for future standardized portable instructions. Opcode `FF` is always invalid and must cause verification failure.

Interpreter-private fused operations, adaptive opcodes, direct handler pointers, and expanded native-size instructions must not appear in a canonical module unless standardized in a later format version. An implementation may use such forms internally only if it accepts the memory and immutability trade-off; Waystone version 1 does not require or recommend creating a second instruction image.

# 33. Interpreter implementation

## 33.1 Loader and binder sequence

A recommended interpreter startup sequence is:

```text
map immutable module image
        |
verify container and instruction stream
        |
select semantic profile and target binding
        |
bind extension classes and primitive/pointer types
        |
compute aggregate, array, and bit-field layouts
        |
evaluate constant-expression DAG
        |
run late constraints
        |
build switch tables and access/conversion plans
        |
allocate globals and materialize initializers
        |
resolve imports and create stable slots
        |
select dispatch families
        |
execute entry function
```

No step translates every MIR instruction. Failure before the final step is a load/bind diagnostic, not a program trap.

## 33.2 Direct execution of abstract type operations

An instruction such as:

```text
ADD.S r3, r1, r2
```

uses the static register type to select a bound execution class. If the registers have type `c_int` and the selected target/profile maps `c_int` to signed 32-bit arithmetic, the interpreter's dispatch setup selects the same implementation that a concrete `ADD.I32.NSW` operation would use.

A possible two-dimensional handler table is:

```c
Handler dispatch[OPCODE_COUNT][EXEC_CLASS_COUNT];

/* During target setup. */
dispatch[OP_ADD_S][EC_C_INT]  = op_add_s32;
dispatch[OP_ADD_S][EC_C_LONG] = op_add_s64;
dispatch[OP_LOAD][EC_ROM_I16] = op_avr_flash_load16;
```

The execution loop pays the dispatch lookup it already needs; it does not test `sizeof(int)` on each addition.

An alternative is to generate separate target-model interpreter loops, for example `interpret_ilp32`, `interpret_lp64`, and `interpret_llp64`, with the common C arithmetic classes compiled directly into each loop. Benchmarking should determine the best approach.

## 33.3 Baseline switch dispatch

A portable baseline is:

```c
for (;;) {
    uint32_t word = load_instruction(pc++);
    uint8_t op = word & 0xff;
    uint8_t a  = (word >> 8) & 0xff;
    uint8_t b  = (word >> 16) & 0xff;
    uint8_t c  = (word >> 24) & 0xff;

    switch (op) {
        case OP_ADD_S:
            execute_add_s(frame, a, b, c);
            break;
        /* ... */
    }
}
```

Field extraction should compile to a few shifts or byte loads. Because every instruction is four bytes, there is no length decoder, alignment scan, or variable-PC increment.

## 33.4 Computed-goto dispatch

On compilers that support labels as values, direct-threaded dispatch may reduce branch-prediction and loop overhead:

```c
#define NEXT() do {                         \
    word = load_instruction(pc++);          \
    goto *dispatch_table[OP(word)];         \
} while (0)

op_add_s:
    handlers.add_s[reg_class[A(word)]](...);
    NEXT();
```

The originating design recommends benchmarking a conventional switch against computed goto because the winner depends on host CPU, compiler, and opcode mix. [R1]

## 33.5 Avoiding per-instruction target tests

Target-dependent decisions should be moved to binding structures:

- `c_int` arithmetic chooses a handler family once;
- a field descriptor stores the bound offset and access plan;
- a pointer conversion descriptor stores its conversion function or compact operation code;
- a switch descriptor stores its final dispatch table;
- a bound constant table stores the final scalar value;
- a memory access descriptor stores the address-space handler;
- a local/global reference stores its resolved object slot; and
- a callsite stores its stable target slot and marshaling plan.

The hot handler performs a small indexed lookup only when the operation is inherently per-entity. It should not repeat type layout, symbol search, extension matching, or constraint evaluation.

## 33.6 Compact hot side tables

Function-local tables should reference small, cache-friendly bound records. For example:

```c
struct BoundFieldAccess {
    uint32_t byte_offset;
    uint16_t access_class;
    uint16_t flags;
};
```

A compact `LOAD.FIELD` handler can then be approximately:

```c
BoundFieldAccess f = frame->version->field_access[C(i)];
VMAddress p = regs[B(i)];
regs[A(i)] = load_scalar(p + f.byte_offset, f.access_class);
```

AOT compilation sees the original field identity and is free to delay offset materialization until after optimization.

## 33.7 Register and frame stacks

A recommended runtime maintains:

- a contiguous stack of `ValueSlot` register banks;
- a compact stack of frame records;
- a frame-local fixed-object arena; and
- a dynamic-local arena for VLAs and `alloca`.

On call:

1. reserve the callee's declared register count;
2. initialize parameter registers;
3. mark other registers indeterminate in checked mode;
4. allocate the fixed local frame according to the bound local layout;
5. record caller, call PC, and result destination; and
6. begin executing the exact `FunctionVersion` loaded from the stable slot.

On return, the runtime copies the result, releases dynamic and fixed frame storage, rewinds the register stack, and resumes the recorded caller PC.

## 33.8 Memory representation strategies

A runtime may choose among several strategies.

### Flat direct-address arena

Reserve one or more host virtual-memory regions and represent ordinary VM pointers as host addresses or offsets. This is fast for modern flat targets but must not be used for target pointer classes whose semantics do not fit.

### Object-handle plus offset

Represent pointers as object IDs and offsets. This simplifies bounds, lifetime, provenance, and shadow tracking, but may make every load more expensive.

### Hybrid

Use direct addresses for the default data class and opaque target-specific values for extended address spaces or pointer flavours. This is recommended where ordinary C code should stay fast while legacy/embedded features remain correct.

### Segmented/banked representation

Use packed segment/bank/tag plus offset values and target handlers. Near/far/huge arithmetic, normalization, and conversion are implemented in the bound pointer operations.

## 33.9 Default and extended memory paths

The common `LOAD`/`STORE` opcodes should target the fastest default data-pointer class. `LOAD.X`/`STORE.X` and bound access descriptors handle exceptional spaces.

This avoids making every ordinary load perform a generic address-space switch while still preserving semantic memory distinctions in the MIR type system.

## 33.10 Calls

Direct calls should cache the address of a stable `FunctionSlot`, not the current version. The handler then performs one load of `slot->current`, allowing replacement without patching callers.

Contiguous argument registers avoid constructing an argument array. Aggregate copy plans and variadic metadata are prebound in the callsite.

Native/import calls should use generated or cached signature thunks. Reflection-like generic marshaling is acceptable for cold imports but should not be imposed on hot interpreted-to-interpreted calls.

## 33.11 Switch execution

The binder selects a representation based on case density, range, and target/runtime policy:

- dense direct target array;
- sorted values plus binary search;
- linear small-case vector;
- hash table; or
- a target-specialized perfect hash.

The `SWITCH` handler uses the selected structure. No uniqueness checking occurs at execution time.

## 33.12 Persistent binding cache

A runtime may serialize target-binding results keyed by:

```text
module content hash
semantic profile version
target binding identity and version
extension package versions
runtime ABI version
```

The cache may contain bound type layouts, field offsets, constant values, switch tables, conversion/access plans, and resolved stable-runtime symbols. Process-specific addresses and native library handles generally require rebinding.

The canonical module remains authoritative. A cache mismatch or validation failure causes ordinary rebinding.

# 34. Debugger implementation

## 34.1 Stack trace

The interpreter owns an explicit frame chain. A stack trace walks `current_frame -> caller` and uses:

- each frame's exact `FunctionVersion`;
- the top frame's current PC;
- each callee frame's recorded caller call-PC; and
- the function's PC-to-source side table.

No native stack unwinding, frame-pointer heuristic, or platform-specific DWARF CFA calculation is required for interpreted frames.

Hot replacement is naturally handled because an active frame retains the old version's code and debug metadata even after the stable slot points to a new version.

## 34.2 Local inspection

Each source variable has a typed location list:

```text
[pc_begin, pc_end) -> register rN
[pc_begin, pc_end) -> fixed-frame byte offset
[pc_begin, pc_end) -> dynamic object descriptor
[pc_begin, pc_end) -> constant expression
[pc_begin, pc_end) -> unavailable
```

At a stop PC, the debugger selects the applicable location, reads the frame register or memory object, and formats it using the bound type layout.

Address-taken variables usually remain in frame memory. Optimized scalars may move between registers or become constants. A producer should preserve stable locations in debug-oriented builds where practical.

## 34.3 Global inspection

Debug names resolve to `GlobalSlot` identities through module and lexical-scope metadata. The slot supplies the current bound address, type, placement, size, and module. The debugger reads through the appropriate address-space handler rather than assuming ordinary host memory.

Static locals are globals with function/local scope metadata and stable storage duration.

## 34.4 Breakpoints with immutable code

The preferred immutable-image design uses:

- a per-function or module PC breakpoint bitmap;
- a normal dispatch loop with no breakpoint check; and
- a debug dispatch loop or instrumented handler set that checks the bitmap.

Entering debug mode switches the affected thread or runtime instance to the debug loop. Normal execution therefore pays no breakpoint-check cost.

An optional copy-on-write runtime may patch an opcode to `DEBUG.TRAP` and retain the displaced instruction. This can be faster in debug mode but prevents sharing the patched page and is not the default Waystone model.

## 34.5 Single stepping

Single-step mode can be implemented by the debug loop stopping after one instruction, after the next source statement ID, or after call/return according to debugger policy. Step-over installs temporary PC stops at the next statement and return continuation.

## 34.6 Read-before-write tracking: registers

A checked frame contains a 256-bit register initialization bitmap:

```c
uint64_t initialized[4];
```

At entry, parameter registers are initialized; others are clear. Every producing instruction sets its destination bit. `UNDEF` clears it. Checked handlers verify all source-register bits before use.

Normal handlers contain no checks. Enabling read-before-write switches to a checked handler set or checked interpreter loop.

## 34.7 Read-before-write tracking: memory

Tracked memory has shadow initialization state, recommended as one bit per target byte. Rules include:

- fixed automatic and `malloc` storage begins uninitialized;
- `calloc`, BSS semantic zero initialization, and explicit stores mark bytes initialized;
- scalar loads require all bytes of the typed representation to be initialized, subject to target padding/trap rules;
- `MEMCPY`, `MEMMOVE`, and `OBJECT.COPY` copy shadow bits without trapping merely because padding is indeterminate;
- `MEMSET` marks destination bytes initialized;
- lifetime end invalidates the object's shadow range; and
- placement/address-space helpers must update shadow state or declare that tracking is unavailable.

This catches uninitialized arrays and address-taken locals without burdening normal execution.

## 34.8 Use-after-lifetime and bounds

An object-handle or shadow-region runtime can additionally track live ranges, allocation generations, and one-past pointers. Extended checks may diagnose use-after-return, VLA lifetime errors, out-of-bounds pointer arithmetic, and invalid pointer subtraction.

These are optional checked-runtime features; the canonical MIR exposes sufficient object and pointer identity to support them.

## 34.9 Debug expression evaluation

A debugger should evaluate expressions through a side evaluator rather than injecting arbitrary instructions into the immutable function stream. It may use bound types, constant-expression evaluation, safe memory reads, and controlled intrinsic calls.

# 35. Hot replacement and version lifetime

A replacement operation creates a new immutable `FunctionVersion`, verifies and binds it, and atomically updates the stable slot. Existing frames continue with the old version. New calls enter the new version.

A version may be reclaimed only after:

- no active frame references it;
- no debugger operation references its metadata;
- no profiler/coverage buffer requires its PC identities; and
- no stale native thunk points directly to it rather than the stable slot.

Global replacement is more difficult because object identity, layout, active pointers, and initializer state may change. Waystone does not require transparent arbitrary global-layout replacement. A runtime may support compatible replacement where type, size, address-space, and placement contracts remain stable.

# 36. Interpreter performance guidance

## 36.1 Optimize useful work per dispatch

The central performance metric is semantic work per interpreter dispatch, not minimum bytes per operation. The original bytecode design explicitly prioritizes reducing dispatch count over constructing an extremely compact stack stream. [R1]

Recommended compact semantic operations include:

- immediate arithmetic;
- field load/store retaining field identity;
- compare-and-short-branch;
- direct global/local access;
- direct calls with prebound callsites; and
- one-instruction switch dispatch.

## 36.2 Avoid overly generic opcodes

Do not replace typed semantic operations with a general `BINARY_OP(operator, type, mode)` that requires multiple secondary switches in the hot loop. Static register types and opcode families should lead directly to an execution handler.

## 36.3 Limit canonical superinstructions

Canonical superinstructions should be common, semantically clear, and easily decomposed by AOT. `LOAD.FIELD`, `ADDI`, and compare-and-branch meet this standard. Highly accidental combinations such as `LOADK_FIELD_ADD_BRANCH` should remain interpreter-private experiments, if used at all.

## 36.4 Do not predecode by default

Expanding each 4-byte instruction into a 16- or 32-byte native record can reduce decoding and reference lookup but can severely damage instruction-cache density, allocate a second code image, prevent zero-copy execution, and complicate canonical PCs.

Waystone therefore keeps immutable direct execution as the default. An implementation may benchmark optional predecoding for particular workloads, but it is outside the portable contract and should not be assumed faster.

## 36.5 Profile realistic C code

Performance work should measure:

- dispatch cost and prediction;
- register stack and frame allocation;
- common load/store and field paths;
- call and return frequency;
- switch representation;
- side-table cache locality;
- extended address-space frequency;
- debug/check mode overhead; and
- instruction-image sharing and startup cost.

Synthetic arithmetic loops alone are not sufficient.

# 37. Runtime safety and sandboxing

Waystone does not require a sandbox, but its explicit verifier, symbolic objects, address spaces, and import tables make one practical.

A sandboxed runtime may:

- use object-handle pointers rather than host pointers;
- bound every access to a module-owned arena;
- prohibit native imports except approved capabilities;
- virtualize device and file services;
- restrict placement/address-space extensions;
- reject pointer/integer conversions;
- cap frame depth, dynamic allocation, and global size; and
- enforce execution budgets.

These policies are runtime constraints layered over the same MIR. An unrestricted native AOT backend may make different choices while retaining language semantics.

# 38. AOT compiler architecture

## 38.1 Front-end responsibility

The AOT compiler consumes verified Waystone IR, not C source. It must not redo source parsing, macro expansion, overload-like declaration resolution, or usual arithmetic conversions. It begins with typed operations, symbolic objects, control flow, constants, constraints, and extension semantics.

## 38.2 Target binding

The AOT compiler performs the same semantic binding required by the interpreter:

- verify semantic-profile compatibility;
- bind extension entities;
- choose pointer and target-sized integer representations;
- lay out aggregates, arrays, bit-fields, globals, and local objects;
- evaluate constant-expression DAGs;
- check all target-dependent constraints;
- bind address-space and conversion operations; and
- validate calling and placement classes.

A target-dependent diagnostic therefore occurs before native code generation, just as it would occur before interpreted execution.

## 38.3 CFG construction

The compiler divides each function into basic blocks at:

- entry;
- branch and switch targets;
- instructions following terminators; and
- exception/nonlocal-control boundaries introduced by intrinsics.

Edges are obtained from `JMP`, conditional branches, `SWITCH`, `BR.BOUND`, returns, tail calls, and intrinsic control effects.

Bound branches and constant switches should be simplified before or during CFG construction.

## 38.4 Lifting mutable registers to SSA

Waystone virtual registers are mutable locations. The AOT compiler computes reaching definitions and inserts phi nodes at control-flow merges.

Example Waystone IR:

```text
MOV      r3, r1
BR.ZERO  r0, else
ADD.S    r3, r3, r2
JMP      done
else:
SUB.S    r3, r3, r2
done:
MUL.S    r4, r3, r5
```

Internal SSA:

```text
then_v = add.s r1, r2
else_v = sub.s r1, r2
join_v = phi(then_v, else_v)
result = mul.s join_v, r5
```

The canonical MIR needs no `PHI` opcode and the interpreter avoids phi dispatches.

## 38.5 Memory promotion

Compiler spill locals, non-address-taken scalar locals, aggregate temporaries that can be scalarized, and parameter copies may be promoted into SSA where legal. Source-visible address identity, volatile semantics, setjmp/longjmp exposure, and extension requirements constrain promotion.

## 38.6 Preserving C semantic information

The AOT internal IR should retain or derive:

- signed no-overflow flags from `.S` operations;
- modulo semantics from `.W` operations;
- exact source types and integer promotion results;
- pointer address space and flavour;
- object/field identity before offset lowering;
- alignment and bounds facts;
- volatile accesses;
- restrict/alias scopes;
- lifetime markers;
- target-constant assumptions;
- intrinsic memory effects; and
- source locations for diagnostics and debug information.

Prematurely converting every pointer to an integer or every field to a byte address would lose useful optimization facts.

## 38.7 Optimization

Ordinary native optimizations may include:

- constant propagation and folding;
- dead-code and dead-store elimination;
- common subexpression elimination;
- scalar replacement of aggregates;
- loop transformations;
- strength reduction;
- alias-based load/store optimization;
- inlining across stable slots when replacement policy permits;
- devirtualization of direct/indirect calls;
- switch lowering;
- pointer arithmetic simplification; and
- target instruction selection.

The compiler must respect hot-replacement and mixed-mode policies. A direct call through a replaceable `FunctionSlot` cannot be permanently inlined or bound to one version unless the artifact's deployment mode explicitly disables replacement or supplies invalidation/versioning.

## 38.8 ABI lowering

Waystone calls are semantic calls. After optimization, the backend classifies each argument and result under the selected native ABI.

It decides:

- integer and floating argument registers;
- stack argument layout;
- shadow/home areas;
- aggregate splitting or indirect copies;
- hidden result pointers;
- variadic register-save rules;
- callee-saved and caller-saved machine registers;
- stack alignment and red zones;
- code-pointer descriptors and interworking;
- symbol naming and visibility; and
- function prologue/epilogue.

These decisions do not alter canonical Waystone.

## 38.9 Address-space and pointer lowering

For each bound address space and pointer flavour, the backend lowers:

- pointer values and nulls;
- loads and stores;
- element arithmetic and subtraction;
- comparisons and normalization;
- pointer conversions;
- function-pointer calls; and
- placement and relocation rules.

A flat target may erase extension distinctions after proving them semantically equivalent. A legacy or embedded target may select special instructions or helpers.

## 38.10 Object and relocation emission

The backend emits the native platform's object format, sections, symbols, unwind records, relocations, TLS records, exception metadata if required, and debug format.

Symbolic initializers become native data and relocations. Placement classes select sections, banks, overlays, memory regions, or linker-script attributes. Read-only address spaces may use distinct object sections or firmware image records.

## 38.11 Libraries and imports

Waystone does not prescribe one libc binary interface. The selected target package binds standard-library symbols and compiler runtime helpers to:

- native libraries;
- statically linked runtime objects;
- firmware APIs;
- interpreter services; or
- module-provided implementations.

The same source-level call may therefore become a native ABI call in AOT output and a typed service invocation under interpretation.

## 38.12 Debug output

The AOT compiler converts Waystone line, scope, type, variable, and location metadata into the target debugger format, such as DWARF or CodeView/PDB. Native register allocation and optimization produce new location lists, but the source identities originate in the module.

## 38.13 Whole-AOT and mixed modes

In **whole-AOT mode**, stable slots may be resolved to direct native symbols, calls may be optimized aggressively, and the interpreter runtime may be absent.

In **mixed mode**, exported and replaceable functions retain stable slots. Native entry and exit thunks marshal between Waystone semantic calls and the native ABI. The AOT compiler may still optimize internal non-replaceable calls directly.

# 39. Native lowering examples: modern targets

The examples in this section illustrate the distinction between semantic MIR and backend ABI lowering. Exact platform revisions are governed by the cited ABI documents.

## 39.1 Common source and MIR call

Source:

```c
long combine(int a, double b, void *p);
long x = combine(i, d, p);
```

Canonical call preparation might be:

```text
MOV      r21, ri
MOV      r22, rd
MOV      r23, rp
CALL.D   r20, #combine_callsite
MOV      rx, r20
```

The callsite records the source function type and three argument types. It does not name native argument registers.

## 39.2 System V AMD64

A System V AMD64 backend classifies the arguments and commonly places integer/pointer-class arguments in `RDI`, `RSI`, `RDX`, `RCX`, `R8`, and `R9`, with floating arguments in vector registers subject to ABI classification. [R5]

For the example, a straightforward lowering can place:

```text
a -> EDI
b -> XMM0
p -> RSI
result -> RAX
```

The backend may keep values in other registers before the call and insert only the required final moves. The Waystone call-base registers have no native significance.

## 39.3 Microsoft x64

The Microsoft x64 ABI uses four parameter register positions, with integer/pointer values in `RCX`, `RDX`, `R8`, and `R9`, floating values in `XMM0-XMM3` according to position, and caller-provided home/shadow space. Aggregates have ABI-specific indirect or value rules. [R4]

The same semantic call may lower approximately to:

```text
a -> ECX
b -> XMM1          /* second argument position */
p -> R8
caller reserves shadow space
result -> RAX
```

This differs from System V while consuming identical Waystone IR.

## 39.4 AArch64 AAPCS64

AAPCS64 uses `r0-r7` (`x0-x7`/`w0-w7`) for general parameter/result values and `v0-v7` for floating/SIMD parameter/result values; `r8` has a special role for an indirect result location. [R3]

A typical lowering is:

```text
a -> w0
b -> d0 or ABI-selected FP slot
p -> x1
result -> x0
```

The backend applies AAPCS64's aggregate and homogeneous aggregate rules after Waystone type layout.

## 39.5 Aggregate return

Source:

```c
struct Pair make_pair(int x, int y);
```

Waystone uses semantic aggregate return:

```text
ADDR.LOCAL r20, #result_pair
MOV        r21, rx
MOV        r22, ry
CALL.D     r20, #make_pair_callsite
```

Possible native outcomes include:

- return two small integer fields in registers on an ABI that classifies the aggregate that way;
- pass a hidden result pointer in an ABI-defined register such as AAPCS64's indirect-result convention; or
- pass a hidden pointer using a platform-specific parameter and return it or no value.

The canonical MIR does not commit to any one choice.

# 40. Native lowering examples: legacy segmented x86

Legacy 16-bit x86 C implementations commonly distinguish near, far, and huge pointers and near versus far calls. Open Watcom's documented memory models, for example, use 16-bit near offsets, 32-bit segment:offset far pointers/calls, and normalized huge-pointer arithmetic. [R6]

## 40.1 Types

A source dialect might map:

```c
int _near *n;
int _far  *f;
int _huge *h;
```

into:

```text
ptr<c_int, x86:data, openwatcom-x86:near>
ptr<c_int, x86:data, openwatcom-x86:far>
ptr<c_int, x86:data, openwatcom-x86:huge>
```

A selected 16-bit target binding may define:

```text
near: 16-bit offset relative to default data segment
far:  32-bit segment:offset
huge: 32-bit segment:offset with canonical normalization
```

A modern flat AOT target may collapse all three to one native pointer if required range, null, conversion, and comparison semantics remain faithful.

## 40.2 Pointer increment

Source:

```c
f += 3;
```

MIR:

```text
PADD.I8 rf, rf, 3
```

The 16-bit far-pointer backend scales by `sizeof(int)`, updates offset and segment according to its far arithmetic contract, and preserves the chosen non-huge representation semantics. A huge-pointer binding additionally normalizes so equivalent physical addresses receive a canonical representation.

No target-independent byte offset or segment arithmetic appears in the MIR.

## 40.3 Near-to-far conversion

Source:

```c
f = n;
```

MIR:

```text
PTR.CONVERT rf, rn, #near_to_far_implicit
```

The descriptor records source and destination pointer types and that the conversion was implicit. The target binding may construct a far pointer from the default data segment plus near offset. A target whose dialect forbids the implicit conversion rejects the module unless the source included an explicit cast and the extension rules permit it.

## 40.4 Far function call

A function type with calling class `x86:far-call` and code-pointer flavour `x86:far` remains semantic in Waystone. The x86-16 backend emits a far call and far return convention. A flat backend may use an ordinary call only if that preserves the extension contract.

# 41. Native lowering examples: AVR program memory

GCC's AVR named address-space model illustrates why address spaces belong in pointer types: `__flash` pointers can be 16-bit and program-memory loads use special `LPM`-class operations, while `__memx` provides a wider space with different access rules. [R7]

## 41.1 ROM pointer type

Source extension:

```c
const __flash char *p;
char c = *p;
```

MIR types and instruction:

```text
rp : ptr<const c_char, avr:flash, core:default>
rc : c_char

LOAD.X rc, rp, #avr_flash_char_access
```

Interpreter binding selects an AVR-flash emulation handler or firmware memory service. AVR AOT lowering emits the target program-memory load sequence. A flat host target used for testing may map the flash object into a read-only arena and bind the access to an ordinary read while preserving write prohibition.

## 41.2 Wider program-memory pointer

A `__memx` pointer can bind to a wider representation and different helper sequence. `PADD`, comparison, null, `PTR.CONVERT`, and `LOAD.X` all dispatch through that bound pointer/access class without changing the canonical instruction stream.

# 42. Native lowering examples: 8051 memory spaces

8051 C implementations commonly expose multiple memory spaces such as `data`, `idata`, `xdata`, `pdata`, and `code`, together with generic tagged pointers and conversions that may truncate or attach tags. Keil documents distinct conversion behaviour between generic and memory-specific pointers. [R8]

## 42.1 Specific memory pointers

```c
unsigned char xdata *xp;
unsigned char data  *dp;
```

become distinct pointer types:

```text
ptr<c_uchar, 8051:xdata, core:default>
ptr<c_uchar, 8051:data,  core:default>
```

Their widths, access instructions, and ranges are target-bound. An `xdata` load uses `LOAD.X` with an xdata access descriptor; a common data-space load may use a specialized default handler in a target-specific interpreter.

## 42.2 Generic tagged pointer

A generic pointer flavour can contain a memory-space tag plus address payload:

```text
ptr<c_uchar, 8051:generic, 8051:generic-tagged>
```

`PTR.CONVERT` from a specific pointer to generic attaches the appropriate tag. Conversion from generic to a narrow specific class may validate the tag and truncate according to the selected dialect. The legality and implementation remain in conversion descriptors.

## 42.3 Calling classes and register banks

An 8051 dialect can model an interrupt function or fixed register-bank function through a `CallingClassId`. AOT lowering selects the required prologue, register bank, and return instruction. An interpreter records the class semantically and can emulate its externally visible effects or reject hardware-only entry modes that cannot be represented in the selected execution environment.

# 43. Native lowering examples: PIC and placement qualifiers

Microchip documentation distinguishes qualifiers that constrain a pointer's target space, such as `__rom`, from qualifiers that place the object itself, such as `__near`, `__eeprom`, or persistent-storage annotations. [R9]

## 43.1 Pointer target versus pointer object placement

Source:

```c
const __rom char *table_ptr;
__near unsigned counter;
```

MIR:

```text
table_ptr type:
    ptr<const c_char, pic:rom, core:default>
    object placement: core:default

counter type:
    c_uint
    object placement: pic:near-data
```

The pointer may itself live in ordinary RAM while designating ROM. The integer has no special pointer type but must be allocated in near data. Treating all three source qualifiers as one opaque attribute would lose this distinction.

## 43.2 Static initializer

```c
static const __rom char table[] = "ABC";
static const __rom char *p = table;
```

The table global has ROM placement/address-space semantics. The initializer for `p` is a symbolic address constant to the table. Interpretation allocates it in the bound ROM region and writes the target pointer representation; AOT emits the correct program-memory section and relocation.

# 44. Complete lowering examples

## 44.1 Structure field update

Source:

```c
struct Pair {
    int x;
    int y;
};

int bump(struct Pair *p, int amount)
{
    p->y = p->x + amount;
    return p->y;
}
```

Function registers:

```text
r0 : ptr<struct Pair, core:data, core:default>   /* p */
r1 : c_int                                      /* amount */
r2 : c_int                                      /* temporary/result */
```

Waystone IR:

```text
LOAD.FIELD  r2, r0, #Pair.x
ADD.S       r2, r2, r1
STORE.FIELD r2, r0, #Pair.y
RET         r2
```

For an LP64 interpreter binding, field descriptors may resolve to offsets 0 and 4 and handlers operate on 32-bit `c_int`. For a native AOT backend, field identity remains available until layout and optimization; the final machine code may use direct addressing and avoid reloading `p->y` because `r2` already contains the return value.

## 44.2 Target-dependent array and switch

Source extension permitting late pointer size:

```c
static char buffer[sizeof(void *) - 4];

int classify(int x)
{
    switch (x) {
        case sizeof(void *): return 1;
        case 8:              return 2;
        default:             return 0;
    }
}
```

Metadata:

```text
C1 = SIZEOF(ptr<void>)
C2 = SUB(C1, 4)

Array buffer count = C2
constraint POSITIVE(C2)

Switch cases:
    C1 -> case_pointer_size
    8  -> case_eight
constraint UNIQUE_AFTER_CONVERSION(cases, c_int)
```

On a 32-bit pointer target:

```text
C1 = 4
C2 = 0
```

Binding fails because the array count is not positive. The switch itself would have unique values.

On an 8-byte pointer target:

```text
C1 = 8
C2 = 4
```

The array is valid, but the switch fails because both cases convert to `c_int` value 8. There is no target on which this exact module binds successfully. The diagnostics identify the independent constraints and source locations.

This illustrates why constraints are attached to constructs and evaluated after the shared constant graph, rather than encoded as ad hoc startup code.

## 44.3 Target-dependent branch

Source:

```c
if (sizeof(void *) == 8)
    use_wide_table();
else
    use_narrow_table();
```

Waystone may use:

```text
BR.BOUND #pointer_width_branch
```

The descriptor contains the pure condition and both target PCs. The interpreter binder stores the selected PC. The AOT compiler selects the block and removes the other path.

## 44.4 VLA

Source:

```c
int sum_vla(int n)
{
    int a[n];
    /* ... */
}
```

Possible lowering:

```text
STACK.MARK  r10
SEXT        r11, r0                  /* target-sized n */
LOAD.BC     r12, #sizeof_c_int
MUL.W       r13, r11, r12            /* checked/assumed valid size */
ALLOCA.BYTES r15, r13, #0
/* r15 is pointer to first element */
...
STACK.RESET r10
RET         rResult
```

A producer inserts appropriate checks or assumptions for negative/overflowing VLA bounds according to source semantics. The interpreter allocates from dynamic frame storage; AOT emits a dynamic stack allocation or another target strategy.

## 44.5 Variadic call

Source:

```c
printf("%d %f\n", i, f);
```

After default argument promotions, the callsite records:

```text
fixed argument 0: ptr<const char>
variadic 1: c_int
variadic 2: f64       /* float promoted to double */
```

Waystone arguments are contiguous. The interpreter's native `printf` thunk builds the host ABI call or routes to a VM libc implementation. A System V AMD64 AOT backend and a Windows x64 AOT backend apply their distinct variadic classification and register-save/home rules from the same descriptor.

## 44.6 Read-only address-space field

Source extension:

```c
struct Header {
    unsigned short size;
    unsigned char flags;
};

const __flash struct Header *h;
unsigned short n = h->size;
```

Waystone can use a single semantic access:

```text
LOAD.FIELD rN, rH, #flash_Header_size
```

The descriptor binds both field layout and flash access mechanism. AVR AOT may emit multiple program-memory byte loads and combine them according to target endianness. A host interpreter may access a read-only mapped object. No rewritten lower-level bytecode is required.

# 45. Front-end producer guidance

## 45.1 Perform C semantic lowering once

The producer should emit instructions only after resolving:

- promotions and arithmetic common types;
- signed versus unsigned operation selection;
- lvalue/rvalue and decay conversions;
- scalar truth conversion;
- short-circuit control flow;
- sequence requirements and volatile ordering;
- pointer type compatibility known independently of target extensions;
- source diagnostics not dependent on late values; and
- aggregate field identities and source parameter types.

## 45.2 Preserve target-sensitive facts

Do not replace:

```text
sizeof(T)          with a guessed literal
offsetof(S, f)     with a guessed byte offset
field S.f          with raw pointer addition
semantic CALL      with an interpreter ABI sequence
near/far/ROM       with opaque attributes
signed C add       with unconditional wrapping add
```

when those choices affect native AOT or target binding.

## 45.3 Register allocation

The producer performs a lightweight virtual-register allocation. A function whose values fit the first 256 registers needs no prefix, so it should prioritize:

- source parameters and frequently used locals;
- common expression temporaries;
- contiguous argument ranges at calls; and
- stable debug locations in debug builds.

When pressure exceeds 255 registers, use registers above 255 through the register bank prefix, which costs one extra word for each instruction that names one. Past 65535 registers, spill to typed local objects using `LOAD.LOCAL`/`STORE.LOCAL`. Mark compiler spills so AOT can re-promote them.

## 45.4 Control flow

Waystone has no phi instructions. The producer may assign the same virtual register on different predecessor paths and use it after the merge, provided every defined path initializes it. The verifier may perform definite-assignment analysis optionally; checked execution catches dynamic read-before-write.

## 45.5 Field and access descriptors

Use function-local descriptor tables to preserve semantic identity while keeping instruction operands compact. Deduplicate identical field/access/conversion descriptors within a function.

## 45.6 Undefined behaviour and checks

A producer targeting ordinary C emits `.S`, pointer operations, and assumptions that retain C's defined-domain contracts. A sanitizer or checked build may insert explicit tests and `TRAP`s before operations.

Do not silently convert every signed operation to wrapping form merely because the interpreter's host language makes wrapping convenient; doing so would weaken AOT optimization semantics.

## 45.7 Library operations

Recognized C library functions may remain ordinary imports or be expressed as semantic intrinsics when doing so preserves important behaviour, such as raw memory copying, varargs setup, setjmp/longjmp, or target address-space access.

# 46. Target package interface

A target package should expose a versioned interface conceptually equivalent to:

```c
struct TargetBindingV1 {
    TargetIdentity identity;

    bool (*accept_profile)(const SemanticProfile *);

    BindResult (*bind_address_space)(ExtensionId, BoundAddressSpace *);
    BindResult (*bind_pointer_flavour)(ExtensionId, BoundPointerFlavour *);
    BindResult (*bind_placement_class)(ExtensionId, BoundPlacement *);
    BindResult (*bind_calling_class)(ExtensionId, BoundCallingClass *);
    BindResult (*bind_intrinsic)(IntrinsicId, BoundIntrinsic *);

    BindResult (*layout_type)(TypeId, BoundType *);
    BindResult (*layout_field)(FieldId, BoundField *);
    BindResult (*bind_conversion)(ConversionDescriptorId, BoundConversion *);
    BindResult (*bind_access)(AccessDescriptorId, BoundAccess *);

    BindResult (*place_global)(GlobalId, BoundGlobal *);
    BindResult (*resolve_import)(ImportId, BoundSymbol *);

    HandlerFamily (*interpreter_handlers)(ExecutionClass);
    AOTLowering    (*aot_lowering)(SemanticOperation, ExecutionClass);
};
```

The real API may be object-oriented, table-driven, generated, or internal. What matters is that one semantic binding definition can support both interpreter handlers and AOT lowering without contaminating the canonical module with host pointers.

# 47. Diagnostics

Every verification or binding failure should report:

- module and function/object identity;
- source file, line, and column where available;
- semantic construct or instruction PC;
- selected target identity;
- failed constraint or extension requirement;
- evaluated late values involved; and
- related source locations, such as both duplicate switch cases.

Examples:

```text
error: module cannot bind to target x86-ilp32
  array 'buffer' has target-dependent bound 0
  expression: sizeof(void*) - 4
  required: bound > 0
```

```text
error: duplicate case value after target binding
  controlling type: int
  value: 8
  first case: parser.c:120
  second case: parser.c:123
```

```text
error: unsupported pointer conversion for target avr5
  from: ptr<char, avr:memx>
  to:   ptr<char, avr:flash>
  conversion: implicit
```

# 48. Versioning and evolution

## 48.1 Format version

WIR is under development at major version zero. A format change advances the minor
version, including incompatible container or instruction changes. Both readers
require the exact implemented version; older images must be rebuilt. Reaching
version 1.0 is a separate stability decision, not an automatic consequence of a
format change.

Draft 0.2 advances the minor version from 0.1 for exactly this reason: it adds the `LOG` opcode (Section 31.3), the `WirLogKind` enum, and required `WirFeature.LOGGING = 6`, none of which change the meaning of a module that does not use them.

Format 0.4 adds the optional flags word of a `GLOBALS` record (Section 13.2) and declares no feature. An image without a read-only global keeps the records it had; a consumer from before the change rejects the longer records by their size.

Format 0.5 appended a static `function_type: u32` at offset 80 of
`FUNCTION_SIGNATURES`, making each record 84 bytes. It refers to `TYPES.kind FUNCTION`
and its `FUNCTION_TYPES` entry, which is authoritative for return/parameters,
variadic state and calling convention; existing signature fields must agree.
This association remains in metadata-only companions. The implemented
`FUNCTIONS` record remains 60 bytes, with its name StringId at offset 4; it does
not reinterpret that slot as the conceptual `WaystoneFunction.function_type`
shown above. The exact implemented layout is in [container-v1.md](container-v1.md).
No 80-byte legacy reader is provided.

The implemented format 0.6 replaces that duplicated signature with an 8-byte
`FUNCTION_SIGNATURES` association: FunctionId at offset 0 and static function
TypeId at offset 4. Return type, the variable parameter vector, calling
convention and variadic state come only from the associated function type.
Defined signatures support up to 127 fixed parameters. This association is
retained in metadata-only companions; the `FUNCTIONS` record remains 60 bytes.
Readers reject the former 84-byte format rather than guessing its layout.

Format 0.8 is the version of an image that may import a native library's global variable and
that may carry a bound floating-point type, a `BOUND_INT` list of `F32` and `F64` arms with literals held at the lowest
precision among the arms (Section 9.2.1). Both were additions that a 0.7 reader could not verify, so the minor moved and each
reader then accepted exactly 0.8: an image of another format version is rejected with `UNSUPPORTED_FORMAT_VERSION`, "the image
has a format version this tool does not read", and must be rebuilt.

Format 0.9 adds the required dense `PARAMETERS` section (kind 40). Its 20-byte
records carry owner domain, owner ID, physical ordinal, TypeId and optional name
StringId. The complete layout and validation rules are in
[container-v1.md, Physical parameters](container-v1.md#physical-parameters).
Names are declaration information, independent of shared ABI function types.
Every fixed function and function-import parameter is represented, and an absent
name means genuinely unnamed. Companions retain names for their exposed
signatures. This changes which containers are valid; under the pre-1.0 policy,
the format advances from 0.8 to 0.9.
Both readers accept exactly 0.9; old images must be rebuilt, without a legacy
fallback that would treat their missing names as unnamed parameters.
The same format change includes the typed global-subobject source descriptor and address step (kinds 42 and 43),
defined in Section 15. A 0.8 reader cannot interpret these records.

Format 0.10 adds the `NAMED` type kind (11) and the optional `NAMED_VALUES` section (kind 41) of Section 9.3.1, so a
generated C header can name an enumeration or integer newtype. Both readers accept exactly 0.10; old images must be
rebuilt, without a compatibility path.

Format 0.11 adds the `FIELD` owner domain (3) to the `PARAMETERS` section, so the callable slots of an interface
dispatch table keep the names of their parameters. The owner is a struct field whose type is a pointer to a function
type; its records give the name of each fixed parameter of that function type, in the function type's own order and
with its own parameter types. The function type is shared by every slot and every callback of that shape and stays
unnamed; only the field carries names. Both readers accept exactly 0.11; old images must be rebuilt, without a
compatibility path. See [container-v1.md, Physical parameters](container-v1.md#physical-parameters).

Format 0.12 adds the register bank prefix (section 20.7). A function record stores its register count in two bytes at offset 20 and its parameter count at offset 22, a callsite record stores its first argument register and its result and pointer registers in two bytes, and a wide descriptor record is 20 bytes. Both readers accept exactly 0.12; old images must be rebuilt, without a compatibility path. A function that uses only registers below 256 has the same code section as before.

Format 0.13 numbers local objects within their function. A function record stores the row of its first local object at offset 28 and its count of local objects at offset 32, a `LOCAL_OBJECTS` row stores the object's number within its function in its `LocalObjectId` field, and the operand of `ADDR.LOCAL`, `LOAD.LOCAL`, `STORE.LOCAL` and `OBJECT.ZERO` is that number, so the 65535 limit applies to each function and not to the module. Both readers accept exactly 0.13; old images must be rebuilt, without a compatibility path. A module whose functions are numbered the same either way, because only one function has local objects, differs only in the version.

Format 0.14 lets an image define a fact: the second operand of a `FACT` predicate node, zero before, names the predicate that defines the fact, and every consumer takes that definition (see [predicates-v1.md](predicates-v1.md#defined-facts)). Both readers accept exactly 0.14; old images must be rebuilt, without a compatibility path. An image that defines no fact differs only in the version.

Format 0.15 gives two more bits of the `flags` column of the Camp compiler's `camp.flags` metadata a meaning: 2 for a flag the module's code holds the value of, and 4 for a flag only its declaring module configures (see the Camp compiler's `camp-metadata-v1.md`). Both readers accept exactly 0.15; old images must be rebuilt, without a compatibility path. An image whose flags have neither differs only in the version.

Format 0.16 changes the interface tables that the Camp compiler writes, not a record of the format. A witness no longer starts with the size of the implementing type, the slot of a constructor allocates the object as well as constructing it and returns its address, and the slot of a destructor releases the object as well. Code of an older image would call such a slot in the old way, so the minor moved and older images are refused. It also adds the `PUBLIC_DECLARATIONS` section (kind 42) of [container-v1.md](container-v1.md#public-declarations).

Format 0.17 names type and call specifications by their spelling, in the `SPECS` section (kind 43) of
[container-v1.md](container-v1.md#specifications). A record that held a calling convention number now names a call
specification, and what it does comes from the selected target.

## 48.2 Feature declarations

Modules declare required and optional features. A consumer must reject an unknown required feature before executing or compiling the module.

## 48.3 Opcode evolution

New standardized instructions should satisfy at least one of:

- materially reduce interpreter dispatch in common programs;
- preserve semantic information otherwise lost;
- enable a target family that cannot be expressed efficiently through descriptors/intrinsics; or
- provide a clearly verifiable portable operation.

Every new instruction must define static typing, side effects, undefined behaviour, traps, interpreter guidance, and AOT decomposition.

## 48.4 Extension evolution

Namespaced extension IDs include compatibility versions. A target may claim a compatible range or provide an explicit adapter. Semantic changes require a new extension identity or incompatible version.

# 49. Rejected alternatives and rationale

## 49.1 Pure operand-stack bytecode

A stack machine can be compact and easy to generate, but it generally requires more interpreted instructions for loads, pushes, pops, and temporary movement. Waystone uses registers because reducing dispatch count is usually more important for a non-JIT interpreter. [R1]

## 49.2 Fixed VM pointer width and ABI

This would make interpretation straightforward and portable binaries easy, but native AOT would compile a virtual platform rather than target the platform's actual C ABI. It would unnecessarily lock in pointer sizes, struct layout, varargs, and calling conventions.

## 49.3 Direct interpretation of optimizer SSA

SSA with explicit phi nodes is excellent for optimization but awkward as a compact interpreter ISA. It tends to expose fine-grained operations and compiler bookkeeping that increase dispatch or require a more complex executor. Waystone instead lets AOT construct SSA.

## 49.4 Mandatory lowering to interpreter bytecode

Generating a second lower-level stream would duplicate code storage, add startup latency, break zero-copy mapping, complicate PC/debug identity, and potentially harm instruction-cache locality. Binding tables achieve most specialization without copying the instruction image.

## 49.5 Native-size predecoded instruction records

Predecoded handler-pointer records can remove field extraction and table lookups, but may expand four-byte instructions several-fold. They remain an optional runtime experiment, not the canonical architecture.

## 49.6 Opaque target qualifier attributes

An optimizer or verifier cannot safely preserve a string attribute whose meaning may alter pointer width, structure layout, access instructions, conversions, or function compatibility. Address spaces, pointer flavours, placement classes, and calling classes are therefore first-class semantic facets.

## 49.7 Arbitrary startup code for constants

Pure constant-expression DAGs are easier to verify, memoize, cache, order, diagnose, and fold than executable initialization functions. Ordinary startup MIR is reserved for genuinely dynamic initialization extensions, not C static constant evaluation.

## 49.8 General-purpose constraint solver

C's late-invalidity cases fall into a small set of scalar, set, compatibility, initializer, and layout predicates. A general solver would add complexity and attack surface without improving ordinary implementation.

# 50. Prior art and design context

Waystone combines ideas that have appeared separately in successful systems.

- Android DEX is a register-based executable format, and Android ART has interpreted and AOT-compiled DEX. It demonstrates that one register representation can support both execution paths, though DEX defines a virtual platform rather than Waystone's late native-target binding. [R10]
- WebAssembly is a portable abstract machine designed for efficient validation and native compilation, with interpreter implementations also possible. It demonstrates the value of an immutable portable executable format, but again fixes a virtual semantic machine. [R11]
- LLVM IR demonstrates the power of typed compiler IR, target data-layout descriptions, and address spaces, but direct interpretation is not its principal performance design point. Waystone deliberately places SSA construction inside the AOT compiler. [R12]
- Legacy and embedded C compilers demonstrate that pointer qualifiers and memory spaces can change pointer width, conversion rules, load/store instructions, calling sequences, and placement. These semantics cannot safely be discarded at an IR boundary. [R6-R9]

The distinctive Waystone combination is:

```text
immutable fixed-width register code
+ typed semantic operations
+ late pointer/layout/ABI binding
+ pure late constants and constraints
+ first-class target extension facets
+ direct interpretation without code translation
+ AOT lifting to SSA and native ABI lowering
```

# 51. Implementation roadmap

A practical implementation should proceed in stages.

## 51.1 Stage 1: flat reference target

Implement:

- one semantic profile;
- flat little-endian 64-bit pointer binding;
- core primitive and aggregate layout;
- fixed-width verifier;
- switch interpreter;
- core arithmetic, memory, branch, call, and return opcodes;
- constant DAG and basic constraints;
- simple globals/imports; and
- source line debugging.

## 51.2 Stage 2: AOT proof

Add:

- CFG and SSA lifting;
- constant folding;
- x86-64 or AArch64 code generation through an existing backend or a small native backend;
- native ABI calls and aggregate return;
- object/relocation emission; and
- comparison tests between interpreted and AOT results.

## 51.3 Stage 3: debugging and checked runtime

Add:

- frame/location-list stack traces and local inspection;
- immutable-code breakpoint loop;
- register and memory initialization shadow;
- object bounds/lifetime tracking; and
- hot function replacement.

## 51.4 Stage 4: one non-flat target

Implement a genuinely distinct target, such as:

- AVR flash/data spaces;
- 8051 xdata/code/generic pointers; or
- 16-bit x86 near/far/huge.

This stage is critical because it tests whether target facets, conversions, late constants, access descriptors, and AOT lowering are genuinely general rather than merely abstractions over LP64.

## 51.5 Stage 5: performance refinement

Profile real C workloads before adding opcodes. Evaluate computed goto, target-specific loops, compact side-record layouts, direct default-memory paths, callsite caches, and selected semantic superinstructions.

# 52. Conformance checklist

## 52.1 Producer checklist

- [ ] Declares a complete semantic profile.
- [ ] Emits statically typed registers and descriptors.
- [ ] Preserves fields, pointer facets, calls, and target constants symbolically.
- [ ] Distinguishes signed no-overflow and wrapping arithmetic.
- [ ] Emits all late constraints with source locations.
- [ ] Keeps arguments contiguous at callsites.
- [ ] Uses wide descriptors when compact tables overflow.
- [ ] Emits verifier-clean control flow and returns.
- [ ] Preserves volatile, restrict, alias, and lifetime metadata.
- [ ] Does not embed native pointers or producer-host layout assumptions.

## 52.2 Interpreter checklist

- [ ] Verifies before binding.
- [ ] Binds all required extension semantics.
- [ ] Computes layouts and constants before execution.
- [ ] Rejects failed constraints deterministically.
- [ ] Executes the immutable instruction stream directly.
- [ ] Uses per-invocation register banks and explicit frames.
- [ ] Preserves target null, pointer, address-space, and volatile semantics.
- [ ] Handles aggregate arguments/results and varargs through descriptors.
- [ ] Supports stable function slots and version lifetime.
- [ ] Provides separate normal and checked/debug execution paths.

## 52.3 AOT compiler checklist

- [ ] Performs the same binding and constraints as the interpreter.
- [ ] Constructs CFG and SSA from mutable registers.
- [ ] Preserves no-overflow, pointer, field, alias, volatile, and lifetime facts.
- [ ] Applies the selected native ABI rather than the interpreter frame convention.
- [ ] Lowers address spaces, pointer flavours, placement, and calling classes.
- [ ] Emits native data, relocations, imports/exports, and debug records.
- [ ] Defines replacement/mixed-mode assumptions before inlining or devirtualizing.
- [ ] Produces behaviour equivalent to interpretation for defined programs.

# Appendix A. Compact opcode reference

| Hex | Instruction | Principal effect |
|---:|---|---|
| `00` | `NOP` | no operation |
| `01` | `MOV` | copy scalar/pointer value |
| `02` | `ZERO` | semantic zero/null |
| `03` | `UNDEF` | mark indeterminate |
| `04` | `LDI16` | load signed immediate |
| `05` | `LOAD.K` | load literal constant |
| `06` | `LOAD.BC` | load bound constant |
| `07-0A` | `ADDR.*` | obtain local/global/rodata/function address |
| `0B-0E` | stack/alloca | dynamic frame storage |
| `0F` | `ASSUME` | undefined if false |
| `10-15` | load/store | scalar, extended, volatile access |
| `16-1A` | field/bit-field | symbolic aggregate access |
| `1B-1E` | direct object access | global/local scalar load/store |
| `1F-23` | object/byte copy | typed zero/copy and raw memory operations |
| `30-53` | integer/Boolean | arithmetic, bitwise, shifts, comparisons |
| `58-60` | floating | arithmetic and comparisons |
| `68-74` | conversions | integer, floating, bitcast, pointer conversions |
| `78-7F` | pointer | element arithmetic, comparison, canonicalization |
| `80-8C` | control | branches, switch, traps |
| `90-97` | calls | direct/indirect/intrinsic, returns |
| `A0-A2` | debug/lifetime | debug trap and object lifetime |
| `A3` | `LOG` | observable bounded log line to host sink |
| `A8-B1` | wide forms | large descriptor fallback |

# Appendix B. Constant-expression node reference

Every node has a result `TypeId`, source location, flags describing overflow contract, and zero or more operand node IDs. Address-valued nodes are kept distinct from ordinary integers until a target-defined conversion explicitly occurs.

Evaluation is memoized. Cycles are invalid. A node that depends on an unlayoutable type, unsupported pointer class, or unresolved required symbol fails binding and propagates failure to dependents.

# Appendix C. Constraint reference

| Predicate | Typical use |
|---|---|
| `EVALUATES` | every late expression |
| `POSITIVE`, `NONZERO` | array bounds, widths |
| `EQ/NE/LT/LE/GT/GE` | scalar target requirements |
| `IN_RANGE` | bit-field width or extension range |
| `REPRESENTABLE` | enum and typed constant validity |
| `UNIQUE_AFTER_CONVERSION` | switch cases |
| `INDEX_IN` | array designators |
| `TYPE_COMPATIBLE` | repeated/cross-module declarations |
| `INITIALIZER_VALID` | target-dependent initializer structure |
| `LAYOUTABLE` | complete target object type |
| `OBJECT_SIZE_REPRESENTABLE` | address-model limit |
| `QUALIFIER_SUPPORTED` | required extension class |
| `CONVERSION_SUPPORTED` | pointer/address-space conversion |
| `CALLING_CLASS_SUPPORTED` | function ABI extension |
| `PLACEMENT_SUPPORTED` | global/function placement |

# Appendix D. Suggested execution classes

A runtime may derive execution classes such as:

```text
EC_B1
EC_I8, EC_U8, EC_I16, EC_U16, EC_I32, EC_U32, EC_I64, EC_U64
EC_C_INT, EC_C_UINT, EC_C_LONG, EC_C_ULONG
EC_SIZE, EC_PTRDIFF
EC_F32, EC_F64, EC_FEXT
EC_PTR_DEFAULT
EC_PTR_NEAR, EC_PTR_FAR, EC_PTR_HUGE
EC_PTR_ROM, EC_PTR_FLASH, EC_PTR_XDATA
EC_FUNC_PTR
EC_STACKMARK
EC_OPAQUE_TARGET
```

These are runtime implementation classes, not serialized type identities. Multiple semantic types may share one execution class while retaining distinct AOT and debug meaning.

# Appendix E. Suggested wire record schemas

The following schemas make the logical container sufficiently concrete for interoperable draft implementations. They are normative in field meaning but permit a future format revision to repack records while preserving semantics.

## E.1 Variable-record framing

Variable-length sections contain 4-byte-aligned records:

```c
struct RecordHeader {
    uint16_t kind;
    uint16_t flags;
    uint32_t byte_size;     /* includes header and trailing arrays */
};
```

Unknown record kinds in a required section cause verification failure. A record's `byte_size` must be at least the minimum size for its kind, remain inside the section, and advance to the next 4-byte boundary without overflow.

## E.2 Type record

```c
struct TypeRecordPrefix {
    RecordHeader h;
    uint32_t type_id;
    uint32_t name_string;
    uint32_t semantic_flags;
    uint32_t source_location;
};
```

The kind-specific payload is one of:

```text
Primitive:
    primitive_kind
    semantic_profile_class

Pointer:
    pointee TypeId
    AddressSpaceId
    PointerFlavourId
    cv/restrict flags

Array:
    element TypeId
    count kind
    fixed count or ConstantExprId or VLA descriptor

Struct/Union:
    tag identity
    ordered FieldId array
    optional alignment expression
    optional packing extension

Function:
    return TypeId
    ordered parameter TypeId array
    variadic flag
    CallingClassId
    code AddressSpaceId
    code PointerFlavourId

Enum:
    tag identity
    ordered enumerator records
    representation policy

Complex:
    component floating TypeId
```

Types are immutable. Bound size/alignment/layout never overwrite the record.

## E.3 Field record

```text
FieldRecord:
    FieldId
    containing aggregate TypeId
    name StringId
    declared TypeId
    source order
    flags: ordinary | bitfield | anonymous | flexible
    bitfield width ConstantExprId, if applicable
    source location
```

A bound field table stores byte offset and, for bit-fields, the storage/extraction/update plan.

## E.4 Constant-expression record

```c
struct ConstExprRecord {
    RecordHeader h;
    uint32_t expr_id;
    uint32_t result_type;
    uint16_t op;
    uint16_t semantic_flags;
    uint32_t operand_count;
    uint32_t source_location;
    /* uint32_t operands[operand_count];
       followed by operation-specific immediates */
};
```

An operand is normally another `ConstantExprId`; `SIZEOF`, `ALIGNOF`, `OFFSETOF`, `ADDRESS`, `FUNCTION_ADDRESS`, `INIT_GLOBAL_ADDRESS` and `INIT_FUNCTION_ADDRESS` carry the relevant entity ID in their operation-specific payload; `INIT_STORE` carries the node it stores.

## E.5 Constraint record

```c
struct ConstraintRecord {
    RecordHeader h;
    uint32_t constraint_id;
    uint16_t predicate;
    uint16_t flags;
    uint32_t owner_kind;
    uint32_t owner_id;
    uint32_t operand_count;
    uint32_t source_location;
    uint32_t diagnostic_string;
    /* typed operand descriptors follow */
};
```

Each operand descriptor says whether it is a literal, `ConstantExprId`, `TypeId`, `InitializerId`, extension ID, or list range. Aggregate predicates reference a contiguous list in the record or a dedicated list section.

## E.6 Extension record

```text
ExtensionSemantic:
    ExtensionId
    category: address-space | pointer-flavour | placement | calling | intrinsic
    namespace StringId
    name StringId
    required major/minor version
    semantic capability flags
    optional source spelling StringId
    optional opaque vendor schema bytes
```

Opaque vendor bytes may supply extra data to a target package, but cannot replace the core category and capability declaration.

## E.7 Local object record

```text
LocalObject:
    LocalObjectId
    TypeId
    kind: source-local | spill | parameter-copy | return-temp | compiler-temp
    placement class
    lifetime/debug scope
    optional fixed alignment expression
    source location
```

The bound function layout assigns offsets. Runtime-sized VLA objects instead use VLA descriptors and dynamic allocation instructions.

## E.8 Access descriptor

```text
AccessDescriptor:
    accessed TypeId
    pointer TypeId
    optional FieldId
    volatility
    minimum known alignment
    alias class
    restrict scope
    extension flags
    source location
```

The bound record supplies offset, access handler, endianness/width plan, permissions, and target helper identity.

## E.9 Conversion descriptor

```text
ConversionDescriptor:
    source TypeId
    destination TypeId
    origin: implicit | explicit | integer-roundtrip | intrinsic
    required diagnostic state
    extension flags
    source location
```

The bound record supplies validity, operation class, checks, normalization, helper, and AOT lowering.

## E.10 Callsite record

```text
Callsite:
    kind
    direct target or intrinsic ID, when applicable
    FunctionTypeId
    argument count
    return classification
    flags: tail-eligible, replaceable, no-return, etc.
    source location
    variadic actual TypeId array
```

The argument register base remains in the instruction. The callsite does not encode native register assignments.

## E.11 Switch record

```text
SwitchDescriptor:
    SwitchId
    control TypeId
    promoted TypeId
    default relative target
    case count
    source location
    cases[]

SwitchCase:
    value kind: literal | ConstantExprId
    value ID/immediate
    relative target
    source location
```

The image's SWITCHES section encodes one 16-byte row per case, with four consecutive 32-bit fields. The fields are the switch ID, the signed case value, the signed relative instruction displacement, and the flags word. Rows sharing a switch ID belong to the same switch group. The displacement is measured from the instruction immediately following `SWITCH`. The interpreter sign-extends the case value before comparing it with the selector. With no matching case, execution continues at the next instruction.

An interpreter may use an optimized in-memory representation of these records.

## E.12 Wide descriptor record

A wide instruction's `Bx` indexes a function-local `WideDescriptor`:

```text
WideDescriptor:
    semantic operation kind
    register operands omitted from instruction
    32-bit module entity IDs or larger local indexes
    operation-specific flags
```

The verifier requires the wide descriptor's operation kind to match the opcode. This keeps the hot 4-byte instruction fixed while allowing unusually large functions.

## E.13 Debug location encoding

A variable location entry is:

```text
pc_begin
pc_end
kind: register | fixed-local | dynamic-object | constant | unavailable
payload: register number, LocalObjectId, descriptor, or ConstantExprId
```

Ranges for one variable must be ordered and non-overlapping. A debugger may show a variable unavailable outside all ranges even when its source lexical scope remains active.

# Appendix F. References

**[R1]** *Bytecode Format Design*, the design note supplied with this specification. It proposes fixed-width 32-bit `opcode/A/B/C` instructions, register execution, frame-local calls, stable function slots, side-table debugging, direct/computed-goto dispatch, specialized opcodes, optional superinstructions, and optional predecoding.

**[R2]** ISO/IEC 9899:1999 with Technical Corrigenda, [WG14 N1256 committee draft](https://www.open-std.org/jtc1/sc22/wg14/www/docs/n1256.pdf), used for C99 language terminology and constant-expression contexts.

**[R3]** Arm, [*Procedure Call Standard for the Arm 64-bit Architecture (AAPCS64)*](https://github.com/ARM-software/abi-aa/blob/main/aapcs64/aapcs64.rst), official ABI specification.

**[R4]** Microsoft Learn, [*x64 Calling Convention*](https://learn.microsoft.com/en-us/cpp/build/x64-calling-convention?view=msvc-170) and related ABI documentation.

**[R5]** x86-64 psABI project, [*System V Application Binary Interface, AMD64 Architecture Processor Supplement*](https://gitlab.com/x86-psABIs/x86-64-ABI/-/jobs/artifacts/master/raw/x86-64-ABI/abi.pdf?job=build).

**[R6]** Open Watcom, [*C/C++ Compiler and Tools User's Guide*](https://openwatcom.org/ftp/manuals/1.5/cguideq.pdf), 16-bit memory models and near/far/huge pointer and call conventions.

**[R7]** GNU Compiler Collection, [*AVR Named Address Spaces*](https://gcc.gnu.org/onlinedocs/gcc-10.4.0/gcc/Named-Address-Spaces.html), including `__flash` and `__memx` pointer/access models.

**[R8]** Keil, [*Cx51 User's Guide: Pointer Conversions*](https://www.keil.com/support/man/docs/c51/c51_le_ptrconversions.asp) and related C51 memory-space documentation.

**[R9]** Microchip, *MPLAB XC8 C Compiler User's Guide*: [RAM and ROM pointer-target qualifiers](https://onlinedocs.microchip.com/oxy/GUID-BB433107-FD4E-4D28-BB58-9D4A58955B1A-en-US-9/GUID-C8243D76-0B22-47E4-9B67-16A595F02265.html), [near placement](https://onlinedocs.microchip.com/oxy/GUID-BB433107-FD4E-4D28-BB58-9D4A58955B1A-en-US-8/GUID-818F97CE-6D73-47B1-BBCD-279D8955CF74.html), [EEPROM placement](https://onlinedocs.microchip.com/oxy/GUID-BB433107-FD4E-4D28-BB58-9D4A58955B1A-en-US-9/GUID-A3F999FA-B3BE-46AD-9542-16AEC0AD26E1.html), and [persistent storage](https://onlinedocs.microchip.com/oxy/GUID-BB433107-FD4E-4D28-BB58-9D4A58955B1A-en-US-9/GUID-8BA3E193-B5F5-4ACD-A0FF-71ED46118F29.html).

**[R10]** Android Open Source Project, [*Dalvik Bytecode*](https://source.android.com/docs/core/runtime/dalvik-bytecode) and [*Android Runtime (ART)*](https://source.android.com/docs/core/runtime) documentation.

**[R11]** WebAssembly, [core specification](https://webassembly.github.io/spec/core/) and [design goals](https://webassembly.org/docs/high-level-goals/).

**[R12]** LLVM, [*Language Reference Manual*](https://llvm.org/docs/LangRef.html), including target data layout and address-space concepts.
