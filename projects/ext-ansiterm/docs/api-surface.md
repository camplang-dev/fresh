# ext-ansiterm API Surface

`ext-ansiterm` provides ANSI terminal control for Camp programs. The package
is inspired by Crossterm, but the public surface is shaped around Camp classes,
prepared strings, explicit ownership, and simple error values.

```camp
namespace Ext::AnsiTerm;
```

Typical use:

```camp
using Ext::AnsiTerm;
```

## Terminal Entry Point

Terminal operations are performed through `Terminal.Stdout`, `Terminal.Stderr`,
or a queue created with `Terminal.createQueue()`.

```camp
Terminal.Stdout.Foreground = RED;
Terminal.Stdout.BackgroundRgb = { 50, 50, 100 };
Terminal.Stdout.moveDown();
Terminal.Stdout.writeLine("Message here");

Terminal* queue = Terminal.createQueue();
try
{
	queue.moveUp();
	queue.BackgroundIndex = 33;
	queue.write("queued");

	Terminal.Stdout.write(queue);
}
finally
{
	queue.destroy();
}
```

`Terminal` is a public escaped abstract class. The concrete stdout, stderr, and
queue implementations are package implementation details and are not public API.

```camp
public escaped abstract class Terminal
{
	public static Terminal* getStdout();
	public static Terminal* getStderr();
	public static Terminal* createQueue(nuint initialCapacity = 256, within Allocator* allocator);

	public virtual void destroy();

	public void write(overload char value);
	public void write(overload const char[] value);
	public void write(overload Terminal* queue);
	public void writeLine(const char[] value = default);
	public void newLine();
}
```

`destroy()` is intentionally virtual. It is a no-op for stdout/stderr and
releases queue storage for queue instances. A queue can be written to another
queue; this appends the source queue's serialized bytes to the target queue.

## Errors

Terminal failures throw a simple enum value:

```camp
public enum TerminalError: byte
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

`Color` is the 16-color terminal palette. RGB colors use `RgbColor`, and 256
color indexed values use a plain `byte`.

```camp
public enum Color: byte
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

public struct RgbColor
{
	byte red;
	byte green;
	byte blue;
}
```

Terminal methods:

```camp
public void setForeground(Color color);
public void setForegroundRgb(RgbColor color);
public void setForegroundIndex(byte index);
public void setBackground(Color color);
public void setBackgroundRgb(RgbColor color);
public void setBackgroundIndex(byte index);
public void setUnderline(Color color);
public void setUnderlineRgb(RgbColor color);
public void setUnderlineIndex(byte index);
public void resetColor();
```

Property accessor syntax is supported for the setter-shaped methods:

```camp
Terminal.Stdout.Foreground = RED;
Terminal.Stdout.BackgroundRgb = { 1, 2, 3 };
Terminal.Stdout.UnderlineIndex = 123;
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
Terminal.Stdout.Bold = true;
Terminal.Stdout.writeLine("bold");
Terminal.Stdout.Bold = false;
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
public void setCursorStyle(CursorStyle style);

public void clear(ClearType clearType = ALL);
public void scrollUp(ushort rows = 1);
public void scrollDown(ushort rows = 1);
public void setScrollRegion(ushort top, ushort bottom);
public void resetScrollRegion();
public void insertLines(ushort rows = 1);
public void deleteLines(ushort rows = 1);
public void eraseLine(ClearType clearType = CURRENT_LINE);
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
`Terminal.Stdout.setScrollRegion(0, 23)` limits scrolling to rows 1 through 24
in terminal coordinates.

Scroll regions are sticky terminal state. If a program sets one, it should call
`resetScrollRegion()` during cleanup, especially before leaving the alternate
screen.

## Terminal State

Terminal state and size operations are static because they describe the process
terminal rather than one queued output buffer.

```camp
public static bool Terminal.isInputTty();
public static bool Terminal.isOutputTty();
public static bool Terminal.isErrorTty();
public static void Terminal.enableRawMode(thrown TerminalError error);
public static void Terminal.disableRawMode(thrown TerminalError error);
public static bool Terminal.isRawModeEnabled();
public static TerminalSize Terminal.getSize(thrown TerminalError error);
public static WindowSize Terminal.getWindowSize(thrown TerminalError error);
public static void Terminal.setSize(ushort columns, ushort rows, thrown TerminalError error);
```

Raw mode is process-global terminal state. Repeated enable calls are no-ops when
raw mode is already enabled, and repeated disable calls are no-ops when it is
not enabled.

## Event Capture And Requests

Terminal request commands are written to a terminal, and responses arrive
through `EventReader`.

```camp
Terminal.Stdout.requestCursorPosition();

EventReader reader = EventReader() finally delete;
TerminalError error = default;
Event* event = reader.readEvent(catch error);
if (event != null && event.isCursorPosition())
{
	ushort column = event.column;
	ushort row = event.row;
}
```

EventReader owns its pending input buffer and current event storage.

```camp
public fixed struct EventReader
{
	public EventReader(nuint initialCapacity = 256, within Allocator* allocator);
	public ~EventReader();

	public bool poll(TimeSpan timeout = TimeSpan.ZERO, thrown TerminalError error);
	public scoped Event* readEvent(thrown TerminalError error);
	public scoped Event* tryReadEvent(TimeSpan timeout = TimeSpan.ZERO, thrown TerminalError error);
	public void clearPending();
}
```

Each read attempt clears the previous current event before reading or parsing
the next one.

## Clipboard

Clipboard support uses OSC 52.

```camp
Terminal.Stdout.copyToClipboard("copied");
Terminal.Stdout.copyToClipboard("selected", PRIMARY);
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

	public static prep char[] foreground(overload Color color);
	public static prep char[] foregroundRgb(RgbColor color);
	public static prep char[] foregroundIndex(byte index);
	public static prep char[] background(overload Color color);
	public static prep char[] backgroundRgb(RgbColor color);
	public static prep char[] backgroundIndex(byte index);
	public static prep char[] underline(overload Color color);
	public static prep char[] underlineRgb(RgbColor color);
	public static prep char[] underlineIndex(byte index);

	public static prep char[] moveTo(ushort column, ushort row);
	public static prep char[] clear(ClearType clearType = ALL);
	public static prep char[] eraseLine(ClearType clearType = CURRENT_LINE);
	public static prep char[] scrollUp(ushort rows = 1);
	public static prep char[] scrollDown(ushort rows = 1);
	public static prep char[] setScrollRegion(ushort top, ushort bottom);
	public static prep char[] insertLines(ushort rows = 1);
	public static prep char[] deleteLines(ushort rows = 1);
	public static prep char[] copyToClipboard(const char[] text, ClipboardSelection selection = CLIPBOARD);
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
