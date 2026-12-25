# Camp

Camp is a systems programming language for people who like C. The syntax and the memory model are close to C's: you
choose where values live, and you allocate and free memory yourself. Camp adds what C leaves to you:

- arrays that carry their length, lists, maps and string interpolation;
- classes, interfaces, generics, lambdas, iterators and `async` functions;
- errors as part of a function's signature, and `finally` for cleanup;
- lifetime checks, so that the compiler refuses to return a view of a local array, for example;
- tests and test coverage in the compiler itself.

Camp works with C in both directions. A Camp program can call C functions, and a Camp library has a C interface and
header. Camp can also write a program out as C99 source.

```camp
int average(const int[] values, thrown string)
{
	if (values.length == 0)
		throw "there is nothing to average";
	int sum = 0;
	foreach (int value in values)
		sum += value;
	return sum / (int)values.length;
}

export int main()
{
	List<int>* scores = new List<int>() finally delete;
	scores.add(7);
	scores.add(9);
	scores.add(11);

	int result = average(scores.take(), catch auto problem);
	if (problem != null)
	{
		Console.writeLine($"error: {problem}");
		return 1;
	}
	Console.writeLine($"The average is {result.toString()}.");
	return 0;
}

@test
void averageOfNothingFails(thrown Assertion*)
{
	average(default, catch auto problem);
	assert(problem != null);
}
```

Saved as `average.camp`, this runs with `campc run average.camp`, and `campc test average.camp` runs its test.

Camp is still young. Versions start with `0.`, and a new one can change the language.

## Install

On Linux and macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/camplang-dev/fresh/master/install.sh | sh
```

On Windows, open PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/camplang-dev/fresh/master/install.ps1 | iex
```

The script installs the latest release for your user only, in `~/.camp` or `%LOCALAPPDATA%\Camp`, and adds its `bin`
folder to your path. Run it again to update.

You can also download an archive from the [releases page](https://github.com/camplang-dev/fresh/releases) and unpack it
yourself. There are builds for Windows and Linux (x64 and x86) and for macOS (x64, which also runs on Apple silicon
through Rosetta). The compiler is there as C source too, which needs only a C compiler to build.

## Start a project

In a new terminal:

```sh
campc init hello
cd hello
campc run
campc test
```

This needs nothing but Camp. To build a native program you also need a C compiler: Visual Studio's C++ tools on Windows,
GCC on Linux, or Apple's command line tools on macOS. With one installed, run:

```sh
campc build --target host
```

`campc help` lists the other commands.

There is an extension for Visual Studio Code, with a debugger, and support for Sublime Text, Vim, micro and the Fresh
editor. Their installers are in [`extras/editors/`](extras/editors/), in every release as well.

## Documentation

- The [language guide](docs/guide/index.md) teaches Camp chapter by chapter. Start here if you are new to it.
- The [language reference](docs/semantics/index.md) describes the whole language, with examples.
- The [standard library](projects/std-lib/src/) is documented by the comments in its source.
- The [release notes](docs/releases/) say what each release contains.

## Build from source

The compiler is written in Camp, so you need a `campc` to build it. [`BUILDING.md`](BUILDING.md) explains how to get one,
starting from a release or from nothing but a C compiler, and how to build a clone of this repository.

## What is in this repository

| Folder | What it holds |
| --- | --- |
| [`projects/camp-compiler/`](projects/camp-compiler/) | The compiler, the language server and the debug adapter |
| [`projects/std-lib/`](projects/std-lib/) | The standard library |
| [`projects/wstn-waystone/`](projects/wstn-waystone/) | Waystone, the portable instruction format and runtime that the compiler targets |
| [`projects/ext-*`](projects/) | Optional libraries for JSON, command-line arguments and terminals |
| [`docs/`](docs/) | The language reference, the coding rules and the release notes |
| [`extras/`](extras/) | Editor support |
| [`tools/`](tools/) | Scripts that build, test and package everything |

To work on Camp itself, read [`TESTING.md`](TESTING.md) and the [coding rules](docs/contributing/) as well.

## License

Camp is licensed under the [MIT License](LICENSE). [`TRADEMARKS.md`](TRADEMARKS.md) says how Camp's names and logo may be
used.

Programs compiled with Camp are not considered derivative works of Camp merely because they were compiled with Camp,
linked with the Camp standard library/runtime, or contain compiler-generated support code.
