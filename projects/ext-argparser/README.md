# ext-argparser

`ext-argparser` provides immediate-mode command-line argument parsing for Camp
programs.

You call `parseArgs(args, config, callback)`. The callback receives an
`ArgStep*` and describes the accepted arguments with ordinary `if` statements.
When a match succeeds, mutate your own local variables or option object.

```camp
using Ext::ArgParser;

export int main(string[] args)
{
	bool verbose = false;
	const char[] output = default;

	auto result = parseArgs(args, null, step => {
		if (step.match({ .flag = "v", .longFlag = "verbose", .description = "Print copied file names." }, out bool value))
			verbose = value;

		if (step.match({ .flag = "o", .longFlag = "output", .name = "PATH", .description = "Output directory." }, out const char[] value))
			output = value;
	});

	if (result.status != OK)
		return result.exitCode;

	return 0;
}
```

The `config` argument may be `null`. A null config uses platform-default syntax,
automatic help, standard output for help, and standard error for diagnostics.

## Matching options

Use `out bool` for flags, `out const char[]` for text values, and `out uint` for
unsigned integer values.

```camp
uint repeat = 1;
const char[] profile = default;

auto result = parseArgs(args, null, step => {
	if (step.match({ .longFlag = "profile", .name = "PROFILE" }, out const char[] value))
		profile = value;

	if (step.match({ .flag = "j", .longFlag = "jobs", .name = "COUNT" }, out uint value))
		repeat = value;
});
```

Matched `const char[]` values are valid during the parse call. If you need to
retain the value after `parseArgs` returns, copy it into owned storage.

Bool options may appear more than once. For GNU long bool options, `noPrefix`
enables `--no-name`.

```camp
bool color = true;

parseArgs(args, null, step => {
	if (step.match({ .longFlag = "color", .noPrefix = true }, out bool value))
		color = value;
});
```

## Operands

An operand is an `ArgOption` with no `flag` and no `longFlag`.

```camp
nuint fileCount = 0;

auto result = parseArgs(args, null, step => {
	if (step.match({ .name = "file", .description = "Input file.", .multiple = true }, out const char[] file))
		fileCount++;
});
```

Bool operands are not valid. Use text or unsigned integer operands.

## Completion and custom validation

The callback is invoked once more after input has been consumed. During that
pass, `step.complete` is true. Put final validation there.

```camp
bool sawOutput = false;

auto result = parseArgs(args, null, step => {
	if (step.match({ .longFlag = "output", .name = "PATH" }, out const char[] path))
		sawOutput = true;

	if (step.complete && !sawOutput)
		step.fail("missing output path");
});

if (result.status != OK)
	return result.exitCode;
```

Keep side effects inside successful `match` or `mode` branches, or inside the
completion branch. The callback runs repeatedly while parsing.

## Configured output

Use `ArgParseConfig` to set help text and redirect output.

```camp
auto output = new List<char>() finally delete;
auto errors = new List<char>() finally delete;

ArgParseConfig config = {
	.programName = "copy",
	.description = "Copies files.",
	.output = output.CharWriter,
	.errorOutput = errors.CharWriter,
};

auto result = parseArgs(args, &config, step => {
	step.match({ .flag = "v", .longFlag = "verbose", .description = "Print copied file names." }, out bool verbose);
});
```

When automatic help is enabled, GNU syntax recognizes `-h` and `--help`.
Windows syntax recognizes `/?`.

## Syntax selection

`ArgSyntax` controls option spelling:

- `AUTO` uses Windows slash syntax on Windows and GNU syntax elsewhere.
- `GNU` accepts GNU `-` and `--` forms.
- `WINDOWS` accepts Windows `/name`, `/name:value`, and `/name=value` forms.

There is no mixed mode that accepts both GNU and Windows spelling in one parse.

You can restrict an individual descriptor with `ArgOption.syntax`.

## Modes

Modes are subcommands.

```camp
bool building = false;

auto result = parseArgs(args, null, step => {
	if (step.mode("build", "Builds inputs."))
		building = true;

	if (step.match({ .modes = ["build"], .longFlag = "release" }, out bool release))
	{
		if (release)
		{
			// Build in release mode.
		}
	}
});
```

`ArgOption.modes` restricts an option or operand to specific modes. An empty
mode list means the descriptor applies globally.

## End-of-flags and remainder forwarding

Set `endOfFlags = true` to make the remaining arguments parse as operands.

```camp
nuint operandCount = 0;

parseArgs(args, null, step => {
	step.match({ .longFlag = "", .endOfFlags = true }, out bool marker);

	if (step.match({ .name = "arg", .multiple = true }, out const char[] value))
		operandCount++;
});
```

Use `out string[]` to capture the rest immediately.

```camp
parseArgs(args, null, step => {
	if (step.match({ .longFlag = "" }, out string[] rest))
		runChild(rest);
});
```

The marker itself is not included in the returned remainder. The returned array
is owned by the current `ArgStep`; it remains valid only until the callback
returns and is then cleaned up by the parser. Copy any values you need to keep
after the callback.

## Response files and inserted arguments

`insertArgs` lets the application load and split arguments itself, then insert
them into the current parse.

```camp
string[] responseArgs = ["--verbose"];
bool verbose = false;

parseArgs(args, null, step => {
	if (step.match({ .name = "arg", .multiple = true }, out const char[] arg))
	{
		if (arg.startsWith("@"))
			step.insertArgs(responseArgs);
	}

	if (step.match({ .longFlag = "verbose" }, out bool value))
		verbose = value;
});
```

The parser drains inserted arguments after the current callback returns and
before the original argument stream resumes. The inserted array and its string
values should remain valid until `parseArgs` returns.

## `ArgOption` fields

- `modes`: optional mode names where this descriptor applies.
- `syntax`: `AUTO`, `GNU`, or `WINDOWS`; default is `AUTO`.
- `flag`: short flag name, without `-` or `/`.
- `longFlag`: long flag name, without `--` or `/`.
- `name`: value name shown in help.
- `description`: help text.
- `required`: report a usage error when no matching argument is provided.
- `hidden`: parse normally but omit from help.
- `multiple`: allow repeated non-bool matches.
- `noPrefix`: allow GNU `--no-name` for bool long options.
- `endOfFlags`: after this option matches, parse later arguments as operands.
