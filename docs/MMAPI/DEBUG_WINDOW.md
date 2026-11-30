# Debug Bar And Window

[← MMAPI](MMAPI.md)

The [debug agent](DEBUG.md) has two surfaces of its own inside the game. The **debug bar** is a one-line status readout across the top of the screen, and the **debug window** is where the agent is driven, with tabs for watches, breakpoints, game state, registered functions, and the call stack of a break. Both exist only while the agent is [enabled](DEBUG.md#enabling).

The game's own console is covered on the [Console](CONSOLE.md) page.

## The Debug Bar

While the agent is enabled, a one-line status bar lies across the top of the screen, over the game and its UI. F7 hides it and shows it again. The console's `mmapi bar on|off` does the same from a typed line, and `mmapi bar` alone reports whether it is shown.

```text
MMAPI vX.Y.Z | Emit=On | State=Running | Frame=5080 | Errors=0
```

| Piece | Reads |
| ----- | ----- |
| `MMAPI v<version>` | The installer release that built the archive. |
| `Emit` | `On` or `Off`. See [Turning Emit On](DEBUG.md#turning-emit-on). |
| `State` | `Running`, `Paused`, or `BREAK` followed by the breakpoint's condition, the break's label, `hook` and the hook's name, or `error` with the mod that threw and the hook or kind of call. A condition too long for the bar is cut. |
| `Frame` | The game frame, which counts the frames the agent did not hold. |
| `Errors` | How many times a mod's code has thrown this session inside a call MMAPI made, over every mod. Above zero, the kinds follow the number. |

All of the text is white. A value that carries a meaning sits on a colored box, green for `On` and `Running`, yellow for `Paused`, and red for `Off`, for `BREAK`, and for an error count above zero.

An error is counted every time it happens, while its line in the log is rate-limited. One kind reads as its word, and several read as a count and a word each. When the bar has no room for the counts, the words are shown without them, and the list is cut only when that does not fit either.

```text
Errors=1 (hook)
Errors=3 (hooks)
Errors=8 (2 hooks, 1 hotkey, 4 commands, 1 call)
Errors=8 (hooks, hotkey, commands, call)
```

See [Watching Errors](DEBUG.md#watching-errors) for what each kind is.

The bar is read-only, and the [debug window](#the-debug-window) is where the agent is driven. The bar is not drawn while that window is open, since the window shows the same state. It is not drawn on the title screen either, since the agent runs only while a save is loaded. Under the launch flag it also steps aside while the console's `anchor hide` toggle hides the game's UI.

One key in `mmapi.json`, beside `debug_enabled`, configures it:

| Key | Value | Default |
| --- | ----- | ------- |
| `bar_key` | A hotkey name from the [hotkey vocabulary](API_REFERENCE.md#hotkey), such as `"F7"` or `"F6"`, or `"off"` for no hotkey. An unknown name logs a warning and uses the default. | `"F7"` |

```json
{ "debug_enabled": true, "bar_key": "F6" }
```

The key is read once per session, the first time the agent is enabled. With `"off"` the bar is still reachable from the console.

## The Debug Window

The debug window is the agent's input surface inside the game. Press F8 while the agent is enabled and a save is loaded, and a window opens over the game with five tabs, the agent's state, a button that reads Pause or Resume, and a Step button. F8 or the Back key closes it. The console's `mmapi window on|off` does the same from a typed line, and `mmapi window` alone reports whether it is open.

The game keeps running under the window. Gameplay input is muted while it is open, and the world stops only while the agent is paused, so a step advances the world one frame with the window in front of it.

| Tab | List | Form |
| --- | ---- | ---- |
| Watches | Each watched path with its live value. | Add a path, set a value at the selected path, or remove the selected watch. The window refuses to add a watch on a value whose encoding reaches 4,000 characters. |
| Breaks | Each breakpoint with its condition, its kind, and its state. The kind reads `level` or `edge` for a condition, which are a condition's two modes. A [hook breakpoint](DEBUG.md#hook-breakpoints) shows the hook's name and the kind `hook`. The [break on an error](DEBUG.md#a-break-on-an-error) is one row, `mod errors`, of the kind `error`, while it is on. The state reads `off`, `on`, or `active` while the agent is paused at that breakpoint. | The Kind switch picks a condition, a hook, or errors. Create a condition from a path, an operator, a value, and a mode, or a hook from its name. Load one from the list to change it, turn it off or on, or remove it. The Error kind is one switch, Off or On. |
| Browse | The keys at the current path with their live values, starting from a list of globals. A key on a yellow box holds a struct or an array, and a second click opens it. A key on a cyan box is a live instance, or a list of them. | Go up a level or back to the globals list, filter the list, set the selected value, or add the selected path to the watches. |
| Call | Every registered function with the mod that registered it. | Fill in the selected function's arguments and call it. The result appears in the footer. |
| Stack | [The call stack](DEBUG.md#the-call-stack-of-a-break) of the break the agent is paused at, the innermost call first. Each row is whose code it is, the file, and the line. | The break, its game frame, and the selected row's full path. Resume the game until a named hook is dispatched. |

Set writes at a path of two parts or more, a parent and a key, so a global is written as `global.name`. A name on its own is read as a global when one has that name, and Set does not write at it. An object's name and a position, such as `par_monster.1`, name an instance. Set writes a variable of one, as in `par_monster.1.hit_points`. The footer reads `Set:` with the value the path now holds only when the value was written. Otherwise it names the refusal, and nothing is written.

A value field reads its text as a literal. `true`, `false`, `null`, `undefined`, and numbers are those values, `@path` copies the live value at another path once, when the button is pressed, and anything else is text. A value in double quotes is text with the quotes removed, so `"5"` and `"true"` are passed as text. Nothing inside the quotes is an escape, and only the one outer pair is removed.

The Browse tab starts from every name on the global scope, in name order. A global that holds `undefined` is not listed, and of MMAPI's own globals the agent's state is the one shown. A list shows up to 300 keys and ends with a row that counts the rest. Text typed in the filter box narrows the list as it is typed to the keys that contain it, whatever the case, and the box empties when the list moves to another level. Values refresh in place for the rows in view. Keys are read when a list opens, so a key that appears or disappears shows the next time the list opens. Browse shows a key with a dot in its name, or an empty key, with its value. No path reaches such a key, so the Watch and Set buttons are disabled for it. The Set button is also disabled for a struct or an array.

The first row of the globals list, `instances`, opens the game's live instances. It lists each object that has one, with a count, and an object opens a list of its instances by position. Each instance is shown with its object's name and its label. An instance opens the list of its variables, which the agent finds as [Instance Paths](DEBUG.md#instance-paths) describes. A variable that holds another instance opens that instance's own list, under its [pinned path](DEBUG.md#instance-paths), so following references never builds a longer path. A variable that holds the instance being listed, as `id` does, does not open. Watch and Set are not available for an object's row, an instance's row, or a variable that holds an instance. They work on the variables inside an instance as on any other key.

The Call tab builds its form from the arguments a function declared through `mmapi_debug_register_fn`:

| Declared Arguments | Form |
| ------------------ | ---- |
| None | One Arguments line. The descriptors are optional, so a function that declares none may still take arguments, and the line passes whatever is typed. |
| One to four | One field for each argument, labeled with its name and type. Each is a value field. |
| More than four | The Arguments line, with the declared arguments listed above it in order. |

On the Arguments line, values are separated by spaces. Double quotes keep a phrase whole and make it text, and every other value is read like a value field. The Call button stays disabled until every required argument has a value.

An argument is required unless it declares a `default` or is marked `optional`. An empty field passes the argument's default, which its placeholder shows, and on the Arguments line each declared argument the line does not reach passes its own. A value typed for an argument that declares a `type` is read by that type, as the [console](CONSOLE.md) reads it, so `5` for a `string` argument is text. Quotes, `@path`, and `null` keep their meaning.

An error shows in the footer as its message without the backtrace. A result or a message longer than the footer is cut there. Every call is written to the `mmapi` log immediately, which holds a result up to 4,000 characters and keeps an error's backtrace.

> [!NOTE]
> The window and the external client edit the same watch and breakpoint lists, the hook breakpoints, and the switch for a break on an error. The agent adopts every list a client's control file carries on every poll. An edit made in the window to one of those lists is overwritten while the control file is present. Only use one at a time.

The debug window only opens in a world room. It is not available on the title screen. Watches and breakpoints set in it last for the entire session.

The agent writes `<too-large>` to its snapshot in place of a watch whose encoding reaches 4,000 characters, as [How Values Are Encoded](DEBUG.md#how-values-are-encoded) describes. The window therefore refuses to watch such a value, from the Watches tab and from Browse alike, and the footer says to pick a value inside it.

One key in `mmapi.json`, beside `debug_enabled`, configures it:

| Key | Value | Default |
| --- | ----- | ------- |
| `window_key` | A hotkey name from the [hotkey vocabulary](API_REFERENCE.md#hotkey), such as `"SHIFT+F7"` or `"F6"`, or `"off"` for no hotkey. An unknown name logs a warning and uses the default. | `"F8"` |

The key is read once per session, the first time the agent is enabled. With `"off"` the window is still reachable from the console.

### MMAPI's Own Globals

MMAPI keeps its bookkeeping in globals whose names start with `__mmapi`. They hold what every mod registered and logged, so the window reads three of them and writes to none.

| Global | A Path Typed In The Window | Set |
| ------ | -------------------------- | --- |
| `global.__mmapi_debug`, the agent's state | Read. Browse lists it as well. | Refused. |
| [`global.__mmapi_errors`](DEBUG.md#watching-errors) | Read. | Refused. |
| [`global.__mmapi_debug_stats`](DEBUG.md#watching-hook-wiring) | Read. | Refused. |
| Any other | Reads as a path that is not found, so the window takes no watch and no breakpoint on it, and an `@path` to it does not resolve. | Refused. |

An `@path` hands a struct or an array over as itself, and the target then names the same data. So Set takes a plain value from an `@path` that starts at one of these globals, and refuses a struct or an array there. The agent's lists are edited on the Watches and Breaks tabs, the game is paused and stepped from the title band, and emit is switched from the console. The external client is not held to this table. It reads and writes every global by path.

### The Stack Tab

The Stack tab lists the rows of the break the agent is paused at. `mmapi` sits on a cyan box and a mod's name on a green one, while `game` is plain. A frame of a mod that called [`mmapi_debug_exclude()`](DEBUG.md#mmapi_debug_exclude) reads `hidden` and cannot be selected.

A break on a condition and a manual pause carry no call stack, and the list says so. A break of another kind whose stack could not be read says that instead. A step leaves the break behind, so the list empties after one.

At a [break on an error](DEBUG.md#a-break-on-an-error) the form also shows the error's message, and the first row is the line that threw.

Run to hook resumes the game and stops it the next time the hook named in the Hook field is dispatched. It adds a [hook breakpoint](DEBUG.md#hook-breakpoints) with `once` set. Its row reads `active` on the Breaks tab while the game is paused at it, and is removed on the resume or step that leaves the break. A hook that already has a breakpoint switched on gets no second one. The Hook field starts with the hook of the break the agent is paused at, when that break is on a hook.
