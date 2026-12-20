# Hook: player.tool_attachment

Change the tool name a player animation runtime stores, which decides the tool sprites it draws.

`player.tool_attachment` is a **filter** hook. Register a callback with `mmapi_filter`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires inside `PlayerAnimationRuntime.set_attachment(attachment_name)`, right before the runtime stores the name in its `attachment` field. The filtered value is the tool name the caller passed. While a name is stored, the runtime's draw passes it to `tool_get()` for the `Tool` and `ToolEffect` animation slots, so the stored name decides which tool's sprites draw. ctx is the `PlayerAnimationRuntime` struct whose `set_attachment()` was called. Return a replacement name, or `undefined` to keep the current value.

| | |
| --- | --- |
| **Fires** | Inside `PlayerAnimationRuntime.set_attachment()`, right before the name is stored. |
| **Value** | The tool name the caller passed. |
| **ctx** | The `PlayerAnimationRuntime` struct. |
| **Kind contract** | The callback receives the current value and returns a replacement, or `undefined` to keep the current value. |

The table lists each caller of `set_attachment()`, the name it passes, and how often it fires.

| Caller | Name | Fires |
| --- | --- | --- |
| The player's state machine, from the `start()` of `PlayerState.Tool`, `PlayerState.Sword`, `PlayerState.DownSmash`, `PlayerState.Fishing`, `PlayerState.Knockback`, and `PlayerState.Electrocute`. | `item_id_to_string()` of the item in use. | At most once as the state starts. No `step()` makes the call, so it does not fire again while the state runs. |
| A Mist script, through `ari_set_attachment()`. | The name the script gives, which need not be an item's name. | Once per call in the script. |
| A mod that calls `set_attachment()` on a runtime. | The value the mod passes. | Once per call. |

Some paths through a `start()` set no attachment and do not dispatch, such as `PlayerState.Tool` sowing a seed.

A final value that is not a string is discarded, and the value the caller passed is stored. When the caller passed a string, the discard logs a rate-limited warning under the `mmapi` label.

`tool_get()` answers from the sprites that carry a `tool` tag for the name. A name no sprite is tagged for draws no tool, with no error.

`remove_attachment()` clears the field without dispatching. A write to the `attachment` field itself does not pass through the filter.

### The ctx parameter

- ctx - the `PlayerAnimationRuntime` struct that is about to store the name (`self` inside `set_attachment()`). The player's runtime is `obj_ari.par`, and the engine's own calls are all made on it. Every runtime shares the method, so a mod's call on any other runtime dispatches with that runtime as ctx.

## Usage

```gml
// player.tool_attachment is a FILTER: you receive (value, ctx) and return a
// replacement, or undefined to keep the game's value.
function winter_tools_player_tool_attachment(_value, _ctx) {
    // _value is the tool name the caller passed, usually an item's name.
    // _ctx is the PlayerAnimationRuntime struct about to store it.
    if (_value == undefined) return undefined; // test undefined BEFORE anything else
    // Act on the player's runtime only.
    if (!instance_exists(obj_ari) || _ctx != obj_ari.par) return undefined;
    if (CALENDAR.season() != Season.Winter) return undefined;

    // The mod's own sprites carry tool tags for this second name, so the
    // copper axe swings with them in winter. Every other name is kept.
    if (_value == "axe_copper") return "winter_tools_axe_copper";
    return undefined;
}

// inside your latched register function (see Mod Anatomy):
mmapi_filter("player.tool_attachment", winter_tools_player_tool_attachment);
```

The runtime stores the name the handler returned and never the caller's own, so no frame of the tool use draws with the caller's name.

## Interactions

- A tool name gets its sprites from the `tool` tags in sprite meta files. MOMI writes those tags at install from a mod's `data_files/animation/player_tools.json`, which names the sprite for each tool name, animation, attachment, and direction. In that file an attachment is the part of the tool a sprite draws, such as `tool` or `tool_effect`, and not the name this hook filters. A mod that links sprites to more than one tool name chooses among those names here.
- The name is stored until the next `set_attachment()` or `remove_attachment()`. The filter does not fire again in between, so the name a handler returned stays in the field until then.
- A call to `set_attachment()` from inside a handler dispatches the filter again.
- [items.use_guard](items.use_guard.md) fires at the press that uses a tool or a weapon. A veto there keeps `PlayerState.Tool`, `PlayerState.Sword`, and `PlayerState.Fishing` from starting, so this filter does not fire for that press.
- [player.sword_swing_guard](player.sword_swing_guard.md) fires for each swing of a sword combo. This filter fires once for the combo, from the Sword state's `start()`, ahead of the guard for the first swing.

## Engine Wiring

- Seam [`player_tool_attachment`](../seams/player_tool_attachment.md) dispatches from `gml/scripts/PlayerAnimationRuntime/PlayerAnimationRuntime.gml`, inside `set_attachment()`, right above the line that stores the name.

## See Also

- [tool.targets](tool.targets.md) - Change which cells a tool use covers.
- [player.sword_swing_guard](player.sword_swing_guard.md) - Stop any swing of the player's sword combo before it starts.
- [items.use_guard](items.use_guard.md) - Block an item from being used.
