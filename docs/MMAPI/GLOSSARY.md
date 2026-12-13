# Glossary

[← MMAPI](MMAPI.md)

Plain-language definitions of the terms this documentation uses.

| Term | Meaning |
| ---- | ------- |
| **hook** | A named moment the game exposes, like `game.new_day`. A mod registers a handler against it. |
| **handler** | A mod function the framework calls when a hook dispatches. |
| **kind** | A hook's dispatch style, one of event, filter, guard, or override. It fixes what the handler receives and what its return value means. |
| **event** | A kind. The handler reacts to a moment, and the return value is ignored. An individual hook may document context fields handlers can mutate. |
| **filter** | A kind. The handler normally receives a value and returns a replacement, or `undefined` to keep it. A hook declared **in place** instead requires mutation and discards the return. |
| **guard** | A kind. The handler returns the Boolean value `false` to veto an action, and `undefined`, `true`, numeric zero, other values, and errors all allow it. |
| **override** | A kind. The handler returns a value to replace the engine's answer, and the first non-`undefined` result wins. |
| **directive** | The `mmapi_*` function that registers a handler for a kind, one of `mmapi_on`, `mmapi_filter`, `mmapi_guard`, and `mmapi_override`. |
| **ctx** | The context struct a handler receives, carrying the moment's data. Its fields come from the hook's catalog `doc` line. |
| **contention** | For override hooks, whether one mod (**exclusive**) or many (**claim-scoped**) are expected to register. |
| **seam** | A verified edit to one engine script that makes one or more hooks fire. MOMI authors and ships seams, and mod packages never carry them. |
| **seam catalog** | The TOML file, `seams.toml`, that declares every hook and seam. Also called the catalog. |
| **provider** | What makes a hook fire. Most are `seam`-provided, while a `runtime` hook is emitted by MMAPI itself without an engine edit. |
| **anchor** | Exact text that must occur once before a text seam or template context locator can apply. CRLF is normalized to LF for matching. |
| **locator** | The full rule that identifies an edit site, either an exact context/anchor or a structural target. |
| **structural target** | A function name targeted at `head` with no anchor, or at `before` / `after` with one required token anchor. Matching ignores whitespace and comments but still requires one unambiguous function and site. A wrap targets the whole function by name. |
| **template seam** | A seam whose operation and fields let MOMI render the dispatch. The six ops are `emit`, `guard`, `filter`, `filter_call`, `ctx_filter`, and `wrap`. |
| **text seam** | A seam that replaces one exact snippet with another. Used when the generated operations cannot express the engine-specific control flow. |
| **marker** | A unique identity token present in a staged seam or engine fix. It catches collisions and is not an idempotency guard. |
| **depends_on** | Catalog entry ids that must apply first. MOMI uses them to compute a stable topological order. |
| **engine fix** | An exact engine edit with no hook contract and no dispatch. Reserved for framework plumbing or a deliberate hook-less correction. |
| **call rewrite** | A tree-wide redirect of direct calls from one native function name to an MMAPI wrapper, used when no GML body exists to seam. |
| **pristine source** | The untouched game archive used as the only base for seam matching and GML staging. |
| **vanilla** | The game's own unmodded behavior and data, as distinct from the pristine source, which is the unmodified archive. |
| **fiddle content** | The game's own data, the TOML files under `assets/fiddle/` that the engine reads at boot for items, locations, recipes, stores and the rest. A mod's own entries merge into those files at install, so a name a save carries can come from a mod. One record is a "fiddle entry" and its name is a "fiddle key". |
| **intact install** | An install that still carries every fiddle entry a save names, each unchanged since the save was written. It is relative to a save. An unmodded game is intact for its own saves, and so is a modded game loading a save made with the same mods. An install stops being intact for a save when a mod that save relies on is removed or changed. |
| **staged tree** | The in-memory future GML tree after earlier edits have composed but before the archive rebuild is written. |
| **compile gate** | The checker pass over the staged framework and each mod. A shared failure aborts, while an individual mod failure skips that mod. |
| **boot** | A mod's top-level loading phase while the game is still starting. It is memory-only, with no live player or room and no file IO. |
| **tick** | A function registered with `mmapi_register`, run every frame from the first frame on. The first safe moment for file IO. |
| **unpaused frame** | A frame on which `game_paused()` is false, so no cutscene, menu, or window pause is set. |
| **player state step** | One step of the player's state machine, the fishing states included. The engine steps that machine on every frame on which `non_cutscene_pause()` is false. That function is true during a window pause, and during a menu pause that has no cutscene pause with it. The machine therefore keeps stepping under a cutscene pause, on frames that are not unpaused frames, and hooks that fire inside it count these steps. It is not an object's step event, such as `obj_damage_tarball`'s step, and it is not the debug agent's single-frame step. |
| **damage tarball** | The engine's hit object, `obj_damage_tarball`, also called a tarball. The engine creates one for an attack or a hazard, and it queues a hit on each damage receiver it overlaps and targets. |
| **damage receiver** | The engine object, `obj_damage_receiver`, through which the player or a monster takes hits. Also called a receiver. |
| **iframes** | The frames after a hit lands or is blocked during which a damage receiver accepts no new hit. |
| **install namespace** | The script directory a mod's `gml/` tree installs into, derived from the manifest's `author` and `name`. There is no separate manifest id field. See [The Manifest](MANIFEST.md). |

See [Hooks](HOOKS.md), [Seams](SEAMS.md), and [Mod Anatomy](MOD_ANATOMY.md) for the full treatment of each.
