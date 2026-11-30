# Console

[← MMAPI](MMAPI.md)

The game ships its own debug console, `bugger`. MMAPI bridges the [debug agent](DEBUG.md) into it, so the debug agent's pause and step, reports, and switches can be controlled from inside the console. A mod can also publish commands of its own with a single registration. If the game is launched without the flag that enables the debug console, MMAPI can build (host) it instead.

This page covers opening the console, what the bridge installs, host mode, every `mmapi` subcommand, mod commands, and their limits. The helper functions are listed in the [API Reference](API_REFERENCE.md#console).

> [!NOTE]
> For information about reading and writing state, calling a mod's registered debug functions, and setting watches and breakpoints, see the [debug window](DEBUG_WINDOW.md#the-debug-window) documentation.

## Opening The Console

The engine builds the console only when the game is launched with the debug flag, `--debug-tools=true`, which the log names `DEBUG_TOOLS`. For example:

```powershell
& .\FieldsOfMistria.exe --debug-tools=true
```

| Argument | Effect |
| ---- | ------ |
| `--debug-tools=true` | Builds the console. |
| `--auto-start=continue` | Skips the title screen and loads the most recent save. It re-triggers on every return to the title. |

The debug flag also spawns `obj_cosmic_debug`, the engine's own draw debug overlay, and makes the title screen's transitions instant, which is the quickest sign that the flag was set.

Without the debug flag, MMAPI builds the console itself once a save is loaded when the `console` key is `host`. See [Host Mode](#host-mode).

| Key | Action |
| --- | ------ |
| Delete or F2 | Open or close the console. |
| Enter | Run the command. |
| Tab or Right | Accept the suggested auto-completion. |
| Up and Down | View the history. |

`help` lists every command and `<command> help` describes one. Every line the console prints also lands in the engine log through `trace`, so a terminal launch streams it on stdout.

> [!WARNING]
> Close the console before returning to the title screen. A console left open may cause gameplay keys to stop responding after a save reload.

## The Console Bridge

The bridge runs once the [debug agent](DEBUG.md#enabling) is enabled, from the first world frame of a loaded save. The console exists on the title screen but only accepts MMAPI's commands once a save is loaded. Returning to the title screen rebuilds the console, and the bridge installs into the new console instance, which is recorded in the mmapi log:

```text
console: DEBUG_TOOLS on, bridging into the game's console
console: bridged instance 1 (90 commands, 3 from mods)
```

For each console instance, the bridge installs the `mmapi` command and installs every mod-registered command the instance does not contain yet. Mod commands registered later are installed on the subsequent frame after registering.

The `console` key in `mmapi.json` controls it. It sits beside `debug_enabled` and is read once per session.

| Value | Meaning |
| ----- | ------- |
| `"auto"` | The default behavior. Bridges a console the engine built, which is only when the debug flag is on. |
| `"host"` | Bridges a console when the engine built one, or builds a console instance when the debug flag is off. |
| `"off"` | Leaves the console alone. MMAPI and mod commands aren't bridged. |

```json
{ "debug_enabled": true, "console": "auto" }
```

> [!NOTE]
> With the debug flag on, `host` behaves the same as `auto`, because the engine already built the console.

### Host Mode

With `console` set to `host` and the debug flag off, MMAPI builds the game's console itself on the first world frame of a loaded save. The mmapi log records the build and the bridge:

```text
console: DEBUG_TOOLS off, mode host, built the game's console (87 commands, build 1)
console: bridged instance 1 (91 commands, 3 from mods)
```

## The `mmapi` Command

`mmapi` alone prints the subcommand names, and `mmapi help` provides details for each one on its own line. `mmapi <subcommand> help` prints a subcommand's help line with its full description.

### Pausing And Stepping

| Line | Does |
| ---- | ---- |
| `mmapi pause` | Pause game logic. |
| `mmapi resume` | Resume game logic. |
| `mmapi step` | Advance one frame while paused. |

> [!TIP]
> The console continues receiving input while the game is paused, and so does the MMAPI [debug window](DEBUG_WINDOW.md#the-debug-window).

### Reports

| Line | Does |
| ---- | ---- |
| `mmapi status` | A one-line summary of the MMAPI debug agent's state. While the game is paused at a break, a second line names the break. |
| `mmapi status console` | A summary of the console indicating the current mode and how many mod commands it carries. |
| `mmapi hooks [stats]` | A summary of every hook with registered handlers and its handler count. The list shows up to 60 hooks and counts the rest. A summary of handler errors follows when there are any. |
| `mmapi hooks wiring <hook>` | Lists all of the handlers registered for the specified hook in dispatch order, along with the mod, kind, and priority. |
| `mmapi hooks liveness` | A one-line summary of hook activity for the session. The lists of silent and undeclared hooks are written to the `mmapi` log in full. See [Watching Hook Liveness](DEBUG.md#watching-hook-liveness). |
| `mmapi errors` | A summary and tally of the error kinds each mod has thrown. See [Watching Errors](DEBUG.md#watching-errors) for the different kinds. |
| `mmapi mods` | Lists all declared mods and their versions. |

### Switches

| Line | Does |
| ---- | ---- |
| `mmapi log <level>` | Set the MMAPI log level to `trace`, `debug`, `info`, `warn`, or `error`. |
| `mmapi emit on\|off` | Turn the MMAPI debug agent's emit on or off for the session. See [Turning Emit On](DEBUG.md#turning-emit-on). |
| `mmapi agent on\|off` | Enable or disable the MMAPI debug agent for the session. Disabling it resumes a paused game and closes the debug window. F9, F10, and `mmapi pause`, `resume`, and `step` do nothing until it is enabled again. |
| `mmapi bar [on\|off]` | Show or hide the MMAPI [debug bar](DEBUG_WINDOW.md#the-debug-bar). |
| `mmapi window [on\|off]` | Open or close the MMAPI [debug window](DEBUG_WINDOW.md#the-debug-window). |

## Mod Commands

`mmapi_console_register(name, fn, opts)` publishes a function as a console command and as an entry in the agent's function catalog. Therefore the MMAPI [debug window](DEBUG_WINDOW.md#the-debug-window) Call tab, an external client, and the console's auto-completion all see it.

> [!NOTE]
> For a mod that excludes itself via `mmapi_debug_exclude()`, the MMAPI [debug window](DEBUG_WINDOW.md#the-debug-window) Call tab omits the entry.

### The Registration

`opts` is `{ mod_name, description, args }`, the same shape that `mmapi_debug_register_fn` takes. `mod_name` defaults to the current mod, and `description` is shown in the help and the catalog. Each field in `args` is a descriptor:

| Field | Meaning |
| ----- | ------- |
| `name` | The argument's name, shown in the signature and the help. |
| `type` | How the console's string is coerced before the call. See below. |
| `default` | The value used when the argument is omitted. It also marks the argument optional. `default` is a reserved word in the engine, so set it through the struct accessor, `_arg[$ "default"] = "town"`. |
| `optional` | `true` marks the argument optional without a default. |
| `values` | An array of strings the console offers as completions and the help lists. |
| `help` | A line shown beside the argument in the help. |

The arguments arrive by position, in the descriptor's order, coerced by `type`:

| Type | Coercion |
| ---- | -------- |
| `string` | The text as typed. |
| `number`, `int`, `real`, `float` | A number when the text is one, otherwise the text. |
| `bool` | `true` for `true` or `1`, `false` for `false` or `0`, otherwise the text. |
| anything else, or no type | A literal. See [Literals](#literals). |

> [!IMPORTANT]
> The console does not reject a command when an argument is missing, even one that is not marked optional. A missing argument arrives as `undefined`, or as its `default` when it has one, so a mod's function must check each argument it needs before it uses it.

The console prints the return value as compact JSON. When the function throws, the console prints the error's message, and the full text is logged as an error under the mod's name.

### Literals

An argument with no type, or with a type the table above does not list, is read as a literal. `mmapi_console_parse_value(text)` reads one the same way from mod code.

| Text | Value |
| ---- | ----- |
| `true`, `false` | A boolean. |
| `null`, `undefined` | `undefined`. |
| `42`, `-1.5` | A number. |
| `@global.__my_mod.target` | A reference to that path, as a struct whose one field, `$ref`, holds the path. |
| anything else | Text. Quote a value that contains spaces. |

### Names

Console command names are single tokens, and the catalog convention is `<mod>.<command>`, so a dotted name lands as the top-level `<mod>` with `<command>` as its subcommand. Registrations that start with the same `<mod>` all sit under that one top-level command, and typing it alone lists them. A name without a dot becomes a top-level command of its own.

> [!IMPORTANT]
> The game's own commands are never replaced, and neither are MMAPI's. A name whose top-level part is one of them is refused, with one warning in the mod's log.

A name that a mod registered before is not refused. Registering it again replaces the function. When the description or the arguments changed as well, the console builds the command again on the next frame. Register once, inside your mod's registration latch.

### A Complete Example

```gml
function warp_kit_warp(_location, _x, _y) {
    if (_x == undefined) { _x = 0; }
    if (_y == undefined) { _y = 0; }
    // the teleport takes a LocationId, so resolve the name first (undefined for an unknown one)
    var _id = try_string_to_location_id(_location);
    if (_id == undefined) { return "unknown location: " + string(_location); }
    if (instance_exists(obj_ari)) {
        ari_teleport_to_room(_id, _x, _y);
    }
    return "warped to " + string(_location) + " at " + string(_x) + ", " + string(_y);
}

function warp_kit_where() {
    if (!instance_exists(obj_ari)) { return "no player"; }
    return location_id_to_string(CURRENT_LOCATION_ID) + " " + string(obj_ari.x) + ", " + string(obj_ari.y);
}

function warp_kit_register_console() {
    var _location_arg = { name: "location", type: "string", values: ["town", "farm"], help: "a location name" };
    _location_arg[$ "default"] = "town";
    var _x_arg = { name: "x", type: "number", optional: true, help: "x-coord in that room" };
    var _y_arg = { name: "y", type: "number", optional: true, help: "y-coord in that room" };

    mmapi_console_register("warp_kit.warp", warp_kit_warp, {
        description: "Warp the player to a location by name.",
        args: [_location_arg, _x_arg, _y_arg],
    });
    mmapi_console_register("warp_kit.where", warp_kit_where, {
        description: "The player's current location and position.",
    });
}
```

Call `warp_kit_register_console()` from the mod's registration function once, inside its latch.

In the console, use it as follows:

```text
>> warp_kit
Commands: warp, where. `warp_kit help` describes each.
>> warp_kit warp help
warp [LOCATION] [X] [Y]
  Warp the player to a location by name.
ARGUMENTS:
  location [optional, default town] one of town, farm  a location name
  x [optional]  x-coord in that room
  y [optional]  y-coord in that room
>> warp_kit warp farm 1097 1323
Called: warp_kit.warp -> "warped to farm at 1097, 1323"
>> warp_kit where
Called: warp_kit.where -> "farm 1097, 1323"
```

### The Helper Functions

| Function | What it does |
| -------- | ------------ |
| `mmapi_console_available()` | Whether a console exists this session, built by the engine or hosted by MMAPI. |
| `mmapi_console_echo(text)` | Post a line to the console, wrapped, or to the log of the mod that called it when there is none. |
| `mmapi_console_execute(line)` | Run a line through the console's own parser. The console catches and prints its own errors. |
| `mmapi_console_parse_value(text)` | The literal parser, for a mod that wants the same rules in its own command. |

## Limits

- There is no console without the debug flag unless `console` is set to `host`. In `auto` mode the bridge reports that "the game built no console, nothing to bridge" in the mmapi log and does nothing else.
- The bridge runs from the first world frame of a loaded save, so the console only carries MMAPI's commands once a save is loaded, and a hosted console only exists from that point onward.
- A function registered with `mmapi_debug_register_fn` alone is not a console command. Call it from the MMAPI [debug window](DEBUG_WINDOW.md#the-debug-window) Call tab, or register it with `mmapi_console_register`.

## Troubleshooting

| Symptom | Cause and fix |
| ------- | ------------- |
| Delete opens nothing. | The debug flag is off and `console` is not set to `host`, so no console was built. Launch the game with `--debug-tools=true`, or set `console` to `host` and load a save. |
| Delete opens nothing in host mode. | The MMAPI debug agent is not enabled, no save is loaded yet, or a console build failed and the mmapi log contains a warning saying so. |
| `mmapi` is an unrecognized command. | The MMAPI debug agent is not enabled, the `console` key is set to `off`, or no save is loaded yet. Set `debug_enabled` in `mmapi.json`, check the key, and load a save. |
| Gameplay keys stop responding after a return to the title. | The console was open when the title screen freed it. Open and close it with Delete or F2. |
| A mod command is missing. | Its name collides with a game command or sits under the `mmapi` head. The mod's log contains one warning saying so. |
