+++
nav_title = "2. Your First Program"
+++

# Your First Camp Program

Let's give our program someone to greet. We'll start with a name in the
source file and end up with a whole list of names on the command line.
If you're coming from Java or C#, there's an extra string in there that's
easy to overlook.

## A Complete File

Save this as `greet.camp`. Each complete program in this chapter replaces
the previous contents of that file.

```camp
export int main()
{
	string name = "Ada";
	Console.write("Hello, ");
	Console.writeLine(name);
	return 0;
}
```

With `campc` on your path, run it from the directory where you saved the file.

```sh
campc run greet.camp
```

You should see one line.

```text
Hello, Ada
```

We used `Console.write` for the first half of the greeting and
`Console.writeLine` for the second. Only the second call ends the line.

## Reading The Program

A Camp source file is made up of declarations. You can put `main` right
at the top level, but the console calls belong inside a function. There's
no need to invent a class to put it in.

The interesting word in `export int main()` is `export`. It puts the
function on the external boundary. When building an executable, Camp looks
in the executable's own module for a `public` or `export` function named
`main`. Here there's only one candidate. We'll come back to the case
where there's more than one in [Executable Entry Points](03-declarations-and-program-shape.md#executable-entry-points).

Where did `Console` come from? It's a static class in the standard library.
An ordinary Camp build imports the library's `Std` namespace for you.
The dot in `Console.writeLine` is ordinary member access. You'll use the
same spelling on a value or a pointer. There's no separate `->` in Camp.

We wrote `string name` to make the type stand out. When the initializer
already tells the story, feel free to let Camp infer the type. Replace
that declaration with this one.

```camp
auto name = "Ada";
```

You get the same `string` either way. The distinction is for the reader.

The integer returned by `main` becomes the program's exit status. We'll
keep zero for success and use 2 for a missing name.

## Getting A Name From The Command Line

It's a bit much to edit a source file every time you want to say hello to
someone else. Let's have `main` take a parameter.

```camp
export int main(string[] args)
{
	if (args.length < 2)
	{
		Console.writeLine("Pass a name.");
		return 2;
	}

	auto name = args[1];
	Console.write("Hello, ");
	Console.writeLine(name);
	return 0;
}
```

Run it again, this time passing a name. The `--` tells `campc` that what
follows goes to your program.

```sh
campc run greet.camp -- Ada
```

You get the same `Hello, Ada` as before. Try `Bo` in place of `Ada` and
you'll get `Hello, Bo` without changing a line of Camp.

Why did we ask for *two* strings when we only need one name?

The `string[]` parameter gives us an array view, much like the
[view of ticket counts](01-camp-in-one-page.md#a-pointer-and-a-count) in the
previous chapter. This time each element is a string. The first one is
the program name. Everything you supply comes after it. `args.length`
counts all of those strings, including the program name.

| Names you pass | `args.length` | `args[0]` | `args[1]` | `args[2]` |
| --- | --- | --- | --- | --- |
| None | 1 | Program name | — | — |
| `Ada` | 2 | Program name | `"Ada"` | — |
| `Ada Bo` | 3 | Program name | `"Ada"` | `"Bo"` |

Camp follows the C convention here. Even with no names, `args[0]` is
present. Try putting `Console.writeLine(args[0]);` just before the `if`
to see what your program is called when you run it through `campc`.
Take that line out again before continuing.

Run `campc run greet.camp` with no name. You should see `Pass a name.`
and get exit status `2`. An empty-array check would have missed this case.

## Greeting Everyone

What happens if you give that program both `Ada` and `Bo`? Only Ada gets
a greeting. We asked for the string at index one and stopped there.

Let's give each person a numbered greeting. We'll put the loop in
`main` and give the job of writing one greeting to a helper called `greet`.

```camp
export int main(string[] args)
{
	if (args.length < 2)
	{
		Console.writeLine("Pass a name.");
		return 2;
	}

	for (nuint index = 1; index < args.length; index++)
		greet(index, args[index]);

	return 0;
}

void greet(nuint number, string name)
{
	Console.write(number);
	Console.write(". Hello, ");
	Console.writeLine(name);
}
```

Run it with both names.

```sh
campc run greet.camp -- Ada Bo
```

```text
1. Hello, Ada
2. Hello, Bo
```

With `Ada Bo`, the count is 3 and we want positions 1 and 2. Skipping
the program name gives us the greeting numbers for free.

The type of `index` is `nuint`, Camp's natural unsigned integer type.
It's the same type as `args.length`, so it's a convenient choice for
counting your way through an array.

What if someone's name contains a space? Try passing `"Ada Lovelace" Bo`
after the `--`. The quotes tell the shell to keep the two words together.
You'll still get two greetings, and the first one will read
`1. Hello, Ada Lovelace`.

## Splitting Work Into Helpers

`greet` needs a number and a name. It doesn't need the whole array or
a say in the program's exit status. We can change the greeting to put
the number after the name without touching `main`.

We wrote `greet` after the code that calls it. Camp lets you put these
functions in either order, so you can start with the part you want
someone to read first. There's no need for a separate declaration above
`main`.

There's one more difference between `main` and `greet`. With no
visibility modifier, a top-level function is private to the file. If a
second file in the same module needs `greet`, give it the `internal`
modifier. That still leaves it out of the module's public API.

We've gone from one declaration to two. In the next chapter we'll see
what else you can declare in a Camp file and how those declarations fit
together.
