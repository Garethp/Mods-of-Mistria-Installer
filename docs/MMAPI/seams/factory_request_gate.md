# Seam: factory_request_gate

Filters each request entry's eligibility inside a factory's request roll.

`factory_request_gate` is a **text seam** (`anchor` + `replace`). It feeds [factory.request_gate](../hooks/factory.request_gate.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Cycle/NewDay.gml` |
| **Locator** | text anchor on the eligibility test inside the request loop of `new_day_grid()`, through the pick and the three writes after the loop |
| **Op** | text (`anchor` + `replace`) |
| **Feeds** | [`factory.request_gate`](../hooks/factory.request_gate.md) |
| **Value filtered** | the boolean `requirements_pass(request.requirements)` |
| **ctx built** | `{ node: factory, item_id: request.item_id, production_tier: factory_rewards_index(factory.inventory) }` |
| **Marker** | `mmapi_factory_run_request_gate_filters` |

## The Edit

Pristine `new_day_grid()` walks the factory's `request_data` and tests each entry with `requirements_pass(request.requirements)` inline. For each passing entry it raises a running count and replaces its choice with that entry with a chance of one over that count, which leaves every passing entry equally likely. The replacement evaluates the pristine test once into `__mmapi_factory_request_gate`, filters that boolean through `mmapi_apply_filters("factory.request_gate", ...)`, then uses the final value as the original `if` condition. A site-level catch leaves the captured result unchanged if ctx construction, dispatch, or assignment fails.

The ctx reads `production_tier` with `factory_rewards_index(factory.inventory)`, because the engine only assigns `factory.production_tier` after the loop. It is the same read the engine makes there, on a factory the enclosing test already requires to be full. The read sits inside the site-level catch, so a throw from it skips the dispatch for that entry and leaves the engine's own read after the loop to behave as vanilla.

The anchor runs from the eligibility test through the rest of the loop and the three writes after it, which set `production_request`, `production_tier`, and `day_count`. The hook's contract states the even pick, the tier the engine stores, and the `day_count` reset, so a game update that changes any of those lines fails the seam.

With zero handlers the filter returns the captured condition unchanged, so the seam is behaviorally identical to pristine. The dispatch runs once per entry for each factory whose roll is due, and also when the engine's own debug and test-suite callers of `new_day()` skip days.

## See Also

- [factory.request_gate](../hooks/factory.request_gate.md) - This is the hook this seam dispatches.
- [animal_production_gate](animal_production_gate.md) - The ranching counterpart, a filtered gate ahead of the daily production step.
- [new_day_complete](new_day_complete.md) - The emit in the same file, after `new_day_grid()` returns.
- [factory_product_drops](factory_product_drops.md) - Filters the products once the requested item is handed over.
