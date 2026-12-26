<a id="source-files-program-structure"></a>

# 1. Source files and program structure

This section describes how Camp reads source text, how files contribute declarations to a module and how an executable selects its entry point. It also gives the minimum nesting depths and chain lengths a compiler must support and explains how to read a diagnostic.

## Contents

- [1.1 Source text and encoding](#source-text-encoding)
- [1.2 Tokens, identifiers and keywords](#tokens-identifiers-keywords)
  - [1.2.1 Reserved words](#reserved-words)
- [1.3 Whitespace and comments](#whitespace-comments)
- [1.4 Source files and the file prelude](#source-files-file-prelude)
- [1.5 Modules and compilation boundaries](#modules-compilation-boundaries)
- [1.6 Declarations and definitions](#declarations-definitions)
- [1.7 Program entry and termination](#program-entry-termination)
  - [1.7.1 Entry signatures](#entry-signatures)
  - [1.7.2 Entry during tests](#entry-during-tests)
- [1.8 Language limits](#language-limits)
- [1.9 Errors, warnings and diagnostic locations](#errors-warnings-diagnostic-locations)
  - [1.9.1 Choosing a source location](#diagnostic-source-ranges)
  - [1.9.2 Reporting more than one problem](#independent-diagnostics)

<a id="source-text-encoding"></a>

## 1.1 Source text and encoding

Write Camp source in UTF-8. For portability, omit the byte order mark. Comments and string literals can contain characters outside ASCII. Identifiers use only ASCII letters, digits and underscores.

<a id="tokens-identifiers-keywords"></a>

## 1.2 Tokens, identifiers and keywords

Camp reads source as a sequence of *tokens*. For example, `int count = 2;` has five tokens. They are the keyword `int`, the name `count`, the operator `=`, the literal `2` and the semicolon `;`.

An identifier starts with an ASCII letter or an underscore. Each subsequent character must be an ASCII letter, a decimal digit (`0` through `9`) or an underscore. Case matters.

```camp
export int main()
{
    int count = 2;
    int Count = 5;
    return Count - count;
}
```

The program returns `3`. The two declarations introduce different local variables.

<a id="reserved-words"></a>

### 1.2.1 Reserved words

A reserved word cannot serve as a declared name. Camp reserves the following spellings, including all 45 lowercase C keywords through C23.

`_` `abstract` `achar` `alias` `alignas` `alignof` `as` `astring` `async` `auto`  
`await` `base` `bool` `break` `byte` `case` `catch` `char` `class` `classtype`  
`configured` `const` `constexpr` `constof` `continue` `default` `delegate` `delete` `do` `double`  
`else` `enum` `escaped` `export` `extern` `false` `finally` `fixed` `float` `fn`  
`for` `foreach` `goto` `if` `in` `inline` `int` `interface` `internal` `iter`  
`long` `namespace` `new` `newtype` `nint` `nuint` `null` `nullptr` `once` `out`  
`overload` `override` `params` `postpone` `public` `register` `requires` `restrict` `return` `sbyte`  
`scoped` `sealed` `short` `signed` `sizeof` `stackalloc` `static` `static_assert` `string` `struct`  
`switch` `this` `thread_local` `throw` `thrown` `true` `try` `typedef` `typenameof` `typeof`  
`typeof_unqual` `uchar` `uint` `ulong` `union` `unsafe` `unscoped` `unsigned` `untyped` `ushort`  
`using` `virtual` `void` `volatile` `vtableof` `wchar` `while` `within` `wstring` `yield`

A *contextual* keyword has a special meaning only in certain positions. For example, `shadow` in `shadow class` introduces a kind of class. Elsewhere, `shadow` can be the name of a local variable.

An identifier can have a valid spelling and still be unavailable as a name. For example, a leading underscore is allowed in an identifier, but it can make the resulting [native name][symbol-lookup-collisions] invalid. Some names beginning with an underscore are reserved for [specifiers][specifier-aliases-defaults].

<a id="whitespace-comments"></a>

## 1.3 Whitespace and comments

Spaces, tabs, vertical tabs, form feeds and line breaks can separate tokens. A line break can be a line feed, a carriage return or a carriage return followed by a line feed. A line break between tokens does not end a statement.

A line comment starts with `//` and ends at the next line break or the end of the file. A block comment starts with `/*` and ends at the first `*/`. It can span lines. A comment between two tokens keeps them separate.

```camp
export int main()
{
    int/* units */length = 6;
    return length // measured in metres
        + 1;
}
```

The block comment separates `int` from `length`. The addition is part of the return expression, so the program returns `7`.

Inside the text of a string literal, `//` and `/*` are ordinary text. [Documentation comments][documentation-comments] can attach information to a declaration.

<a id="source-files-file-prelude"></a>

## 1.4 Source files and the file prelude

A source file can begin with a *file prelude* that sets the context for the declarations that follow. At file scope you can declare functions, types and variables, or group declarations in namespace blocks. A statement such as `return` cannot appear on its own at file scope.

Place directives on their own lines at the start of the file. Blank lines and comments may precede them. `#within explicit` and `#within implicit` select the file’s [allocation policy][allocation-contexts-within]. `#build` supplies information for loading the project and introduces no declaration.

In the prelude, `namespace` sets a [default namespace][namespace-declarations] and `using` [imports names][imports-selected-imports]. A [file-wide requirement][file-block-requirements] ends with a semicolon after the `requires` condition. File-wide requirements and [file metadata][documentation-targets-inheritance] must precede aliases and ordinary declarations.

```camp
#within explicit
namespace Geometry;

internal int square(int side) => side * side;
```

The prelude ends after `namespace Geometry;`. The first ordinary declaration defines the function `Geometry::square`.

Camp parses declarations even when their [configuration requirements][configuration-availability] make them unavailable. A file cannot conditionally remove source text or change configuration flags for subsequent lines. The directives `#if`, `#elif`, `#else`, `#endif`, `#define` and `#undef` are errors.

<a id="modules-compilation-boundaries"></a>

## 1.5 Modules and compilation boundaries

A *module* is a set of source files compiled together as one unit. It can produce an executable, a library or metadata describing its declarations. A module can contain several namespaces, and declarations in one namespace can span several files.

The module’s own files supply its definitions and source metadata. When one module references another, the compiler uses the referenced module’s [API][exported-apis-module-compatibility] to check names and signatures. The definitions still belong to the module that supplies them.

Suppose one file defines the `internal` function `Geometry::square` from the [prelude example](#source-files-file-prelude). A second file in the same module can call it.

```camp
export int main()
{
    return Geometry::square(4);
}
```

The program returns `16`.

**INVALID:** If the first file moves into a static library referenced by the program, the same call becomes an error. The namespace stays the same, but `internal` limits [access][visibility-across-module-boundaries] to the library’s module. Changing `internal` to `public` in the library makes the call valid again.

<a id="declarations-definitions"></a>

## 1.6 Declarations and definitions

A *declaration* introduces a name and describes what it denotes. A function declaration gives its name, parameters and result type. A function *definition* also supplies its body.

```camp
extern int measure(int width);

int twiceMeasured(int width)
{
    return 2 * measure(width);
}
```

This file declares both functions and defines only `twiceMeasured`. The [external declaration][external-declarations] of `measure` gives the compiler enough information to check the call. Its implementation comes from elsewhere.

<a id="program-entry-termination"></a>

## 1.7 Program entry and termination

An executable needs one entry point. Candidates are top-level functions named `main` declared `public` or `export` in the executable’s own module. An imported, `internal` or file-private `main` cannot supply the entry point.

A single candidate can be in any namespace. If several candidates have valid entry signatures, a `main` in the global namespace takes precedence. If all of those candidates are in named namespaces, exactly one must specify `@symbol("main")`. A missing or ambiguous entry point is an error.

<a id="entry-signatures"></a>

### 1.7.1 Entry signatures

The entry point must have one of these four signatures. Declaring several as [overloads][overload-families] of the same entry point is an error.

| Result | No parameters | With startup arguments |
|---|---|---|
| `int` | `int main()` | `int main(string[] args)` |
| `void` | `void main()` | `void main(string[] args)` |

An `int` result becomes the process exit status. Returning from a `void` entry gives status zero.

```camp
public int main(string[] args)
{
    return (int)args.length;
}
```

With no arguments supplied by the user, this program returns `1`. With one user argument it returns `2`. The program name occupies `args[0]`.

In a native executable, `args` borrows the host’s startup strings for the entire call to `main`. Camp uses those strings directly, without copying them or converting their encoding.

<a id="entry-during-tests"></a>

### 1.7.2 Entry during tests

When testing an executable, the module’s test harness supplies the process entry point. Tests can still call `main` as an ordinary function if it is visible and the arguments match.

<a id="language-limits"></a>

## 1.8 Language limits

Every implementation must support at least the following sizes on each supported host with its default main-thread stack. An implementation can accept larger programs.

| Construct | Minimum supported size |
|---|---:|
| Nested expressions | 63 levels |
| Nested statements within one function | 127 levels |
| Binary operator chain | 1,024 operands |
| Postfix chain | 1,024 links |
| `else if` chain | 1,024 arms |
| Chain of conditional expressions in the false operand | 1,024 arms |
| Levels of interface inheritance | 16 levels |
| Interfaces of one type, with those they inherit | 32 interfaces |

Parentheses, call and constructor arguments, indexes, initializer lists, lambda bodies, unary prefixes and casts add expression nesting. So do the right operands of simple and compound assignments and the true operand of a conditional expression. Blocks and statement bodies add statement nesting.

A chain link does not consume a nesting level. In `a + b + c`, the chain has three operands. In `a + (b + c)`, the parentheses add a level. In `a ? b : c ? d : e`, the second conditional continues the chain through the false operand. Putting it in the true operand instead adds a level.

<a id="errors-warnings-diagnostic-locations"></a>

## 1.9 Errors, warnings and diagnostic locations

An *error* prevents successful compilation. A *warning* calls attention to an accepted construct that may be risky, redundant or dependent on the target. An informational message can supply additional detail to a tool. Neither warnings nor informational messages make a program invalid.

The rule for each construct determines whether a diagnostic is required and how severe it is. The implementation chooses the wording. Diagnostics identify the same problem consistently during compilation and in an editor.

**INVALID EXAMPLE:** The `+` operator has no right operand.

```camp
export int main()
{
    int count = 2;
    return count + ;
}
```

The semicolon is a valid statement terminator, but Camp expects an expression after `+`. The diagnostic points to the semicolon because that is where the missing operand belongs. Replacing the last statement with `return count + 1;` makes the program return `3`.

<a id="diagnostic-source-ranges"></a>

### 1.9.1 Choosing a source location

A useful diagnostic identifies the construct, explains which rule failed and suggests a correction when that helps. For a syntax error, it indicates what syntax was expected. The location is the smallest source range that explains the problem. When a single token would hide the cause, the range can cover a whole expression.

| Problem | Where to look |
|---|---|
| Unexpected token or missing delimiter | The unexpected token or the position of the missing delimiter |
| Invalid declaration or attribute | The name, keyword or attribute responsible for the error |
| Invalid operation or argument | The operator, member name or argument that fails the rule |
| Error in a declaration or operation generated by the compiler | The source token that required the operation, or the nearest declaration name or expression |

<a id="independent-diagnostics"></a>

### 1.9.2 Reporting more than one problem

The compiler reports independent errors in a stable order. When it can resume parsing after a syntax error, it preserves later declarations and statements, including the attachment of attributes and documentation comments. This allows it to report unrelated errors farther down the file.

A single mistake can also have several consequences. If a declaration cannot be parsed, a later use of its name may fail to resolve. The compiler suppresses the additional diagnostic when it conveys no independent information.

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[configuration-availability]: 1-03-configuration-availability.md#configuration-availability
[documentation-comments]: 5-01-attributes-documentation-testing.md#documentation-comments
[documentation-targets-inheritance]: 5-01-attributes-documentation-testing.md#documentation-targets-inheritance
[exported-apis-module-compatibility]: 5-02-exported-apis-module-compatibility.md#exported-apis-module-compatibility
[external-declarations]: 5-03-native-interoperability.md#external-declarations
[file-block-requirements]: 1-03-configuration-availability.md#file-block-requirements
[imports-selected-imports]: 1-02-names-namespaces-visibility.md#imports-selected-imports
[namespace-declarations]: 1-02-names-namespaces-visibility.md#namespace-declarations
[overload-families]: 3-01-functions-parameters-calls.md#overload-families
[specifier-aliases-defaults]: 5-03-native-interoperability.md#specifier-aliases-defaults
[symbol-lookup-collisions]: 5-03-native-interoperability.md#symbol-lookup-collisions
[visibility-across-module-boundaries]: 1-02-names-namespaces-visibility.md#visibility-across-module-boundaries

<!-- /references -->
