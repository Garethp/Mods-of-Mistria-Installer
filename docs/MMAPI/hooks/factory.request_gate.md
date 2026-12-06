# Hook: factory.request_gate

Change which requests are eligible when a factory rolls its request.

`factory.request_gate` is a **filter** hook. Register a callback with `mmapi_filter`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires in `new_day_grid()`, inside a factory's request roll, once for each entry of the factory's `request_data`. The roll runs for a factory that is full and has no pending request, once its `day_count` has reached `days_to_produce`. The filtered value is the vanilla eligibility boolean, `requirements_pass(request.requirements)`. ctx is `{ node, item_id, production_tier }`. Return a replacement boolean, or `undefined` to keep the current value.

The engine then picks evenly among the eligible entries with its own roll, so a handler changes the pool and the engine still makes the pick. The roll draws from the random stream that `new_day_grid()` seeds with `Game.unique_identifier + get_days(CALENDAR.time)`, where `get_days()` gives the day within the season, and it comes after the seeded work `new_day_grid()` does ahead of the factories. The pick calls `irandom_range()` once for each eligible entry, so a handler that changes how many entries are eligible moves the seeded rolls that follow it in the same `new_day_grid()` call. A handler that draws random numbers itself does the same. A factory that already has a request is skipped, so a pending request is not revisited.

| | |
| --- | --- |
| **Fires** | In `new_day_grid()`, once per entry of a factory's `request_data`, when that factory's roll is due. |
| **Value** | The vanilla eligibility boolean, `requirements_pass(request.requirements)`. |
| **ctx** | `{ node, item_id, production_tier }` |
| **Kind contract** | The callback receives the current boolean and returns a replacement, or `undefined` to keep the current value. |

### The ctx struct

- `node` - the factory's grid node, the same struct `FACTORIES` holds. `node.object_id` tells an apiary (`ObjectId.Apiary`) from a terrarium (`ObjectId.Terrarium`), `node.inventory` holds the bees or bugs, and `node.prototype.factory.request_data` is the array of entries the roll walks. While the hook runs, `node.production_request` is `undefined` and `node.production_tier` still holds the tier of the previous request or `undefined`, so the tier is read from ctx.
- `item_id` - the item the entry would request.
- `production_tier` - the `FactoryTier` the engine stores on the factory right after the roll. It is the rarity all of the bees or bugs inside share, or `FactoryTier.Mixed` when they differ, as `factory_rewards_index()` reads it.

> [!NOTE]
> When no entry is eligible, the factory gets no request. The engine still stores `production_tier` and resets `day_count`, so the factory rolls again after another `days_to_produce` days. A factory is in the same state right after the player hands over a requested item.

> [!IMPORTANT]
> `FactoryTier.Mixed` has a value of `0`, which is below `FactoryTier.Common`. A numeric test such as `rank <= production_tier` therefore fails for every rank of common or higher when the bees or bugs are mixed. A handler built on that test leaves a mixed factory with no eligible entry.

## Usage

```gml
// factory.request_gate is a FILTER: you receive (value, ctx) and return a
// replacement, or undefined to keep the game's value.
function picky_hives_factory_request_gate(_value, _ctx) {
    // _value is the vanilla eligibility: requirements_pass(request.requirements).
    // _ctx is { node, item_id, production_tier }.
    //   .node - the factory's grid node.
    //   .item_id - the item this entry would request.
    //   .production_tier - the FactoryTier the engine stores right after the roll.
    // e.g. only a factory at the legendary tier may ask for middlemist:
    // if (_ctx.item_id == try_string_to_item_id("middlemist")) {
    //     return _value && _ctx.production_tier == FactoryTier.Legendary;
    // }
    return undefined; // undefined = keep the game's value
}

// inside your latched register function (see Mod Anatomy):
mmapi_filter("factory.request_gate", picky_hives_factory_request_gate);
```

## Interactions

- The engine stores `production_request` and `production_tier` on the node right after the roll, and [game.new_day](game.new_day.md) fires once `new_day_grid()` returns. A `game.new_day` handler sees the roll's result and can still rewrite it, and the end-of-day autosave captures it.
- When the new day starts a season, the engine clears the pending request of factories on the farm and makes their roll due. The hook then fires for each full factory there.
- [factory.product_drops](factory.product_drops.md) fires later, when the player hands over the requested item. Its ctx carries the `production_tier` the engine stored after this roll.
- `new_day_grid()` runs from every `new_day()` caller, the engine's own debug and test-suite callers included, so the hook also fires when those callers skip days.

## Engine Wiring

- Seam [`factory_request_gate`](../seams/factory_request_gate.md) dispatches from `gml/scripts/GameplaySystems/Cycle/NewDay.gml`, hoisting the roll's eligibility test into a filtered local inside the request loop of `new_day_grid()`.

## See Also

- [factory.product_drops](factory.product_drops.md) - Change what the factory hands over once the requested item arrives.
- [animal.production_gate](animal.production_gate.md) - The ranching counterpart. It filters which animals are eligible to produce each day.
- [game.new_day](game.new_day.md) - React after the roll, or rewrite its result.
