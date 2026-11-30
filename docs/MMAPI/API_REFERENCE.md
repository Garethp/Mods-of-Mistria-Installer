# API Reference

[← MMAPI](MMAPI.md)

The public `mmapi_*` helper areas and their working contracts. For the hook engine itself, see [Hooks](HOOKS.md). For the debug agent, see [Debug](DEBUG.md).

## Core

These helpers cover mod identity and lifecycle.

| Function | What it does |
| -------- | ------------ |
| `mmapi_mod_declare(mod_name, version)` | Declare identity/version and set current attribution for later hook, hotkey, and `mmapi_register` registrations. MMAPI restores that attribution around queued callbacks. Logging and mod-save calls take an explicit mod name. |
| `mmapi_register(install_fn)` | Queue a function the framework calls **every frame** from the game's step begin, starting with the first frame. The first call is the first safe moment for file IO, and every later call is a per-frame tick. The function must be idempotent, and the queue call itself must be latched because registrations are not de-duplicated. |
| `mmapi_current_mod()` | The mod the framework currently attributes work to. |
| `mmapi_io_is_ready()` | `false` during boot, `true` from the first frame's drain on. |

See [Mod Anatomy](MOD_ANATOMY.md#the-lifecycle) for how these fit the lifecycle.

## Config

JSON configuration helpers. All mod data lives under the game's `%LOCALAPPDATA%` directory. Due to engine constraints, that is the only location GML can write to.

Each mod gets `%LOCALAPPDATA%/FieldsOfMistria/mod_data/<mod>/` for its config, logs, and per-save data, and its config file is `mod_data/<mod>/<mod>.json`.

| Function | What it does |
| -------- | ------------ |
| `mmapi_config_load(mod_name)` | Low-level load of the parsed JSON value. A missing file yields `{}`, and a corrupt primary first tries its last-good `.bak`. It does not shape-check, so prefer `mmapi_config_read_valid` for the standard struct contract. |
| `mmapi_config_save(mod_name, cfg)` | Preserve the old valid file as `<mod>.json.bak`, then write the struct. |
| `mmapi_config_get(cfg, key, default)` | Read one key with a default. |
| `mmapi_config_get_range(cfg, key, default, min, max)` | Return the value when it compares inside the inclusive range, otherwise the default. This legacy helper neither clamps nor checks the value's type. |
| `mmapi_config_read_valid(mod_name, version)` | Load only a struct with the matching numeric `__config_version`, and otherwise return `{}` so fields take their defaults. |
| `mmapi_config_version_ok(cfg, version)` | Test that version contract directly. |
| `mmapi_config_bool(cfg, key, default)` | Read a genuine Boolean, otherwise the default. |
| `mmapi_config_number(cfg, key, default, min, max)` | Read a number in the inclusive range, normalized with `real()`, otherwise the default. It does not clamp. |
| `mmapi_config_write(mod_name, version, cfg)` | Stamp `__config_version`, preserve the last-good copy, and write the normalized struct. |
| `mmapi_config_path(mod_name)` / `mmapi_config_dir(mod_name)` / `mmapi_mod_data_dir(mod_name)` | The file and directory paths. |

### The House Pattern

Load lazily (never at top-level boot), reject an old schema as a unit, validate every key, then write the normalized struct back so players see every key with its current value. Increment the version when an old file cannot safely map to the new schema.

```gml
#macro MY_MOD_CONFIG_VERSION 1

function my_mod_config() {
    if (global[$ "__my_mod_cfg"] != undefined) {
        return global.__my_mod_cfg;
    }
    var _source = mmapi_config_read_valid("my_mod", MY_MOD_CONFIG_VERSION);
    var _cfg = {
        bite_multiplier: mmapi_config_number(_source, "bite_multiplier", 1.0, 0.1, 10.0),
        show_hud: mmapi_config_bool(_source, "show_hud", true),
    };
    mmapi_config_write("my_mod", MY_MOD_CONFIG_VERSION, _cfg);
    global.__my_mod_cfg = _cfg;
    return _cfg;
}
```

An absent primary is a fresh config and does not resurrect a stray backup. A primary that exists but no longer parses does try `<mod>.json.bak` and logs the recovery. Keep enum allow-lists, arrays, and other mod-specific validation explicit beside the Boolean and number helpers.

## Log

Leveled logging to the console and a per-mod log file at `mod_data/<mod>/logs/<mod>.log`. `MmapiLogLevel` has five levels, `Trace`, `Debug`, `Info`, `Warn`, and `Error`.

| Function | What it does |
| -------- | ------------ |
| `mmapi_log_trace/debug/info/warn/error(mod_name, message)` | One call per level. |
| `mmapi_log(level, mod_name, message)` | The general form. |
| `mmapi_log_set_level` / `mmapi_log_get_level` / `mmapi_log_level_from_string` | Level control. The shared default comes from `log_level` in `mod_data/mmapi/mmapi.json`, not from each mod's config, and defaults to Info. Trace is file-only. |
| `mmapi_warn_rate_limited(key, mod_name, message)` | Logs the first occurrence immediately, then one per 60. Keys share one framework-wide counter, so prefix yours with the mod name. |
| `mmapi_error_rate_limited(key, mod_name, message)` | The same at the error level. The framework uses it when a mod's code throws inside a call the framework made, which covers a hook handler, a queued install function, a hotkey callback, a modsave function, and a console command. |
| `mmapi_log_flush(mod_name)` | Forces that mod's file sink after IO is ready. Do not flush at top-level boot. Use it from a handler or tick. |
| `mmapi_log_set_sinks(console_on, file_on)` | Selects the shared sinks. |

Logging is **safe at boot**. Info and above buffer in memory and flush on the first frame. The configured Debug/Trace threshold is read only after IO becomes ready, so boot-time Debug and Trace are filtered unless code first calls `mmapi_log_set_level`. Trace, Debug, and Info normally flush after 20 pending lines, while Warn and Error flush immediately. Each flush rewrites the accumulated log for the current session. When proving that a one-off handler fired, log at Warn or call `mmapi_log_flush("my_mod")` after the Info line from gameplay time.

## Mod Save Files

Per-save mod data, as a JSON sidecar driven by the game's own save and load. MMAPI extracts the prefix between `game-` and the next dash in the save path, then writes `mod_data/<mod>/saves/<prefix>.json`.

```gml
mmapi_modsave_register("my_mod", my_mod_save_collect, my_mod_save_apply);
```

`collect` takes no arguments and returns a plain struct to persist (numbers, strings, bools, arrays, and plain structs only, per [save_json_file](MOD_ANATOMY.md#save_json_file-throws-on-non-plain-values)). `apply(data)` receives it after a save loads. A fresh save passes `undefined`. Version your schema with a field in the struct so an old sidecar can be migrated or discarded.

Returning `undefined` from `collect`, or throwing before it returns, skips that write and preserves the previous sidecar. Callback failures are contained and logged as rate-limited errors, so the remaining registrations still run. Before overwriting a valid sidecar, MMAPI preserves `<prefix>.json.bak`, and if the primary later exists but cannot parse, load tries that last-good copy. A merely missing primary is treated as fresh and does not revive the backup.

> [!WARNING]
> Register once, inside your latch. Mod-save registrations are not de-duplicated.

## Hotkey

Keyboard and gamepad hotkeys use a shared registry, so mods do not fight over raw input polling. A config value that may name either device resolves through both maps:

```gml
var _button = my_mod_config().activation_button;   // e.g. "HOME", "F6", "GAMEPAD_Y"
var _vk  = mmapi_hotkey_vk_from_name(_button);
var _pad = mmapi_hotkey_pad_from_name(_button);
if (_vk != undefined) {
    mmapi_hotkey_register(_vk, my_mod_on_hotkey);
} else if (_pad != undefined) {
    mmapi_hotkey_register_pad(_pad, my_mod_on_hotkey);
}
```

`mmapi_hotkey_vk_from_name` is *case-sensitive*. It accepts `F1` through `F12`, single digits `0` through `9`, uppercase `A` through `Z`, and `INSERT`, `DELETE`, `HOME`, `PAGE_UP`, `PAGE_DOWN`, `SHIFT`, or `CONTROL`.

`mmapi_hotkey_pad_from_name` (also *case-sensitive*) accepts `GAMEPAD_A`, `GAMEPAD_B`, `GAMEPAD_X`, `GAMEPAD_Y`, `GAMEPAD_LEFT_SHOULDER`, `GAMEPAD_RIGHT_SHOULDER`, `GAMEPAD_LEFT_TRIGGER`, `GAMEPAD_RIGHT_TRIGGER`, `GAMEPAD_DPAD_UP`, `GAMEPAD_DPAD_DOWN`, `GAMEPAD_DPAD_LEFT`, `GAMEPAD_DPAD_RIGHT`, `GAMEPAD_LEFT_STICK`, `GAMEPAD_RIGHT_STICK`, `GAMEPAD_SELECT`, and `GAMEPAD_START`. Each map returns `undefined` for the other family's names, so validate a both-families config with `_vk != undefined || _pad != undefined`.

> [!NOTE]
> The `A`/`B`/`X`/`Y` names follow the Xbox (XInput) layout by *position*, so `GAMEPAD_Y` is the top face button and `GAMEPAD_A` the bottom. Controllers with other label layouts (e.g. a Switch Pro Controller through Steam Input) fire by position, so the label printed on the button may differ unless the player enables their controller's native-layout option in Steam.

> [!WARNING]
> `ALT`, `PAUSE_BREAK`, `CAPS_LOCK`, `NUM_LOCK`, `SCROLL_LOCK`, and `NUMPAD_0` through `NUMPAD_9` are not supported. A mod configured with them will fall back to its default binding.

The callback takes no arguments. A keyboard key the engine cannot poll is rejected at registration with a warning (and disabled with a single warning if the engine rejects it later). Gamepad bindings poll every connected controller and fire on any of them. A disconnected controller is not an error, and the binding simply waits for one. Callback failures are isolated and rate-limited, and polling continues.

Two mods on the same binding both fire with a warning. Keyboard and gamepad are separate namespaces, so `F1` and `GAMEPAD_A` never conflict. Registrations are not de-duplicated, even when the mod, key, and callback are identical, so register once inside your latch.

While a text field has the keyboard, a hotkey on a key that types stays quiet. That covers the game's own name entry as well as the console's line and the debug window's fields. The function keys, the navigation keys, SHIFT, and CONTROL go on working. A key registered by a code that has no name above, such as Enter, Escape, or an arrow key, stays quiet as well.

### Compound Bindings

A binding may also be a chord of `"+"`-joined names from the vocabularies above, in any device mix. Examples include `"SHIFT+F5"`, `"GAMEPAD_LEFT_SHOULDER+GAMEPAD_A"`, and `"CONTROL+GAMEPAD_Y"`. The **last** name is the trigger and fires on its press edge. Every earlier name must be held at that moment. Resolve and register through the binding pair:

```gml
var _binding = mmapi_hotkey_binding_from_name(my_mod_config().activation_button); // "SHIFT+F5", or any single name
if (_binding != undefined) {
    mmapi_hotkey_register_binding(_binding, my_mod_on_hotkey);
}
```

`mmapi_hotkey_binding_from_name` accepts everything the two single-name maps accept, and a plain `"F6"` resolves to a one-part binding, so it can validate any hotkey config value in one call. Any unrecognized or empty token makes the whole name invalid.

A matched chord **consumes its trigger for that frame**. Bare registrations on the same key or button stay quiet, so `SHIFT+F5` is not also `F5`. This is a guarantee, not an option. A single-part binding registered through `mmapi_hotkey_register_binding` is a bare registration for this rule, so it stays quiet too. When several hotkeys fire on one frame, chords fire first, then single-part bindings, then keys registered by code, then pad buttons registered by code. Within each group they fire in the order they were registered. Registering a chord over an existing bare binding (or the reverse) logs a one-time overlap warning naming both mods, unless one mod owns both bindings.

Pad parts of a chord must all read from a single connected controller. Keyboard parts are read globally, which is what makes mixed-device chords work.

Held-pattern mods act while a binding is down rather than on a press. For them, `mmapi_hotkey_binding_held(_binding)` answers whether every part is currently held. It involves no registration, no edges, and no suppression, and the mod polls it on its own schedule.

### Registering Multiple Keybinds For One Action

Register each binding against the same callback. The recommended config shape is a pair of fields, each holding one binding:

```gml
// config: { "main_keybind": "F6", "alternate_keybind": "GAMEPAD_RIGHT_TRIGGER" }
var _cfg = my_mod_config();
var _main = mmapi_hotkey_binding_from_name(_cfg.main_keybind);
if (_main != undefined) {
    mmapi_hotkey_register_binding(_main, my_mod_open_menu);
}
var _alt = mmapi_hotkey_binding_from_name(_cfg.alternate_keybind);
if (_alt != undefined) {
    mmapi_hotkey_register_binding(_alt, my_mod_open_menu);
}
```

> [!TIP]
> Validate the two fields independently. The main binding should fall back to the mod's default when it is invalid, and an absent alternate simply registers nothing.

## Console

The game's own debug console, opened with Delete or F2 on a `--debug-tools=true` launch, or on any launch once the `console` key is `host`. While the [debug agent](DEBUG.md) is enabled, MMAPI installs an `mmapi` command into it and bridges mod commands in. See [Console](CONSOLE.md) for the launch line, the keys, host mode, every `mmapi` subcommand, the argument descriptors, and a complete example.

| Function | What it does |
| -------- | ------------ |
| `mmapi_console_register(name, fn, opts)` | Publish a function as a console command and as an entry in the agent's function catalog from one descriptor. `opts` is `{ mod_name, description, args }`, the same shape `mmapi_debug_register_fn` takes, and an argument descriptor may add `values` and `help`. A dotted name such as `warp_kit.warp` lands as top-level `warp_kit` with `warp` as its subcommand. A name the game's console owns is refused with a warning. |
| `mmapi_console_available()` | Whether a console exists this session, built by the engine or hosted by MMAPI. |
| `mmapi_console_echo(text)` | Post a line to the console, or to the log of the mod that called it when there is none. |
| `mmapi_console_execute(line)` | Run a line through the console's own parser. |
| `mmapi_console_parse_value(text)` | The literal parser that reads a mod command's untyped argument. It gives `true`, `false`, `undefined` for `null`, a number, a reference struct for `@path`, and text for anything else. |

Register once, inside your latch. Registrations replace an earlier entry of the same name rather than duplicating it, and work while the agent is disabled.

## Combat

Inject a hit through the engine's own damage pipeline, rather than writing to health directly. The synthetic hit runs the full pipeline, so other mods' `combat.damage` filters still see it.

| Function | What it does |
| -------- | ------------ |
| `mmapi_deal_damage(target, amount, opts)` | Deal `amount` damage to a receiver instance, or to an instance that owns one (a monster, or the player). Returns the tarball, or `undefined` when the hit is rejected or the target is invalid. |
| `mmapi_deal_damage_player(amount, opts)` | The same, aimed at the player. Resolves the live `obj_ari` instance and returns `undefined` when there is no player, such as on the title screen. |

`amount` is positive, pre-mitigation damage unless `instant_kill` is set. Player damage goes through the engine's mitigation and one-damage floor, while monster damage is raw. A queued hit normally resolves in the owner's next damage drain, but a `DamageOnAttack` receiver can consume it during `receiver.damage(...)` before the helper returns.

`opts` is optional. Its full surface is:

| Field | Meaning |
| ----- | ------- |
| `critical`, `heavy` | Set the matching popup flags. |
| `instant_kill` | Use the engine's 999-damage critical behavior. It is not guaranteed to kill a target above 999 health. |
| `flags` | Raw `CombatFlag` bits OR'd onto the tarball. |
| `pierce_iframes` | Add `CombatFlag.Acid`, bypassing the drain-time iframe check. Enqueue-time iframes can still reject the hit. |
| `electrocute_kind` | Add the Electric flag and set the engine's electrocute kind. |
| `venomous`, `frozen`, `fire_oil` | Set the matching monster-side status effects. |
| `source` | Instance credited as the tarball parent. Required for `knockback`. |
| `knockback` | `{ force_min, force_max, radius }`, omitted with a warning when `source` is absent. |
| `provenance`, `stats_entry` | Mines-run accounting fields passed to the builder. |
| `show_popup`, `flinch` | Player-only presentation controls. Set either to `false` to suppress it. |
| `target_mask` | Override the tarball target mask. Defaults to the receiver's mask. |
| `gc_frames` | Fallback lifetime for unresolved or dropped tarballs. Defaults to 30 frames. |

> [!NOTE]
> The injected hit flows through `combat.damage` and `combat.damage_resolved` like any engine hit, so a filter can still change or cancel it. The tarball carries `__mmapi_injected` with the injecting mod's name, so a `combat.damage` filter can tell synthetic hits from engine hits. See [combat.damage_injected](hooks/combat.damage_injected.md).

## Localization

Every direct engine-GML `local_get(...)` call routes through MMAPI (a call rewrite installed by the seam layer), which makes that game-text surface filterable. Mod files are added after the rewrite, so call `mmapi_local_get(key)` explicitly when mod code should use the same hook path:

| Surface | What it does |
| ------- | ------------ |
| `mmapi_local_get(key)` | The lookup itself, callable directly. |
| `local.get` (filter hook) | Rewrite any text the engine asks for. |
| `local.missing` (filter hook) | Supply text for keys the tables lack. |

## Runtime Hooks

Some hooks are emitted by the framework itself rather than by an engine seam. They register and behave exactly like any other hook, and the distinction only matters if you go looking for their seam. See [Runtime Hooks](SEAMS.md#runtime-hooks).

## Cross-Mod Coordination

These are the ways mods talk to each other without a cross-mod call API.

### Never Call Another Mod's Functions

Mod GML compiles into the game as **one program**, and a name is looked up when the code runs. A call to a function that does not exist compiles, and throws when it runs. If your mod calls another mod's function and that mod is absent, the call throws every time it is reached. An `if` guard on the bare name does not help, because reading the name throws as well.

Direct cross-mod state access uses **guarded global reads**. Globals are addressed by string through the accessor (`global[$ "name"]`), which resolves at runtime and yields `undefined` when the other mod is absent. Published custom hooks are the other coordination surface (see [Publishing Hooks For Your Mod](#publishing-hooks-for-your-mod)).

### Reading Another Mod's State

Gate every step of the path with `is_struct()`. The other mod may be absent, an older version without the field, or not yet booted:

```gml
function my_mod_read_other_wave() {
    var _other = global[$ "__spawn_tuner"];
    if (!is_struct(_other)) { return undefined; }
    var _state = _other[$ "state"];
    if (!is_struct(_state)) { return undefined; }
    return _state[$ "wave"];
}
```

Read from a handler or your tick, never at top-level boot. Mods boot in unspecified order.

### Leaving a Flag For Another Mod

The receiver owns the flag. It declares the struct, documents the field, and reads it on its own schedule. The writer only checks that the receiver exists and writes the agreed field. Write into a foreign namespace's fields, and never replace another mod's root struct.

```gml
// Writer (a different mod): set the flag only when the receiver is present.
var _arena = global[$ "__arena_mod"];
if (is_struct(_arena)) {
    _arena.disable_spawns = true;
}
```

### Ordering Handlers Across Mods

Use the `before` / `after` registration options. They name mods, not functions, and are safe when the named mod is absent. See [Hooks](HOOKS.md#registration-options-and-dispatch-order).

### Publishing Hooks For Your Mod

Call the dispatchers (`mmapi_emit`, `mmapi_apply_filters`, `mmapi_check_guards`, `mmapi_run_override`) with your own hook names to publish hooks for other mods to handle. See [Hooks](HOOKS.md#publishing-custom-hooks).

## Calling the Engine Directly

Most mod needs are direct engine calls, not hooks. Since mod GML compiles into the game as one program, every engine function, method, and global is directly callable. Hooks are for observing or changing what the engine does on its own. To ask the engine to do something, call it.

> [!IMPORTANT]
> Call the engine from a hook handler or a registered tick, never at top-level boot. Top-level code runs before the first frame, when there is no player, no room, and file IO throws.

A sampler of the common ones:

```gml
// Give the player an item (check the lookup, undefined for unknown names).
var _id = try_string_to_item_id("wild_berry");
if (_id != undefined) { ARI.give_item(_id, 1); }

// Give (or take) gold.
ARI.modify_gold(500);

// Show the toast notification popup. Once per real event, not every frame.
// The argument is a LOCALIZATION KEY, resolved engine-side through local_get
// inside the local_get_dispatch rewrite, so local.get filters apply (pass
// the key, never pre-localized text). Register your own keys via fiddle
// strings + l10n fiddle_renames: see Mod Anatomy's "User-Facing Text".
// Optional second arg suppresses repeats of the same key, in frames.
create_notification("misc_local/known_recipe");
create_notification("mods/my_mod/notifications/something_happened", 60 * 5);
// Prototypes only (untranslatable, bypasses filters):
create_notification(ANCHOR.wrap_for_local("Something happened"));

// Teleport the player to a location, at pixel coordinates in that room. The
// teleport takes a LocationId, so resolve the name first (undefined for an unknown one).
var _location = try_string_to_location_id("town");
if (_location != undefined && instance_exists(obj_ari)) {
    ari_teleport_to_room(_location, 1097, 1323);
}

// Play an engine sound by name (missing names are silent, so check first).
var _name = "SoundEffects/Objects/Explosion";
if (TANGO.name_exists(_name)) { TANGO.play(_name); }

// The player (ari) instance. It does not exist on the title screen, so gate every access.
if (instance_exists(obj_ari)) {
    var _ari = instance_find(obj_ari, 0);
    // read _ari.x, _ari.y, ...
}
```

Direct calls still cooperate with the hook system where the engine path is seamed. Every `TANGO.play` runs the `audio.play_guard` hook, every monster spawn runs the `monster.spawn` filter, and so on.

> [!IMPORTANT]
> Keep in mind that another mod can legitimately veto or reshape what you asked for. Write defensive code.

## Hooks

When you need to change or observe what the engine does *on its own*, register a hook instead. Start at [Hooks](HOOKS.md).
