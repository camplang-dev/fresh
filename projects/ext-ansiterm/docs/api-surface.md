# ext-ansiterm API Surface

`ext-ansiterm` provides ANSI terminal control for Camp programs. The package
is inspired by Crossterm, but the public surface is shaped around Camp classes,
prepared strings, explicit ownership, and simple error values.

```camp
namespace Ext;
```

Typical use:

```camp
using Ext;
```

## AnsiTerminal Entry Point

AnsiTerminal operations are performed through `AnsiTerminal.Stdout`, `AnsiTerminal.Stderr`,
or a queue created with `AnsiTerminal.createQueue()`.

```camp
AnsiTerminal.Stdout.Foreground = RED;
AnsiTerminal.Stdout.BackgroundRgb = { 50, 50, 100 };
AnsiTerminal.Stdout.moveDown();
AnsiTerminal.Stdout.writeLine("Message here");

AnsiTerminal* queue = AnsiTerminal.createQueue();
try
{
	queue.moveUp();
	queue.BackgroundIndex = 33;
	queue.write("queued");

	AnsiTerminal.Stdout.write(queue);
}
finally
{
	queue.destroy();
}
```

`AnsiTerminal` is a public escaped abstract class. The concrete stdout, stderr, and
queue implementations are package implementation details and are not public API.

```camp
public escaped abstract class AnsiTerminal
{
	public static AnsiTerminal* getStdout();
	public static AnsiTerminal* getStderr();
	public static AnsiTerminal* createQueue(nuint initialCapacity = 256, within Allocator* allocator);

	public virtual void destroy();

	public void write(overload char value);
	public void write(overload const char[] value);
	public void write(overload AnsiTerminal* queue);
	public void writeLine(const char[] value = default);
	public void newLine();
}
```

`destroy()` is intentionally virtual. It is a no-op for stdout/stderr and
releases queue storage for queue instances. A queue can be written to another
queue; this appends the source queue's serialized bytes to the target queue.

## Errors

AnsiTerminal failures throw a simple enum value:

```camp
public enum AnsiTerminalError: byte
{
	UNKNOWN,
	UNSUPPORTED,
	NOT_TTY,
	IO_ERROR,
	PARSE_ERROR,
	INTERRUPTED,
}
```

There is no allocated console error object.

## Colors

`AnsiColor` is the 16-color terminal palette. RGB colors use `AnsiRgbColor`, and 256
color indexed values use a plain `byte`.

```camp
public enum AnsiColor: byte
{
	BLACK,
	DARK_GREY,
	RED,
	DARK_RED,
	GREEN,
	DARK_GREEN,
	YELLOW,
	DARK_YELLOW,
	BLUE,
	DARK_BLUE,
	MAGENTA,
	DARK_MAGENTA,
	CYAN,
	DARK_CYAN,
	WHITE,
	GREY,
}

public struct AnsiRgbColor
{
	byte red;
	byte green;
	byte blue;
}
```

AnsiTerminal methods:

```camp
public void setForeground(AnsiColor color);
public void setForegroundRgb(AnsiRgbColor color);
public void setForegroundIndex(byte index);
public void setBackground(AnsiColor color);
public void setBackgroundRgb(AnsiRgbColor color);
public void setBackgroundIndex(byte index);
public void setUnderline(AnsiColor color);
public void setUnderlineRgb(AnsiRgbColor color);
public void setUnderlineIndex(byte index);
public void resetColor();
```

Property accessor syntax is supported for the setter-shaped methods:

```camp
AnsiTerminal.Stdout.Foreground = RED;
AnsiTerminal.Stdout.BackgroundRgb = { 1, 2, 3 };
AnsiTerminal.Stdout.UnderlineIndex = 123;
```

## Attributes

Attributes are direct boolean operations rather than enum/mask operations.

```camp
public void setBold(bool value);
public void setDim(bool value);
public void setItalic(bool value);
public void setUnderlined(bool value);
public void setDoubleUnderlined(bool value);
public void setUndercurled(bool value);
public void setUnderdotted(bool value);
public void setUnderdashed(bool value);
public void setSlowBlink(bool value);
public void setRapidBlink(bool value);
public void setReverse(bool value);
public void setHidden(bool value);
public void setCrossedOut(bool value);
public void setFramed(bool value);
public void setEncircled(bool value);
public void setOverlined(bool value);
public void resetAllAttributes();
public void resetStyle();
```

Example:

```camp
AnsiTerminal.Stdout.Bold = true;
AnsiTerminal.Stdout.writeLine("bold");
AnsiTerminal.Stdout.Bold = false;
```

## Cursor And Screen Control

```camp
public void moveTo(ushort column, ushort row);
public void moveUp(ushort rows = 1);
public void moveDown(ushort rows = 1);
public void moveLeft(ushort columns = 1);
public void moveRight(ushort columns = 1);
public void moveToColumn(ushort column);
public void moveToRow(ushort row);
public void moveToNextLine(ushort lines = 1);
public void moveToPreviousLine(ushort lines = 1);
public void requestCursorPosition();
public void saveCursorPosition();
public void restoreCursorPosition();
public void hideCursor();
public void showCursor();
public void enableCursorBlinking();
public void disableCursorBlinking();
public void setCursorStyle(AnsiCursorStyle style);

public void clear(AnsiClearType clearType = ALL);
public void scrollUp(ushort rows = 1);
public void scrollDown(ushort rows = 1);
public void setScrollRegion(ushort top, ushort bottom);
public void resetScrollRegion();
public void insertLines(ushort rows = 1);
public void deleteLines(ushort rows = 1);
public void eraseLine(AnsiClearType clearType = CURRENT_LINE);
public void setTitle(const char[] title);
public void enterAlternateScreen();
public void leaveAlternateScreen();
public void enableLineWrap();
public void disableLineWrap();
public void beginSynchronizedUpdate();
public void endSynchronizedUpdate();
```

`moveTo` and `setScrollRegion` use zero-based Camp coordinates. The ANSI
sequences they emit are converted to the terminal's one-based coordinates.
Scroll-region boundaries are inclusive. For example,
`AnsiTerminal.Stdout.setScrollRegion(0, 23)` limits scrolling to rows 1 through 24
in terminal coordinates.

Scroll regions are sticky terminal state. If a program sets one, it should call
`resetScrollRegion()` during cleanup, especially before leaving the alternate
screen.

## AnsiTerminal State

AnsiTerminal state and size operations are static because they describe the process
terminal rather than one queued output buffer.

```camp
public static bool AnsiTerminal.isInputTty();
public static bool AnsiTerminal.isOutputTty();
public static bool AnsiTerminal.isErrorTty();
public static void AnsiTerminal.enableRawMode(thrown AnsiTerminalError error);
public static void AnsiTerminal.disableRawMode(thrown AnsiTerminalError error);
public static bool AnsiTerminal.isRawModeEnabled();
public static AnsiTerminalSize AnsiTerminal.getSize(thrown AnsiTerminalError error);
public static AnsiWindowSize AnsiTerminal.getWindowSize(thrown AnsiTerminalError error);
public static void AnsiTerminal.setSize(ushort columns, ushort rows, thrown AnsiTerminalError error);
```

Raw mode is process-global terminal state. Repeated enable calls are no-ops when
raw mode is already enabled, and repeated disable calls are no-ops when it is
not enabled.

## AnsiEvent Capture And Requests

AnsiTerminal request commands are written to a terminal, and responses arrive
through `AnsiEventReader`.

```camp
AnsiTerminal.Stdout.requestCursorPosition();

AnsiEventReader reader = AnsiEventReader() finally delete;
AnsiTerminalError error = default;
AnsiEvent* event = reader.readEvent(catch error);
if (event != null && event.isCursorPosition())
{
	ushort column = event.column;
	ushort row = event.row;
}
```

AnsiEventReader owns its pending input buffer and current event storage.

```camp
public fixed struct AnsiEventReader
{
	public AnsiEventReader(nuint initialCapacity = 256, within Allocator* allocator);
	public ~AnsiEventReader();

	public bool poll(TimeSpan timeout = TimeSpan.ZERO, thrown AnsiTerminalError error);
	public scoped AnsiEvent* readEvent(thrown AnsiTerminalError error);
	public scoped AnsiEvent* tryReadEvent(TimeSpan timeout = TimeSpan.ZERO, thrown AnsiTerminalError error);
	public void clearPending();
}
```

Each read attempt clears the previous current event before reading or parsing
the next one.

## Clipboard

Clipboard support uses OSC 52.

```camp
AnsiTerminal.Stdout.copyToClipboard("copied");
AnsiTerminal.Stdout.copyToClipboard("selected", PRIMARY);
```

## Prepared ANSI Helpers

`AnsiStrings` exposes constants and prep helpers for callers that need raw ANSI
strings instead of immediate terminal writes.

```camp
static class AnsiStrings
{
	public inline string RESET_COLOR = "\x1B[39;49;59m";
	public inline string RESET_ALL_ATTRIBUTES = "\x1B[0m";
	public inline string RESET_SCROLL_REGION = "\x1B[r";

	public static prep char[] foreground(overload AnsiColor color);
	public static prep char[] foregroundRgb(AnsiRgbColor color);
	public static prep char[] foregroundIndex(byte index);
	public static prep char[] background(overload AnsiColor color);
	public static prep char[] backgroundRgb(AnsiRgbColor color);
	public static prep char[] backgroundIndex(byte index);
	public static prep char[] underline(overload AnsiColor color);
	public static prep char[] underlineRgb(AnsiRgbColor color);
	public static prep char[] underlineIndex(byte index);

	public static prep char[] moveTo(ushort column, ushort row);
	public static prep char[] clear(AnsiClearType clearType = ALL);
	public static prep char[] eraseLine(AnsiClearType clearType = CURRENT_LINE);
	public static prep char[] scrollUp(ushort rows = 1);
	public static prep char[] scrollDown(ushort rows = 1);
	public static prep char[] setScrollRegion(ushort top, ushort bottom);
	public static prep char[] insertLines(ushort rows = 1);
	public static prep char[] deleteLines(ushort rows = 1);
	public static prep char[] copyToClipboard(const char[] text, AnsiClipboardSelection selection = CLIPBOARD);
}
```

## PAL Structure

The PAL is implemented directly in `ext_pal.camp`.

```camp
#if TEST_MODULE
// deterministic test PAL
#elif WINDOWS
// Windows branch
#else
// POSIX/fallback branch
#endif
```

`TEST_MODULE` is supplied by the compiler when running tests. The test branch
captures stdout/stderr, provides deterministic input, and stores raw-mode and
size state. Ordinary package builds use the Windows or POSIX/fallback branch.

The OS branches declare native APIs directly in Camp:

- Windows uses console handles, console mode APIs, `ReadFile`, `WriteFile`,
  `WaitForSingleObject`, and console screen-buffer APIs.
- POSIX uses `isatty`, `poll`, `read`, `write`, `ioctl(TIOCGWINSZ)`,
  `tcgetattr`, `cfmakeraw`, and `tcsetattr`.

Both branches keep stdout and stderr output paths distinct. POSIX terminal-size
queries try the common Linux and Darwin `TIOCGWINSZ` request values because the
current target define is broad `POSIX`, not OS-specific.
