# Seam: player_tool_attachment

Filters the tool name a player animation runtime stores, right before `set_attachment()` stores it.

`player_tool_attachment` is a **text seam** (`anchor` + `replace`). It feeds [player.tool_attachment](../hooks/player.tool_attachment.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/PlayerAnimationRuntime/PlayerAnimationRuntime.gml` |
| **Locator** | text anchor on the line that stores the name inside `PlayerAnimationRuntime.set_attachment(attachment_name)`, through the brace that closes the method |
| **Op** | text (`anchor` + `replace`) |
| **Feeds** | [`player.tool_attachment`](../hooks/player.tool_attachment.md) |
| **Value filtered** | `attachment_name` - the tool name the caller passed |
| **ctx built** | `self` (the `PlayerAnimationRuntime` struct) |
| **Marker** | `mmapi_player_run_tool_attachment_filters` |

## The Edit

Pristine `set_attachment(attachment_name)` is one statement, which writes the argument to the runtime's `attachment` field. While a name is stored, the runtime's draw passes that field to `tool_get()` for the `Tool` and `ToolEffect` animation slots on every frame it draws.

The replacement adds lines above the store and leaves the store itself as it is. It copies the argument into `__mmapi_tool_attachment` and filters that local through `mmapi_apply_filters("player.tool_attachment", ...)` with `self` as ctx. The dispatch line carries the marker as a trailing comment. A final value that is a string is written back to `attachment_name`, so the pristine line stores the filtered name.

The dispatch fails open twice over. The filter call sits under its own try/catch. A final value that is not a string is not written back, so the pristine line stores the caller's argument, and when that argument is a string the site logs a rate-limited warning under the `mmapi` label. The draw passes the stored value to `tool_get()` with no check of its own, so the type check is what keeps a handler's value that is not a string away from that call.

The seam sits inside the method, so every caller passes through it. That covers the `start()` calls of the player's state machine, the Mist function behind `ari_set_attachment()`, and a mod's own calls on any runtime. `remove_attachment()` is untouched.

The anchor is the store line and the brace that closes the method, so the dispatch stays directly above the store.

With zero handlers the filter returns the argument unchanged. A string is written back as the same string, any other value is left alone with no warning, and the method stores what the caller passed, as pristine does.

## See Also

- [player.tool_attachment](../hooks/player.tool_attachment.md) - This is the hook this seam dispatches.
- [player_sword_swing_guard](player_sword_swing_guard.md) - Puts a veto check at the top of the Sword state's next_swing(), before each swing of a combo starts.
- [tool_targets](tool_targets.md) - Filters the cells a tool use covers where the Tool state resolves them each step.
