# Seam: player_footstep

Emits every footstep of the player, right after the footstep kind is resolved.

`player_footstep` is a **template seam** (`op = "emit"`). It feeds [player.footstep](../hooks/player.footstep.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/Player/Footsteps.gml` |
| **Locator** | structural target: `try_play_footstep_at_position`, at after `var footstep_kind = try_find_footstep_at_position(xx, yy, owner);` |
| **Op** | `emit` |
| **Feeds** | [`player.footstep`](../hooks/player.footstep.md) |
| **ctx built** | `{ owner, x: xx, y: yy, running, mount_cycle, landing: matches(owner.fsm.current_state_id(), PlayerState.Jump, PlayerState.MountJump), footstep_kind }` |
| **Marker** | `mmapi_player_footstep` |

## The Edit

The generated emit lands inside `try_play_footstep_at_position()`, immediately after the line that resolves `footstep_kind` and before the early return an `undefined` kind takes. Every footstep of the player passes through this function. The player FSM calls it from `check_footsteps()` for walking and riding, and directly from the Jump and MountJump states at a landing. One site therefore covers them all, and the emit still fires for a landing at a position with no footstep kind. `check_footsteps()` returns before the call at such a position, so walking and riding never carry an `undefined` kind.

The emit sits above the `SETTINGS.get("sound_footsteps")` test, which gates only the `TANGO.play` call further down, so it does not depend on that setting. The ctx struct is built inside the emit's try block. Its `landing` field reads the player FSM's current state id, which is still `PlayerState.Jump` or `PlayerState.MountJump` at the two landing sites because a state change waits for the next tick. With zero handlers the emit dispatches to nobody and the footstep proceeds untouched.

## See Also

- [player.footstep](../hooks/player.footstep.md) - This is the hook this seam dispatches.
- [audio_play_guard](audio_play_guard.md) - This is the guard the footstep's sound passes through after this emit.
- [fsm_transition](fsm_transition.md) - This is the funnel that applies the queued state change after a landing.
