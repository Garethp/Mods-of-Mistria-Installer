# Hook: items.use_guard

Block an item from being used.

`items.use_guard` is a **guard** hook. Register a callback with `mmapi_guard`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires at the top of `use_item()`, after the item is coerced to a `LiveItem` and before any use logic. ctx is the `LiveItem` being used. Return `false` to veto the use (`use_item` returns `false`). Every other return allows.

`PlayerState.Default` calls `use_item()` when the player presses the held item's use input, as long as Fire Breath is not running and no animal is carried. With a tool, weapon, seed, sapling, or bait in hand, it also makes that call while `InputId.UseToolRepeated` is held. That input has no default binding on any platform, so with the default controls each call needs its own press.

A tool, weapon, seed, or sapling use moves the player out of `PlayerState.Default` whether or not the player has the stamina for it, and so does a bait use that takes effect. The next call waits until the player is back in that state.

A bait use that fails leaves the player in `PlayerState.Default`. It fails when the selected cell does not suit that bait, or when bait that attracts bugs finds no bug to summon there.

A veto also leaves the player in `PlayerState.Default`, and so does an [fsm.transition](fsm.transition.md) handler that cancels the player's transition out of it. While `InputId.UseToolRepeated` is held with a tool, weapon, seed, sapling, or bait in hand, a veto or a cancel of that transition makes this guard fire again on every step.

| | |
| --- | --- |
| **Fires** | At the top of `use_item()`, after the `LiveItem` coercion and before any use logic. |
| **ctx** | The `LiveItem` being used. |
| **Kind contract** | Only the Boolean value `false` vetoes. Every other return allows. Guards fail open: a callback that throws counts as allow. |

### The ctx parameter

- ctx - the `LiveItem` being used. Already coerced: the guard sits immediately after `if !is_struct(item) { item = new LiveItem(item); }`, so raw item ids the caller passed have been wrapped and ctx is always a `LiveItem`.

> [!IMPORTANT]
> Hot path. This guard fires once on every step of `PlayerState.Default` while the player holds a key or button bound to `InputId.UseToolRepeated` and has bait in hand whose use fails. Make the callback's first check its cheapest early-exit.

## Usage

```gml
// items.use_guard is a GUARD: return Boolean false to block it;
// every other return allows. Guards fail OPEN - if your handler crashes, the action happens.
function sealed_relics_items_use_guard(_ctx) {
    // _ctx is the LiveItem being used (always a LiveItem - raw ids are
    // coerced before the guard runs).
    // HOT PATH: once per player state step while the player is in
    // PlayerState.Default, holds a key or button bound to
    // InputId.UseToolRepeated, and has bait in hand whose use fails. Make your
    // first check the cheapest one and get out early.
    if (!__sealed_relics_runtime().enabled) return undefined;
    // if (<your condition>) {
    //     return false; // veto - the engine then runs: return false;
    // }
    return undefined; // allow everything else
}

// inside your latched register function (see Mod Anatomy):
mmapi_guard("items.use_guard", sealed_relics_items_use_guard);
```

## Engine Wiring

- Seam [`items_use_guard`](../seams/items_use_guard.md) dispatches from `gml/scripts/GameplaySystems/Items/use_item.gml`, anchored immediately after the `LiveItem` coercion at the head of `use_item()`. On veto the engine runs `return false;`.

## See Also

- [items.consumed](items.consumed.md) - Know every item the player eats.
- [furniture.place_guard](furniture.place_guard.md) - Veto a furniture placement before it is written.
- [items.give](items.give.md) - Rewrite any item the player is about to receive.
