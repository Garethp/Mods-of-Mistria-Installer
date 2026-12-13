# Hook: monster.step_begin

React to every monster, every unpaused frame, right after its aggro update.

`monster.step_begin` is an **event** hook. Register a callback with `mmapi_on`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires in `par_monster`'s begin step, right after the aggro update. ctx is the monster instance.

The emit sits immediately after `self.aggro = self.patience.aggro();`, so `ctx.aggro` is already current for the frame when your handler runs.

| | |
| --- | --- |
| **Fires** | Every unpaused frame, in `par_monster`'s begin step, right after `self.aggro` is refreshed from the patience meter. |
| **ctx** | The monster instance. |
| **Kind contract** | The callback observes the moment. Its return value is ignored. |

### The ctx parameter

- The monster instance (a `par_monster` child). Its `aggro` field was refreshed on the line before the emit, so it reflects this frame's state.

> [!IMPORTANT]
> Hot path. This event fires once per unpaused frame for every monster. Make the callback's first check its cheapest early-exit.

## Usage

```gml
// monster.step_begin is an EVENT: the return value is ignored.
// You cannot change or stop it here; the return value is ignored.
function hive_mind_monster_step_begin(_ctx) {
    // _ctx is the monster instance (a par_monster child).
    //   .aggro - just refreshed from the patience meter; current this frame.
    //   .x / .y - world position.
    // HOT PATH: once per monster per unpaused frame. Make your first check the
    // cheapest one and get out early.
    if (!_ctx.aggro) return;
    // your per-aggro-monster logic here
}

// inside your latched register function (see Mod Anatomy):
mmapi_on("monster.step_begin", hive_mind_monster_step_begin);
```

## Engine Wiring

- Seam [`monster_step_begin`](../seams/monster_step_begin.md) dispatches from `gml/objects/Combat/par_monster.gml`, in the begin step immediately after `self.aggro = self.patience.aggro();`.

## See Also

- [monster.step_end](monster.step_end.md) - This hook is the counterpart later in the same frame, after the engine has settled the monster's frame state, for renderables a mod attaches.
- [fsm.transition](fsm.transition.md) - This hook fires once per executed state transition, so you can redirect or cancel state changes.
- [monster.spawn](monster.spawn.md) - Move, replace, or cancel the spawn before the stepping starts.
- [monster.death](monster.death.md) - This event fires the moment it all stops.
