# Hook: player.jump_attack_landing

Change where the jump attack may land.

`player.jump_attack_landing` is a **filter** hook. Register a callback with `mmapi_filter`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires inside the Jump Attack perk's landing test, once per corner of the player's bounding box. The filtered value is whether that corner's grid node lets the jump attack land. ctx is `{ x, y, node, collideable, water }`. Return a replacement boolean, or `undefined` to keep the current value.

The attack lands only when every corner's final value is `true`.

| | |
| --- | --- |
| **Fires** | Inside the landing test of `PlayerState.Jump`, once per corner of the player's bounding box, on each step while the jump is near or past its peak, the Jump Attack perk is set, and the player has pressed the attack input during the jump with a weapon held and no animal carried. |
| **Value** | Whether the corner's grid node lets the jump attack land. |
| **ctx** | `{ x, y, node, collideable, water }` |
| **Kind contract** | The callback receives the current boolean and returns a replacement, or `undefined` to keep the current value. |

The test runs only while the player has the Jump Attack perk set and a jump attack is pending. Once the player has pressed the attack input during the jump, or shortly before it through the input buffer, while Fire Breath is not running, the jump attack becomes pending on the first airborne step on which no cutscene is running, a weapon is held, and no animal is carried. It stays pending for the rest of the jump. From the step on which the jump's upward speed drops below one pixel per step, shortly before the peak, the test runs on every step until the attack lands or the jump ends.

| Case | What Happens |
| --- | --- |
| A monster or NPC is under the player. | The step's test is refused before any corner is tested, and the hook does not fire on that step. |
| A corner lies outside the grid. | That corner fails before dispatch, and the engine tests no further corners on that step. |
| A corner's final value is `false`. | The engine tests no further corners on that step, so a refused test dispatches only for the corners up to that one. |
| Every corner's final value is `true`. | The attack enters on that step, where the player is along the jump's arc, not at the jump's destination. With a handler that allows water, a jump from the shore lands in the first open water past the shoreline. |
| The attack ends on a water node. | The player exits into `PlayerState.Swim` instead of `PlayerState.Default`. |

### The ctx struct

- `x`, `y` - the corner's room position in pixels.
- `node` - the grid node index under the corner.
- `collideable` - the node's collision flag. The engine refuses a collideable node.
- `water` - `true` when the node's terrain is water. The engine refuses a water node.

### The value

- The value starts `true` for a node that is neither collideable nor water, and `false` otherwise.
- The engine combines the four corners with `&&`, so the first `false` refuses the landing on that step and ends that step's corner tests.

> [!IMPORTANT]
> Hot path. This filter fires up to four times on every step of `PlayerState.Jump`, once for each corner of the player's bounding box, while the jump is near or past its peak, the Jump Attack perk is set, and the player has pressed the attack input during the jump with a weapon held and no animal carried. Make the callback's first check its cheapest early-exit.

## Usage

```gml
// player.jump_attack_landing is a FILTER: you receive (value, ctx) and return
// a replacement, or undefined to keep the game's value.
function splashdown_player_jump_attack_landing(_value, _ctx) {
    // _value is whether this corner's node lets the jump attack land.
    // _ctx is { x, y, node, collideable, water }.
    // HOT PATH: up to four per player state step while the player is in
    // PlayerState.Jump, the jump is near or past its peak, the Jump Attack
    // perk is set, and the player has pressed the attack input during the jump
    // with a weapon held and no animal carried. Make your first check the
    // cheapest one and get out early.
    // Let the attack land on open water. A collideable node stays refused.
    if (_ctx.water && !_ctx.collideable) return true;
    return undefined;
}

// inside your latched register function (see Mod Anatomy):
mmapi_filter("player.jump_attack_landing", splashdown_player_jump_attack_landing);
```

With this handler the attack lands on open water, and the attack's exit enters `PlayerState.Swim` because the node under the player's position is water.

## Interactions

- An attack that ends on a water node exits into `PlayerState.Swim`.
- [fsm.transition](fsm.transition.md) fires for the attack's exit with `from` set to `PlayerState.DownSmash` and `to` set to `PlayerState.Swim` or `PlayerState.Default`, so a handler can tell where the attack landed.
- The attack's ground pound damages monsters only. Fish and fish schools carry no damage receiver, so a jump attack landing on water hits nothing in the water.
- A collideable node a handler allows is the handler's own responsibility. The engine does not test collision during or after the attack, and the player stands at the landing position when it ends.

## Engine Wiring

- Seam [`player_jump_attack_landing`](../seams/player_jump_attack_landing.md) dispatches from `gml/scripts/Player/AriFsm.gml`, filtering each corner's result inside the Jump state's landing test.
- Seam [`player_jump_attack_water_exit`](../seams/player_jump_attack_water_exit.md) edits the same file without dispatching, ending an attack that landed on a water node in `PlayerState.Swim` instead of `PlayerState.Default`.

## See Also

- [fsm.transition](fsm.transition.md) - Redirect or cancel any state transition in the game's shared FSMs.
