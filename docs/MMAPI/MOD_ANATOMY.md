# Mod Anatomy

[← MMAPI](MMAPI.md)

A mod is a folder with a manifest and a `gml/` folder. This page explains the boot file skeleton every mod carries, the lifecycle its code runs in, and the engine quirks that shaped both.

## The Folder

```text
my_first_mod/
├─ manifest.toml
├─ gml/
│  ├─ MyFirstMod.gml
```

`gml/` may hold any number of `.gml` files, in subfolders if you like, and the installer copies them all. One file is plenty for most mods. Large mods split into domain folders (`gml/core/`, `gml/ui/`, and so on). Everything else in the folder (sprites, item definitions, localization) is MOMI's regular content-mod territory and installs through its own pipelines. The GML layer only handles `gml/`.

### Extension Registrations

A mod may also carry registrations against [extension points](EXTENSIONS.md), one TOML file each, under `momi/extensions/`.

```text
my_first_mod/
├─ momi/
│  ├─ extensions/
│  │  ├─ status_effect/
│  │  │  ├─ exhaustion.toml
```

Registrations are typed data files. They enter the GML layer alongside `gml/` even when the mod ships no GML, and a registration problem skips the whole mod the same way a GML problem does.

## One Name Everywhere

Pick one short snake_case name for your mod and use it for every name the mod owns:

| Name | Form |
| ---- | ---- |
| folder | `my_mod/` |
| declaration | `mmapi_mod_declare("my_mod", ...)` |
| state | `global.__my_mod` |
| functions | `my_mod_*` and `__my_mod_*` |

Top-level functions are global across every installed mod, so the name prefix is the only thing keeping two mods' functions apart. MOMI lints for unnamespaced top-level functions and for writes to reserved or foreign global roots. Fewer names mean fewer mistakes.

MOMI derives the folder your `gml/` files land in inside the game's script tree from the manifest's `author` and `name` fields (see [The Manifest](MANIFEST.md#the-install-namespace)). Your code never references that folder, so it does not need to match your chosen name. Everything your code does reference should.

## The Boot File Skeleton

```gml
// My Mod

#macro MY_MOD_CONFIG_VERSION 1

// 1. The lazy runtime struct. All mod state in one global, created on first use.
function __my_mod_runtime() {
    if (global[$ "__my_mod"] == undefined) {
        global.__my_mod = { registered_hooks: undefined, cfg: undefined };
    }
    return global.__my_mod;
}

// 2. Lazy, versioned config. Call only after boot, when file IO is ready.
function my_mod_config() {
    var _rt = __my_mod_runtime();
    if (_rt.cfg != undefined) return _rt.cfg;
    var _source = mmapi_config_read_valid("my_mod", MY_MOD_CONFIG_VERSION);
    _rt.cfg = {
        enabled: mmapi_config_bool(_source, "enabled", true),
    };
    mmapi_config_write("my_mod", MY_MOD_CONFIG_VERSION, _rt.cfg);
    return _rt.cfg;
}

// 3. The latched register function. Boot can re-run, this registers exactly once.
function my_mod_register_callbacks() {
    var _rt = __my_mod_runtime();
    if (_rt.registered_hooks != undefined) return;
    _rt.registered_hooks = true;

    mmapi_on("game.new_day", my_mod_new_day);
}

// 4. Named handler functions.
function my_mod_new_day(_ctx) {
    var _cfg = my_mod_config(); // lazy: file IO is safe here, not at boot
    if (!_cfg.enabled) return;
    // react to the new day
}

// 5. Boot wiring. The top level runs while the game is loading and is memory-only.
mmapi_mod_declare("my_mod", "1.0.0");
my_mod_register_callbacks();
```

### The Top Level Is Memory-Only

Top-level code runs while the game is still loading, before the first frame, and **file IO throws in-engine there**. So the top level only declares the mod, defines functions, and registers handlers. Config loads lazily, the first time a handler needs it.

Logging is the one exception. Info and higher log calls are safe at boot because the file sink buffers them until the first frame. The configured Debug/Trace threshold is not read until then unless code sets it explicitly first.

### The Lazy Runtime Struct

All mod state lives in one global struct, created on first access through the `global[$ ...]` accessor. One struct keeps your state out of everyone else's way, and makes the whole mod watchable in the [debug agent](DEBUG.md) as `global.__my_mod`.

### The `registered_hooks` Latch

Boot can run more than once, and registration does not fully de-duplicate across runs. The hook engine skips an exact duplicate (same hook, function, kind, and mod) with a warning, but hotkey and modsave registrations land twice and fire twice, and the warning itself is log noise. The latch makes a re-run a harmless no-op.

### Named Handler Functions

Every callback (hook handlers, install functions, hotkey callbacks) is a named top-level function. Top-level functions are hoisted, so a registration can name a function defined lower in the file. This also allows the engine's stacktrace handler to generate precise line numbers for its backtraces.

## The Lifecycle

| Phase | What happens |
| ----- | ------------ |
| Game boot | Every installed file's top level runs, in unspecified order and memory-only. |
| Frame 1, in `step_begin` | The first drain. IO becomes ready, buffered logs flush, and queued functions run. |
| Every frame after | The drain re-runs every queued function, and hooks dispatch as the game plays. |

### Top-Level Boot

Engine boot runs the top level of every installed file, mods and framework alike, in unspecified order. All top-level functions are hoisted and global, so entry points are callable from any mod regardless of load order.

The top level holds `mmapi_mod_declare`, function definitions, hook registrations, and one latched `mmapi_register` call when the mod needs per-frame work or a first-safe-moment callback.

Attribution is captured when a registration runs. In a multi-file mod, keep executable top-level registrations immediately after `mmapi_mod_declare` in one central boot file, and let the other files contain definitions only. Otherwise another file's declaration can become the current mod before your registration executes.

### The First Drain

The installed framework drains the `mmapi_register` queue from the game's step begin, at the top of every frame. The first drain is the boundary between boot and gameplay time. `mmapi_io_is_ready()` flips to true, and every log line buffered during boot flushes to the per-mod log files.

### Every Frame

The queue is never cleared. A function queued with `mmapi_register` runs again **every frame, forever**. That makes it two things at once, the first safe moment for file IO and the per-frame tick. It must be idempotent, so guard one-time work with a state flag:

```gml
function my_mod_tick() {
    var _rt = __my_mod_runtime();
    if (_rt.cfg == undefined) { // run once
        _rt.cfg = my_mod_config();
    }
    // per-frame work goes here
}

// Put this inside my_mod_register_callbacks(), behind the same latch.
mmapi_register(my_mod_tick);
```

The queue registration itself is not de-duplicated. Calling `mmapi_register(my_mod_tick)` twice creates two permanent records and runs the tick twice per frame, so keep it behind the registration latch. For mods that wrap engine instances, the every-frame re-run is deliberate. The engine rebuilds some instances mid-game (the clock on a new day, for example), and the next drain re-wraps them. Guard the wrap with a marker on whatever you wrap, and the re-run costs about nothing once installed.

A throwing queued function logs a rate-limited error, attributed to its mod, and the drain continues to the next one. The framework sets the current mod around each call, so hook registrations made inside the function attribute to the mod that queued it.

## User-Facing Text (Localization)

Any text the player sees, such as notification toasts and injected UI strings, should be a **localization key**, not an English literal in your GML. Keys resolve through the engine's localizer, registered strings are real localizer entries that language packs can translate, and every engine-side lookup runs inside MMAPI's [local.get](hooks/local.get.md) filter chain. The recommended pattern has three parts:

1. **Strings live in a fiddle file**, `fiddle/mods/<mod>/notifications.toml` (any path works, but this is the convention):

   ```toml
   something_happened = "Something happened!"
   ```

2. **The file registers for localization**, so ship `localization/l10n.meta.toml` with a `fiddle_renames` entry per string file. An entry that names a folder, such as `"mods/my_mod" = ["*"]`, registers every file under that folder the same way. In both forms `*` covers the top-level strings of a file, and a string inside a table is not covered by it:

   ```toml
   [asset_properties]
   	[asset_properties.fiddle_renames]
   		"mods/my_mod/notifications" = ["*"]
   ```

   MOMI's TOML merge folds this into the game's `localization/l10n.meta.toml`. Registered text is extracted into engine-minted loc slots and resolved by the real localizer.

3. **GML passes the derived key**, the file path minus `.toml`, plus the entry key:

   ```gml
   create_notification("mods/my_mod/notifications/something_happened");
   ```

Passing the **key**, not pre-localized text, matters beyond translation. Engine call sites like `create_notification` resolve the key inside the [local_get_dispatch](seams/local_get_dispatch.md) rewrite, so [local.get](hooks/local.get.md) filters can rewrite the text at display time (dynamic token substitution). Mod files are excluded from that rewrite, so pre-localizing in your own code via `ANCHOR.wrap_for_local(local_get(key))` compositions bypasses the whole filter surface.

`ANCHOR.wrap_for_local("raw text")` remains the quick form for prototypes and genuinely one-off dynamic strings (vanilla uses it for quest-name toasts), but it is untranslatable and filter-invisible, so keep it out of shipped mods.

One boundary note is that t2 conversation text is a separate system. A line's `local` field is inline source text, so a fiddle loc key placed there displays raw, and `fiddle_renames` does not apply to `t2/` files.

## Engine Behavior

These are the engine behaviors every mod must respect.

### `mod` Is a Reserved Word

`mod` is the modulo operator in this dialect.

```gml
var mod = "my_mod"; // wrong: does not parse
var mod_name = "my_mod"; // right
```

### `is_struct` Is False for Live Instances

If a value can be a game object instance, `is_struct` alone rejects it.

```gml
if (is_struct(owner)) { }                             // wrong: false for a live instance
if (is_struct(owner) || instance_exists(owner)) { }   // right
```

`instance_exists` throws a type error for a value that is neither a struct nor an instance, such as `undefined`, a number, or a text. Test for those first wherever the value can be one.

### A Dot Read of a Missing Field Throws

Reading a field that is not there with a dot throws. The accessor gives `undefined` instead, so test a lazily-created global with it.

```gml
if (global.__my_mod != undefined) { } // wrong: throws while the global is not set
if (global[$ "__my_mod"] != undefined) { } // right
```

### `save_json_file` Throws on Non-Plain Values

A method, a pointer, or a number that is not finite anywhere in the data makes `save_json_file` throw. A throw that nothing catches takes the game down. A live instance does not throw, and is written as a text that does not read back as the instance.

```gml
save_json_file(path, { fn: my_mod_tick }); // wrong: throws
save_json_file(path, { count: 3, name: "ok" }); // right: numbers, strings, bools, arrays, plain structs only
```

### Hot Hooks Need a Cheap First Check

Some hooks dispatch on every frame while a condition holds. Make your handler's first check the cheapest one and exit early. See [Hooks](HOOKS.md#hot-hooks).
