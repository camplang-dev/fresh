+++
nav_title = "9. Errors And Cleanup"
+++

# Errors, Cleanup, And Ownership Flow

You have already seen `thrown` slots in function signatures and `finally
delete` in lifecycle examples. This chapter gives those pieces their own
story.

Camp error handling is explicit. A function can return its success value in
the ordinary way while carrying a separate error path beside it. Cleanup is
explicit too: the source says which value is protected and what should happen
when control leaves the protected region.

The syntax uses familiar words like `throw`, `try`, `catch`, and `finally`, but
Camp is not building a runtime exception system around hidden objects and stack
unwinding metadata. These forms model the status-return and cleanup patterns C
libraries already use, while making the pattern visible in the type system.

## Error Values

A Camp error is an ordinary value with a convention:

- the default value means success;
- any non-default value means failure.

Let's use the port parser from Chapter 01. Keep these two declarations
for the examples that follow. When a fragment uses `text` in a caller,
try it first with `"8080"` and then with `"80x"`.

```camp
enum ParseError
{
	OK = 0,
	E_EMPTY,
	E_INVALID
}

int parsePort(const char[] text, thrown ParseError)
{
	if (text.length == 0)
		throw ParseError.E_EMPTY;

	int port = 0;
	foreach (char c in text)
	{
		if (c < '0' || c > '9')
			throw ParseError.E_INVALID;
		port = 10 * port + (c - '0');
		if (port > 65535)
			throw ParseError.E_INVALID;
	}
	return port;
}
```

Put the success value first and assign it `0` when the enum is used as an error
type. That keeps `default` meaningful and keeps the lowered ABI friendly to C
callers that expect zero to mean success.

The common thrown types are small values: integral primitives, integral
newtypes, enums, and sometimes pointers. If an API needs rich diagnostics,
store them somewhere else and throw a small status, handle, or pointer that can
lead the caller to the details.

## `thrown` Slots

The trailing `thrown ParseError` says what can go wrong. A successful
call still returns an ordinary integer, including zero for `"0"`.
An empty input reports `E_EMPTY`. A nondigit or a number above 65535
reports `E_INVALID`.

At a native boundary the caller supplies a separate destination for
the error. We'll see an actual native call in Chapter 17.

## `throw`

`throw` writes to the active compatible error destination and leaves
the current path. In the parser we stop on the first bad digit.
There's no second pass through the loop and no integer for the caller
to use as a port.

Successful paths write the default error value. You normally do not spell that
yourself; the language supplies the success behavior around the source
construct.

If a body directly assigns its own `thrown` parameter, or passes that parameter
as a `catch` target, the body takes responsibility for the slot's final value.
The compiler then omits automatic success writes throughout that body, both at
explicit returns and at fall-through. The caller observes the stored value:

```camp
void relayPortError(const char[] text, thrown ParseError)
{
	_ = parsePort(text, catch error);
}
```

Where did `error` come from? That's the implicit name of the `thrown`
parameter. You can supply a different name in the declaration. Here
a failing call writes straight into that parameter. Returning from
`relayPortError` preserves it.
A body that manages its slot must arrange a default value on paths that should
report success, or deliberately preserve a value already supplied by its caller.
Ordinary `throw` and implicit propagation still use automatic success handling
on successful paths; they do not by themselves take over the slot.

## Propagation

If the caller also has a compatible `thrown` slot, an uncaught error can
propagate:

```camp
int readConfiguredPort(const char[] text, thrown ParseError)
{
	return parsePort(text);
}
```

`readConfiguredPort` does not need to catch and rethrow manually. Its signature
already says it can report the same error kind. That keeps the common path
short while preserving the error in the function type.

If the caller has no compatible `thrown` slot, the call must catch the error.

## Catch Arguments

A call can catch the error value directly:

```camp
export int main()
{
	ParseError fault = default;
	int port = parsePort("80x", catch fault);
	if (fault != default)
	{
		Console.writeLine("Bad port");
		return 1;
	}
	Console.writeLine(port);
	return 0;
}
```

This prints `Bad port` and returns 1. With `"8080"` it prints `8080`
and succeeds. You can declare the destination in the call too. Replace
the first two lines inside `main` with this one.

```camp
int port = parsePort("80x", catch ParseError fault);
```

Catching into a variable lets you continue immediately. Check it before
using the result or making another call that could overwrite
the error. Use propagation when the caller's caller should decide what to do.

## `try` And `catch`

Use `try` / `catch` when a block of work shares one error-handling path:

```camp
int portOrDefault(const char[] text)
{
	try
	{
		return parsePort(text);
	}
	catch (ParseError parseError)
	{
		return 80;
	}
}
```

The catch variable is an ordinary local scoped to the catch body. It can be
inspected, translated to another error type, logged, or used to choose a
fallback.

If the catch variable is a pointer, it's escaped. That tells you the
pointer can outlive the frame that threw it. A pointer to a shared
diagnostic and a pointer whose ownership passes to the handler can
both meet that promise. Only release an object the API gives you to own.

Several calls can share the same handler. Here we accept a base port
and a decimal offset, with 80 as our fallback.

```camp
int loadPort(const char[] portText, const char[] offsetText)
{
	try
	{
		int basePort = parsePort(portText);
		int offset = parsePort(offsetText);
		if (offset > 65535 - basePort)
			return 80;
		return basePort + offset;
	}
	catch (ParseError parseError)
	{
		return 80;
	}
}
```

## `finally` Blocks

A `finally` block runs when ordinary structured control leaves the associated
`try`: normal completion, `return`, `break` or `continue` where those are
valid, a caught error, or a propagated error.
A `return`, `break`, or `continue` cannot transfer control out of a `finally` body.

```camp
int checkedPort(const char[] text, thrown ParseError)
{
	try
	{
		return parsePort(text);
	}
	finally
	{
		Console.writeLine("Finished checking the port");
	}
}
```

Try `checkedPort` in place of `parsePort` in the complete caller above.
The message appears before either `Bad port` or the port number. You can
put a breakpoint there without having to hunt down every exit.

There is one low-level exception worth remembering: `goto` is allowed to jump
out of blocks without running skipped `finally` work. Treat `goto` the way you
would in careful C code, and do not use it to leave a protected cleanup region.

## Scope Cleanup

A bare `finally` statement registers cleanup for the current scope:

```camp
int checkedPort(const char[] text, thrown ParseError)
{
	finally Console.writeLine("Finished checking the port");
	return parsePort(text);
}
```

Use this version in place of the preceding one. This form is handy when
a function acquires something near the top and every exit
from the scope should release it. The cleanup stays close to acquisition, so a
reader does not have to search for every return path.

The same `goto` warning applies here. Structured exits run registered cleanup;
a low-level jump can bypass cleanup for the blocks it skips.

## Expression Cleanup

An expression can register cleanup for the value it produces:

```camp
char[] scratch = new char[256] finally delete;
```

`finally delete` means the value should be deleted when the surrounding cleanup
scope exits. You have already seen this form with heap objects; it is also a
good fit for temporary buffers and owned values returned by helper functions.

Cleanup can also call a method on the value. Here's a complete program
that makes the timing of its arguments visible.

```camp
struct CleanupProbe
{
	void add(int amount) { Console.writeLine(amount); }
}

export int main()
{
	CleanupProbe probe = default;
	int amount = 2;
	auto guarded = probe finally add(amount);
	amount = 5;
	return 0;
}
```
In this example, cleanup observes the later value of `amount`. Prefer simple,
stable cleanup arguments when possible; they are easier to audit.

## Adapting A Status Return

Suppose the API is already fixed. It returns a status and writes its
answer through an output. Here's that calling convention in Camp,
followed by an adapter for callers who want ordinary propagation.

```camp
ParseError readPort(const char[] text, out int value)
{
	ParseError fault = default;
	int parsed = parsePort(text, catch fault);
	value = fault == default ? parsed : 0;
	return fault;
}

int portFromStatus(const char[] text, thrown ParseError)
{
	ParseError status = readPort(text, out int value);
	if (status != default)
		throw status;
	return value;
}
```

Keep the parser from the start of the chapter. You can substitute
`portFromStatus` in the caller and get the same results. For a real C
library you'd bind its status function using the native signature.
The adapter is where you turn the returned status into Camp error flow.

## Choosing An Error Shape

Choose the shape that matches the API:

| API Need | Prefer |
|---|---|
| Primary success value with occasional failure | Return the success value and add a trailing `thrown` slot. |
| Existing C status return | Bind the status as an ordinary result and adapt it at the boundary. |
| Absence that is not really an error | Use an optional value. |
| Extra success data | Use `out` or a result struct. |
| A small closed set of failures | Use an enum error type. |
| Native library compatibility | Match the native status convention, then wrap it if Camp callers need a cleaner shape. |

Do not use `thrown` just because a function has two results. Use it when the
second path is failure flow and callers should make an explicit decision about
catching or propagating it.

## Ownership Patterns

Register cleanup when ownership becomes clear. If an operation hands you
a buffer on success, check the error first. On failure the library may
still own the buffer, or there may be no buffer at all. On success,
register the release before you start processing its contents.

The theme is the same as lifetimes: make the important movement visible. If a
function produces an owned value, the caller should be able to see how that
value is protected. If a function can fail, the signature should say so. If a
resource must be released, the cleanup should live near the code that acquired
it.
