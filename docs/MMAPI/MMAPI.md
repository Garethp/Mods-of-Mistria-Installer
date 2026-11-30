# MMAPI

MMAPI is a **hook framework** for [Fields of Mistria](https://www.fieldsofmistria.com/) mods written in GML.

Mods talk to the game through **named hooks**, which are moments in game code MMAPI exposes, like `game.new_day` or `items.use_guard`. Alongside the hooks, a small runtime of `mmapi_*` helpers provides utilities for logging, config, per-save data, hotkeys, and more.

> [!NOTE]
> MOMI automatically installs the MMAPI framework, alongside mods written for it, during mod installation.

## Table of Contents

| Page | What It Covers |
| ---- | -------------- |
| [Quick Start](QUICK_START.md) | Build and install a working mod end to end in a few minutes. |
| [Hooks](HOOKS.md) | The named-hook engine. The four hook kinds, registration, ordering, dispatch, and error isolation. |
| [Seams](SEAMS.md) | How hooks come to exist. The seam catalog, contributor authoring reference, application pipeline, and game-update checks. |
| [Catalog](CATALOG.md) | Every hook and seam the catalog declares, each with its own page. |
| [Extension Points](EXTENSIONS.md) | Grow the engine's own enums by registration. How a registration becomes a symbol, how the ledger keeps it stable, and what uninstalling leaves behind. |
| [Mod Anatomy](MOD_ANATOMY.md) | The mod folder, the boot file skeleton, the lifecycle, and the engine quirks every mod must respect. |
| [The Manifest](MANIFEST.md) | The manifest fields a GML mod uses, and how MOMI validates them. |
| [API Reference](API_REFERENCE.md) | The `mmapi_*` helper areas, covering config, logging, per-save data, hotkeys, localization, combat, cross-mod coordination, and calling the engine directly. |
| [Custom Spells](CUSTOM_SPELLS.md) | Add a castable spell with a data entry, a learning call, and the override handlers that give it behavior. |
| [Custom Perks](CUSTOM_PERKS.md) | Add a perk with a data entry, a granting call, effect handlers, and a Dragon Shrine listing. |
| [Custom Status Effects](CUSTOM_STATUS_EFFECTS.md) | Add a status effect from a registration, apply it with a duration, give it a HUD icon, and react when it ends. |
| [Snippets](SNIPPETS.md) | Short pieces of code for everyday needs. Engine calls, world-fact clauses, and hook observers. |
| [Treasure Chests](TREASURE_CHESTS.md) | Add custom treasure chests with unique loot tables in plain fiddle data. |
| [Pet Cosmetics](PET_COSMETICS.md) | Sell pet cosmetic sets from any store's stock in plain fiddle data. |
| [Recipe Ingredients](RECIPE_INGREDIENTS.md) | Write recipe ingredients that accept any mix of items in plain fiddle data. |
| [Renderables](RENDERABLES.md) | Attach a visual to an instance the way the engine does, with no draw code. |
| [Debug](DEBUG.md) | The in-game debug agent. Using and setting watches, breakpoints, pause and step, and debugger-callable functions. |
| [Console](CONSOLE.md) | The game's own debug console. Opening it, running it without the launch flag, the `mmapi` command for the agent's pause and step, reports, and switches, and publishing a mod's own commands. |
| [Debug Bar And Window](DEBUG_WINDOW.md) | The debug agent's two in-game surfaces. The status bar's readout, and the window's tabs for watches, breakpoints, game state, registered functions, and the call stack of a break. |
| [Troubleshooting](TROUBLESHOOTING.md) | Why a mod was skipped, a handler did not fire, or a game update broke it. |
| [Glossary](GLOSSARY.md) | Plain-language definitions of the terms used throughout. |

## The Big Picture

### Hooks

Every hook has exactly one **kind**, and each kind has its own registration **directive**:

| Kind | Directive | The Callback's Contract |
| ---- | --------- | ----------------------- |
| event | `mmapi_on` | Reacts to a named moment. Receives `ctx`, and the return value is ignored. An individual contract may allow context mutation. |
| filter | `mmapi_filter` | Receives `(value, ctx)`. Normally returns a replacement value, or `undefined` to keep the current one. Hooks declared in place require mutation instead. |
| guard | `mmapi_guard` | Receives `ctx`. Only the Boolean value `false` vetoes, and every other value allows. |
| override | `mmapi_override` | Receives `ctx`. Returns a value to replace the engine's whole answer, or `undefined` to defer. The first non-`undefined` result wins. |

Registering with the wrong directive is the classic mistake. The handler never runs, and the only clue is a warning in the log. See [Hooks](HOOKS.md).

### The Lifecycle

A mod's code runs in three phases:

1. Top-level boot runs every installed file while the game is still loading. The order is unspecified, and boot is **memory-only** because file IO throws in-engine there. The only exception is **logging**, which MMAPI explicitly handles by buffering the output until the first in-game frame.
2. On the first frame, the game's step begin drains the `mmapi_register` queue, which is the first moment file IO works.
3. The drain then repeats every frame, so registered functions double as per-frame ticks and must be idempotent. See [Mod Anatomy](MOD_ANATOMY.md).

### Error Isolation

Every callback MMAPI invokes is guarded. A throwing handler logs a rate-limited error attributed to its mod, and the chain continues.

A throwing **filter** keeps the current value, a throwing **guard** counts as allow, and a throwing **event** or **override** handler is skipped. One broken mod does not take down another.

### Logging

> [!NOTE]
> The Fields of Mistria runtime limits where mods can write files. The `%LOCALAPPDATA%/FieldsOfMistria` directory the game uses is the only confirmed write-approved location, so MMAPI scopes every write to the `mod_data` subdirectory it creates there.

Each mod automatically gets its own log file at `%LOCALAPPDATA%/FieldsOfMistria/mod_data/<mod>/logs/<mod>.log` adjacent to the game's save directory, plus colored console output.

Logging is safe at boot. Info and higher lines buffer in memory and land on disk on the first frame. The configured Debug/Trace threshold takes effect only after that first drain unless code sets the level explicitly beforehand.

### No Unregistration

There is no unregistration API. A registered handler stays for the session. To turn behavior off at runtime, gate the handler with a flag in your mod's runtime struct and return early.

## A Note on Design

Prefer the catalog hooks and the `mmapi_*` helpers over reaching into engine internals. The seam catalog is verified against each game build, so the hooks are the surface that survives updates.

That said, most game behavior needs no hook at all. The engine's own scripts are plain GML and can be called directly from any handler. See [Calling the Engine Directly](API_REFERENCE.md#calling-the-engine-directly).
