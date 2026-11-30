# Debug

[← MMAPI](MMAPI.md)

MMAPI ships an in-game **debug agent**. It stages watches, breakpoints, and callable functions, can pause and single-frame step the game, and speaks a two-file JSON protocol. It is off by default, so the protocol stays dormant and inline breaks no-op until it is enabled.

## Enabling

The agent is gated by one config key. To enable it, set `debug_enabled` in the framework's own config file, `%LOCALAPPDATA%/FieldsOfMistria/mod_data/mmapi/mmapi.json`:

```json
{ "debug_enabled": true }
```

> [!NOTE]
> MOMI exposes no installer toggle for it. Edit the key directly before launching the game.

The key is read once on the first game frame and the file is not read again that session. Once enabled, the agent can be switched off and back on for the session from the [console](CONSOLE.md).

Enabling the agent does not turn emit on. The `state.json` snapshot is written only while something asks for it. See [Turning Emit On](#turning-emit-on).

## Hotkeys

The agent registers these through the hotkey registry the first time it is enabled. A debugger that has never been enabled registers none of them.

| Key | Action |
| --- | ------ |
| F7 | Show or hide the [debug bar](DEBUG_WINDOW.md#the-debug-bar). The `bar_key` config key changes it. |
| F8 | Open or close the [debug window](DEBUG_WINDOW.md#the-debug-window). The `window_key` config key changes it. |
| F9 | Pause / resume the game. |
| F10 | Step one frame (while paused). |

Pause sets the engine's own pause flag, so all pause-gated game logic freezes while draw events still run and audio keeps playing.

Begin-step work still runs while paused, including every `mmapi_register` tick and hotkey polling. MMAPI shares `PauseStatus.WINDOW` with the engine's focus-loss pause, so resuming an actually unfocused window may briefly unpause it until the next focus event restores the value.

## The Two-File Protocol

Any tool that can read and write JSON files can be a client. The MMAPI debug agent exchanges JSON with external clients under the framework's mod-data directory (`mod_data/mmapi/`):

| File | Direction | Carries |
| ---- | --------- | ------- |
| `control.json` | client → agent | Watch paths, breakpoints, hook breakpoints, the switch for a break on an error, commands (`pause`, `resume`, `step`, `set`, `call`, `keys`), and `emit`, which asks for the snapshot. |
| `state.json` | agent → client | The watched values, pause state, break reports, and the catalog of callable functions. |

While running, the agent polls `control.json` at most every 10th frame, and while [emit is on](#turning-emit-on) it writes `state.json` about 10 times a second. While paused, it polls every frame and writes `state.json` on every frame on which the snapshot changed, so a step or a changed watch is on disk the frame it happens. An idle paused game is written at the running rate, which keeps `engine_frame` moving as the heartbeat.

A client writes these keys to `control.json`. Every key is optional.

| Key | Holds |
| --- | ----- |
| `watch_paths` | An array of [paths](#watches-and-paths) to watch. |
| `breakpoints` | An array of [conditional breakpoints](#conditional-breakpoints). |
| `hook_breakpoints` | An array of [hook breakpoints](#hook-breakpoints). |
| `break_on_error` | `true` or `false`, the switch for [a break on an error](#a-break-on-an-error). |
| `emit` | `true` asks for the snapshot. See [Turning Emit On](#turning-emit-on). |
| `rev` | A whole number that names the batch of commands. |
| `commands` | An array of commands. Each is a struct with an `op` and the fields that `op` takes. |

The `op` of a command is one of these:

| `op` | Other Fields | Does |
| ---- | ------------ | ---- |
| `pause` | None. | Pauses the game. |
| `resume` | None. | Resumes the game. |
| `step` | None. | Advances one frame while paused. |
| `set` | `path`, `value` | Writes the value at the path. A refused write is logged as a warning in the `mmapi` log, and the snapshot carries no answer for it. |
| `call` | `fn` or `path`, `args`, `bind` | Calls a function. See [The Call Command](#the-call-command). |
| `keys` | `path` | Lists up to 300 keys at the path. |

The agent writes these keys to `state.json`:

| Key | Holds |
| --- | ----- |
| `rev`, `engine_frame` | The engine frame the snapshot was written on, which counts every frame. This `rev` is a heartbeat, and it is not the control file's `rev`. |
| `applied_rev` | The highest control file `rev` whose commands have run. |
| `paused` | Whether the agent has the game paused. |
| `game_frame` | A count of the frames the agent did not hold, so it rises by one on a step. It also rises while the game is in a pause of its own, such as an open menu, or a lost focus with the game's Pause on Unfocus setting on. |
| `step_request` | Whether a step is waiting to be taken. The agent takes a step before it writes the snapshot, so the snapshot reads `false`. |
| `pause_status` | The engine's pause flags, as a number. |
| `watches` | A struct that maps each watched path to its value. A path that is not found reads `<unresolved>`. |
| `last_break` | The record of the last [break](#breakpoints). |
| `active_break` | The break the agent is paused at. It is `null` while the game runs, and for a manual pause. |
| `last_call` | The last call, as `{ target, args, result, game_frame, rev }`, with `error` in place of `result` when the call failed. A batch of several calls leaves the last one. |
| `last_keys` | The last `keys` answer, as `{ path, keys, rev }`, with `error` when the command named no path. |
| `breakpoints`, `hook_breakpoints`, `break_on_error` | The agent's two lists and its switch, carried back. A hook entry marked [`once`](#hook-breakpoints) is left out after it is spent. |
| `functions` | The catalog of registered functions, each as `{ name, mod_name, description, args }`. |
| `caps` | What the agent's self-test found when it was enabled, as `{ global_accessor, struct_get, method_call }`, each `true` or `false`. |

| What The Agent Does | What An External Client Should Do |
| ------------------- | --------------------------------- |
| Runs a batch only when `control.json.rev` is greater than `state.json.applied_rev`. | Raise `rev` for every batch. On a fresh start, read `applied_rev` from `state.json` and number the first batch above it. |
| Force-writes the applied revision and restores it on the next launch, so a batch runs at most once. A call that takes the game down inside the call runs again on the next launch, until the control file is changed or removed. | Do not expect a batch left in the control file to run again. Send the commands as a new batch with a higher `rev` to repeat them. |
| Adopts watches and breakpoints on every poll, with no revision gate. | Treat the lists in the control file as the lists the agent will hold. Leave a list out to keep the agent's, and send an empty list only to empty it. |
| Publishes a call's result or error in `state.json.last_call`, and a `keys` list in `state.json.last_keys`, each with the `rev` of its batch. A call made from inside the game carries `null`. | Match an answer by its `rev`, and ignore one left standing from an earlier batch. |
| Writes no cadence snapshot while emit is off, but still writes once when it applies a new batch. | With emit off, expect that one write per batch and none between. |

### Turning Emit On

`state.json` is the snapshot, and emit is the switch that toggles writing to it. The file exists for external clients. The [debug window](DEBUG_WINDOW.md#the-debug-window), the [debug bar](DEBUG_WINDOW.md#the-debug-bar), and the [console](CONSOLE.md) read the debug agent's memory and not the file. Emit is off by default.

| Enabled By | How | Lasts |
| -------- | --- | ----- |
| An external client | Set `"emit": true` in `control.json`. | As long as that file exists. The debug agent notices the file, and its removal, at its next poll. |
| The config | Set `"debug_emit": true` in `mmapi.json`, alongside `debug_enabled`. | A game session unless later overridden. The key is read once when the debug agent starts. |
| The console | The console's `mmapi emit on` command. | Until running `mmapi emit off` or the game session ends. |

> [!NOTE]
> A client's setting cannot be turned off from inside the game, and a client cannot turn off the session's own switch, which starts from the config and which the console changes. If either is on, emit is on.

Below is a summary of the two-file protocol behavior with emit on and off:

| What | Emit On | Emit Off |
| ---- | ----------- | ------------ |
| `state.json` while running | Written about 10 times a second. | Not written. |
| `state.json` while paused | Written on every frame the snapshot changed. | Not written. |
| Commands in `control.json` | Read and applied. | Read and applied. |
| The write after a command batch | Made. | Made, so the batch is not run again on the next launch. |
| The watch and breakpoint lists | Kept in the agent. | Kept in the agent. |
| The debug window, the debug bar, and the console | Work independently. | Work independently. |

A client should write its control file first and then wait for `state.json`, since the debug agent writes nothing until it has seen the request. The file it finds may be left from an earlier session, with frame counters higher than the new session's, so a client must wait for `engine_frame` to change and not simply check for it to increment.

A client should remove its control file when it finishes, or emit stays on.

## Watches And Paths

Watches, breakpoints, and `set` address live game state through **dotted paths**:

- `global.__my_mod.state.x` walks from a named global.
- A bare head is read as a global when one has that name, so `__my_mod.x` works without the `global.` prefix.
- Any other bare head that names a game object walks a live instance of it, as in `obj_ari.x`. See [Instance Paths](#instance-paths).
- Numeric segments index arrays.

Anything the resolver can reach is watchable from the client with no registration. This is why the house pattern keeps all mod state in one `global.__<name>` struct.

### Instance Paths

A path may start at a live instance of a game object. The object's name is the head of the path.

| Form | Reads |
| ---- | ----- |
| `Game.last_serde_path` | The first live instance of the object. |
| `par_monster.1.hit_points` | The instance at that position, counted from zero. |
| `par_monster#1679-5.hit_points` | One instance, pinned by its id. |

Any object can be named, and so can a parent object such as `par_monster` or `par_NPC`. A path through a parent reads the instances of every object under it. A global is read before the object is looked for, so a global with an object's name is the one a bare head reads.

The [debug window](DEBUG_WINDOW.md#the-debug-window) lists each parent object that has a live instance beside the objects themselves. The installer collects the parent objects from the game's own GML, so a parent that only a mod's code creates objects under is not listed.

A position follows the engine's list of instances, so a path by position comes to mean another instance when one is created or destroyed. A pinned path names one instance for as long as it lives. Its label is the two numbers in the engine's id for the instance, which are its slot and the generation of that slot. The name before the `#` is for the reader, and the label alone finds the instance. The [debug window](DEBUG_WINDOW.md#the-debug-window)'s Browse tab writes pinned paths.

A path is unresolved when its object has no live instance, when its position is past the last one, and when its pinned instance is gone. The player and most other instances are (re)created on a room change, so a pinned path generally lasts until the room is left.

The installer also collects every name the game uses for a variable from the game's own GML. A variable the game's GML never names, such as one a mod alone gives an instance, is not listed.

### The Call Command

A `call` command names its target by `fn` or by `path`.

| Field | Meaning |
| ----- | ------- |
| `fn` | The name of a function registered with [`mmapi_debug_register_fn`](#mmapi_debug_register_fnname-fn-opts). |
| `path` | A dotted path to a method on a struct, such as `global.__my_mod.inventory.count`. It is read when `fn` is absent. |
| `args` | The arguments, as an array. Absent means none. |
| `bind` | For a call by `path`. Absent or `true` binds the struct in the path to the method, and `false` runs the function as it is. |

A method called by path runs with the struct before the last segment as its `self`, as when game code calls it as `thing.method()`. The debug agent binds that struct to every function it calls by path, since a static method or a plain function kept in a field carries no struct of its own. A function already bound to another struct, as a callback often is, is bound over, so send `"bind": false` to run it with the struct it was bound to. A registered function is always called as it is, and `bind` is not read for it.

`call` arguments are JSON values, passed through unchanged. Send `{ "$ref": "global.__my_mod.target" }` to pass the live value at a path, which becomes `undefined` when the path does not resolve.

### How Values Are Encoded

Snapshot encoding is defensive, so one watch cannot break the whole state file. Recursive depth is capped. A method, an instance, a pointer, or a similar value is written as `<unserializable>`, and a number that is not finite as `Infinity`, `-Infinity`, or `NaN`.

A watch whose encoding reaches 4,000 characters or more is written as `<too-large>`. A path to a value inside it is still watched in full. The same limit holds for the arguments and the result of a `call`, and for the value a condition breakpoint caught.

### Watching Hook Wiring

`global.__mmapi_debug_stats` carries an `mmapi_hook_stats()` snapshot. A control poll republishes it when a hook registration or a handler failure has changed the statistics. Watch it (or its `.hooks`, `.errors`, and `.wiring` children) to observe hook wiring live.

Hook names contain dots, so the `wiring` table swaps dots for underscores, so `.wiring.spells_cost` lists every handler on `spells.cost` in dispatch order, with its mod, kind, and priority.

### Watching Errors

`global.__mmapi_errors` counts every time a mod's code has thrown inside a call MMAPI made. `total` is the number the [debug bar](DEBUG_WINDOW.md#the-debug-bar) shows. `kinds` maps each kind to its count. `mods` maps each mod whose code threw to its own `total` and its counts by kind. `path_calls` counts the functions that threw when the agent called them by path, which belong to no mod.

Watch it, or one of its children, to follow the counts from outside the game. It is counted whether or not the agent is enabled. While the agent is enabled it is always present, and it reads zero until the first error.

There are six kinds:

| Kind | What threw |
| ---- | ---------- |
| `hook` | A hook handler. See [Error Isolation](HOOKS.md#error-isolation). |
| `installer` | A function queued with `mmapi_register`, which runs every frame. |
| `hotkey` | A hotkey's callback. |
| `save` | A modsave `save_fn` or `load_fn`, or save data that could not be written. |
| `command` | A console command a mod registered. |
| `call` | A function run through the debug agent, from the debug window or over the file protocol. |

Each of these is logged as an error in the failing mod's own log, except a `call`, which is in the mmapi log. `mmapi_hook_stats()` counts hook handlers alone, by mod. The console's `mmapi errors` lists every kind by mod, and `global.__mmapi_errors` holds the same counts for a client.

### Watching Hook Liveness

While debug is enabled, every dispatcher tallies its dispatches per hook, whether or not any handler is registered. Watch `global.__mmapi_debug.hook_counts` to see the tallies live, or call `mmapi_hook_liveness()` for the full report, which also lists the installed catalog's hooks that never dispatched.

A session that never enables debug tallies nothing. Many hooks fire only in specific game contexts, so a silent hook is not always a reason for concern. See [The Installed Catalog](HOOKS.md#the-installed-catalog) for the report's shape.

## Breakpoints

A break pauses the game and records what stopped it. There are four kinds.

| Kind | Fires When | Set By |
| ---- | ---------- | ------ |
| [Condition](#conditional-breakpoints) | A path's value meets a comparison, checked between frames. | The control file's `breakpoints`, or the [debug window](DEBUG_WINDOW.md#the-debug-window)'s Breaks tab. |
| [Hook](#hook-breakpoints) | A named hook is dispatched. | The control file's `hook_breakpoints`, or the Breaks tab. |
| [Error](#a-break-on-an-error) | A mod's code throws inside a call MMAPI made. | The control file's `break_on_error`, or the Breaks tab. |
| From mod code | A call to [`mmapi_debug_break`](#mmapi_debug_breaklabel-cond) or [`mmapi_debug_break_each`](#mmapi_debug_break_eachlabel) is reached. | The mod's own code. |

Every kind but a condition carries [the call stack](#the-call-stack-of-a-break) it was reached with.

### Conditional Breakpoints

A control file breakpoint is `{ path, op, value, enabled, mode }`. Operators are `==`, `!=`, `<`, `<=`, `>`, and `>=`. The value `<unresolved>` is allowed with `==` and `!=`, and matches a path that is not found. It is enabled when `enabled` is absent, and Boolean `false` or numeric zero disables it under the runtime's comparison rules.

When a condition fires the agent pauses, and the break is recorded as `{ kind, path, op, value, got, game_frame }`. `kind` is `level` or `edge`, and `got` is the value the path held.

Only `mode: "edge"` selects edge behavior, and a missing or any other mode is level-triggered. A new edge breakpoint records the current condition as its baseline, so adding one while the condition is already true does not pause immediately. It fires after the condition becomes false and then true. A level breakpoint pauses whenever its condition holds, with one resumed or stepped frame of grace before it can pause again.

No condition fires while the game is paused at a break of another kind. It is checked again after the resume, and fires then if it still holds.

### Hook Breakpoints

A hook breakpoint pauses the game when a named hook is dispatched. It answers what in the game led to a hook, which a condition cannot, since a condition is checked between frames and has no call stack.

The control file carries them as `hook_breakpoints`, a list of its own beside `breakpoints`. An entry is `{ hook, enabled, once }`.

| Field | Meaning |
| ----- | ------- |
| `hook` | The hook's name, such as `game.clock_tick`. Any name is taken, since a mod may dispatch a hook of its own. |
| `enabled` | Absent or `true` is on, and `false` is off. |
| `once` | `true` makes the entry fire one time. It is spent when the game leaves the break it caused, on a resume or a step. The agent then leaves a spent entry out of the list it takes from the control file, so `hook_breakpoints` in the snapshot shows it gone while the file still carries it. To arm the same hook again, leave the entry out of the file until the agent has read it once, and then put it back. |

When the hook is dispatched the agent pauses, and the break is recorded as `{ kind: "hook", hook, game_frame, stack }`. `stack` is [the call stack](#the-call-stack-of-a-break) of the dispatch starting at the line in the game that dispatched the hook. The pause takes hold on the next frame, so the frame that dispatched the hook runs to its end, and the hook's handlers run as usual.

No hook breakpoint fires while the game is already paused at a break. When several dispatches fire in a single frame, only the first is recorded, and a hook that keeps being dispatched during the pause does not fire again. A hook dispatched every frame pauses again one frame after each resume, just as a level condition that always holds does.

A control file that leaves `hook_breakpoints` out keeps the list the agent has.

### A Break On An Error

With its switch on, the debug agent pauses the game when a mod's code throws inside a call MMAPI made, and keeps the call stack of the throw.

The switch is off at the start of every session. The control file carries it as `break_on_error`, which may be set to `true` or `false`. A control file that omits the value keeps the switch as-is, and the snapshot carries it back under the same name. In the game it is the Error kind on [the debug window](DEBUG_WINDOW.md#the-debug-window)'s Breaks tab.

It covers the six kinds of call that the [debug bar](DEBUG_WINDOW.md#the-debug-bar)'s error count covers, which are a hook handler, an installer, a hotkey callback, a modsave function, a console command, and a function the debug agent ran.

The break is recorded as `{ kind: "error", error_kind, mod_name, hook, message, game_frame, stack }`.

| Field | Holds |
| ----- | ----- |
| `error_kind` | The kind of call: `hook`, `installer`, `hotkey`, `save`, `command`, or `call`. |
| `mod_name` | The mod whose code threw. `null` for a function the agent ran by path. |
| `hook` | The hook when the call was a hook handler. `null` for every other kind. |
| `message` | The error's message without its backtrace. |
| `stack` | [The call stack](#the-call-stack-of-a-break) as it was at the throw. The first row is the line that threw. MMAPI's own rows come under the mod's, and under those is the game code that led to the call. |

The pause follows the rule of a hook breakpoint. The first error in a frame is the one kept, an error that arrives while the agent sits at a break changes nothing, and the frame runs to its end. The error is still counted and logged. The switch stays on until it is turned off, so code that throws every frame pauses the game again on every resume.

The engine records the stack when an error is raised, and MMAPI reads it when the error reaches MMAPI's own catch. Two limits follow from that.

| Case | What The Break Shows |
| ---- | -------------------- |
| The mod catches its own error | Nothing. The error never reaches MMAPI, so there is no break, and no error is counted either. |
| The mod catches an error and throws it again | The line of the second throw. The line that first threw is lost, since the mod's own catch received the message alone. |

When the error's own stack holds no frame MMAPI can read, the break carries the stack as it stood where MMAPI caught the error. That shows what led to the call, and not the line that threw.

### The Call Stack Of A Break

A break made from mod code, by [`mmapi_debug_break`](#mmapi_debug_breaklabel-cond) or [`mmapi_debug_break_each`](#mmapi_debug_break_eachlabel), carries the call stack it was reached with, as `stack` in its record. So does a break on a [hook](#hook-breakpoints), and so does a break on an [error](#a-break-on-an-error). The game is paused between frames, so this is the stack as it stood at the call, kept for looking at afterward. The debug window shows it on its [Stack tab](DEBUG_WINDOW.md#the-stack-tab).

`stack` is a list of rows, the innermost call first. It starts at the line that made the break, for a hook at the line that dispatched it, and for an error at the line that threw.

| Row | Holds |
| --- | ----- |
| `{ path, line, owner }` | The file's path in the archive, the line, and whose code it is. `owner` is `mmapi`, `game`, a mod, or `unknown` for a file outside the game's scripts and objects. A mod reads as the name it declared, or as its script folder when it never declared. |
| `{ hidden: true }` | A frame in the script folder of a mod that called [`mmapi_debug_exclude()`](#mmapi_debug_exclude). It has no path and no line. |

The rows leave out four things:

1. The framework's own frames at the top are not listed.
2. A native function that called back into GML has no row.
3. A `try` shows as one row, not two.
4. The function MMAPI calls a mod's code through, while the break on an error is on, has no row.

`stack` is `null` when no stack was captured. That is the case for the whole session when an excluded mod's script folder could not be read, since its frames could not be told from the rest. It is an empty list when a stack was captured and held no frame MMAPI could read.

A line number is the line of the file as it is currently installed, which may differ from the game's pristine file wherever an MMAPI seam added lines around it.

> [!IMPORTANT]
> A line number will only be exact in GML files that contain only ASCII characters. Mods should ensure their GML files contain only ASCII for exact line numbers to appear in call stacks.

## The Mod-Facing API

`mmapi_debug_break` and `mmapi_debug_break_each` are inert while the agent is disabled. The function registry still operates on in-memory state, and its contract below says when the live debug agent becomes involved.

### `mmapi_debug_break(label, cond)`

Pauses the game when `cond` becomes true, **edge-triggered per label**. After firing, the label must be observed with `cond` false before it can fire again. Place it somewhere that runs every frame (or at least on both sides of the edge).

```gml
// Pause on the frame the wave counter first reaches 3.
function arena_mod_tick() {
    mmapi_debug_break("wave_three", global.__arena_mod.wave >= 3);
}
```

Firing pauses the game the same way F9 does, records the break as `{ kind, label, game_frame, stack }` in the state snapshot, where `kind` is `mmapi_debug_break` or `mmapi_debug_break_each`, and logs an Info line. A break's line is written to the `mmapi` log immediately. Resume the game with F9 or from the client. See [The Call Stack Of A Break](#the-call-stack-of-a-break) for `stack` information.

### `mmapi_debug_break_each(label)`

Pauses each time the call is reached, with no edge and no condition. While the game stays paused, reaching the same label again does nothing, so code that runs during a pause stops once for each pause.

```gml
function arena_mod_on_monster_death(_ctx) {
    mmapi_debug_break_each("monster_death");
}
```

> [!WARNING]
> Do not place this unconditionally on a line that runs every frame. It will re-pause every frame after every resume.

### `mmapi_debug_register_fn(name, fn, opts)`

Publishes a function to the debugger's call surface, so the client can invoke it by name. `opts` is `{ mod_name, description, args }`, where `args` is an array of `{ name, type, default, optional }` descriptors so the client can render a typed argument form. `default` is a reserved word in the engine's parser, so it cannot appear as a bare key in a struct literal. Build the descriptor without it and set the field through the struct accessor, as the example does.

```gml
function warp_kit_debug_warp(_location) {
    // the teleport takes a LocationId, so resolve the name first (undefined for an unknown one)
    var _id = try_string_to_location_id(_location);
    if (_id != undefined && instance_exists(obj_ari)) {
        ari_teleport_to_room(_id, 0, 0);
    }
}

var _location_arg = { name: "location", type: "string" };
_location_arg[$ "default"] = "town";

mmapi_debug_register_fn("warp_kit.warp", warp_kit_debug_warp, {
    description: "Warp the player to a named location",
    args: [_location_arg],
});
```

The call is guarded. A throwing function is reported back to the client as an error and cannot take the debug agent down with it. An argument written as `{"$ref": "path"}` is resolved through the path resolver to the live value first. Registration works while the agent is disabled, but the catalog is only published once it is enabled. Callable names share one registry, so a later identical name replaces the earlier entry without a warning. Prefix every name with your mod's name.

> [!TIP]
> A recommended pattern is to register `*_debug_*` driver functions **only when the debug agent is enabled**. A normal build then registers nothing and claims no keys, while a debug session can drive the mod's real code paths on demand.

Make the check in the mod's installer:

```gml
function warp_kit_install() {
    if (global[$ "__warp_kit_debug_checked"] != undefined) { return; } // run once
    global.__warp_kit_debug_checked = true;

    var _cfg = mmapi_config_load("mmapi");
    if (mmapi_config_get(_cfg, "debug_enabled", false) == true) {
        mmapi_debug_register_fn("warp_kit.warp", warp_kit_debug_warp);
    }
}

// Put this behind the mod's registration latch.
mmapi_register(warp_kit_install);
```

### `mmapi_debug_exclude()`

Keeps the calling mod out of the debugger's in-game listings. Call it once, on the line immediately after `mmapi_mod_declare`.

```gml
mmapi_mod_declare("arena_mod", "1.0.0");
mmapi_debug_exclude();
```

The table below shows the effect in the [debug window](DEBUG_WINDOW.md#the-debug-window) and on a [break](#breakpoints), where `<name>` is the name the mod declared:

| Surface | Effect |
| ------- | ------ |
| The debug window's Browse tab | Every global whose name contains `<name>` as whole words between underscores is not in the globals list, and a dot in a global's name counts as an underscore. That covers `global.__<name>` and `global.__<name>_<more>`. |
| A path typed in the debug window | A path that starts at one of those globals reads as a path that is not found, so the window takes no watch and no breakpoint on it, and Set is refused. |
| The debug window's Call tab | The mod's registered functions are not listed or counted, so nothing in the window calls one. |
| [The call stack of a break](#the-call-stack-of-a-break) | A frame in the mod's script folder is replaced with a row that states it is hidden. |
| [A break on an error](#a-break-on-an-error) | The break still fires for the mod's own error. It names the mod and shows the error's message. The mod's frames in its stack are hidden. |

To ensure globals are excluded, prefix the mod's name in the name of every global the mod owns, such as `__<name>` or `__<name>_<something>`. A global whose name does not contain the mod's name stays visible in the debugger. Data the mod keeps inside one of the game's own globals is always visible, as the mod does not own that global.

## The In-Game Console

The game ships its own debug console, named `bugger`, which is controlled by the optional command-line argument `--debug-tools=true`. While the MMAPI debug agent is enabled, MMAPI installs an `mmapi` command in the console with several subcommands that control the agent.

See [Console](CONSOLE.md) for information about the launch argument, the related MMAPI config keys, console host mode, every `mmapi` subcommand, and mod-registered commands.

## The Debug Bar

While the MMAPI debug agent is enabled, a one-line status bar lies across the top of the screen. It shows whether emit is on, whether the game is running, paused, or at a break, the game frame, and the session's error count.

See [The Debug Bar](DEBUG_WINDOW.md#the-debug-bar) for information about each piece of the bar, its hotkey, and its config key.

## The Debug Window

The debug window is the MMAPI debug agent's input surface inside the game. It has tabs for watches, breakpoints, browsing game state, calling registered functions, and the call stack of a break.

See [The Debug Window](DEBUG_WINDOW.md#the-debug-window) for information about each tab, what a typed path may read, and its config key.
