# Engine Fix: save_load_lost_items_relocate

Lost items of a dropped building interior are left on the floor at its building's position, and lost items left in an unknown location are moved to Town beside the Lost and Found box, instead of being forgotten.

`save_load_lost_items_relocate` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Cycle/LoadGame.gml` |
| **Locator** | text anchor on the dynamic lost items loop |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_lost_items_relocate` |

## The Edit

The replace inserts a relocation pass ahead of the engine's loop over `dynamic_lost_items`, which it re-emits unchanged. The pass looks for two kinds of list the load never reads, with the marker on its first line. A key of the saved lost items table that is not `dynamic_lost_items` and does not resolve through `try_string_to_location_id` is one, and a `dynamic_lost_items` entry whose slot in `DYNAMIC_GRIDS` is `undefined` is the other. Each is named in a warn. A list of the second kind whose interior file carries the location and cell of the building that owned it, as [save_load_dyn_grid_tolerance](save_load_dyn_grid_tolerance.md) records them, is deserialized with the engine's own `deserialize_lost_items`, and every entry is pushed onto that location grid's `lost_items` at the center of the building's top left cell. Every other such list is gathered, deserialized the same way, and pushed onto the Town grid's `lost_items` with each position rewritten to a four wide spread one tile apart, at the centers of the cells from cell 121, 262.

Lost items are floor items the save keeps per location. The load reads only the lists of locations it knows, so a list under a room a removed mod added is never read and the next save forgets it. The same happens to the list of a building interior the [dyn grid fix](save_load_dyn_grid_tolerance.md) dropped. Those items can be quest rewards that spawned on the floor because the inventory was full, and a quest without a failsafe can stall on their loss.

The fix follows the engine's own behavior for stranded floor items, which is a lost items list on a vanilla grid. The MagicKey softlock repair a few lines above pushes into the home's list, and a demolished building's list is restored at the building's plot. A dropped interior follows the demolition, so its items land where its building was, beside what [save_load_dropped_interior_retention](save_load_dropped_interior_retention.md) recovers from the interior itself. A list under an unknown location has no such place, and neither does the list of an interior no building owns. Town is the target for those because the Lost and Found box lives there. Its collision region covers cells 119 to 122 by 258 to 259, so the items land just below it. The items restore as floor items when Ari next enters the room they landed in, and the Monday sweep already collects Town's lost items into the box once it is unlocked. Both placements are deterministic, so the load consumes no random numbers.

The dynamic test needs no signal from the dyn grid fix. The saver writes a `dynamic_lost_items` entry only for an interior it saved, so a list beside an empty slot can only come from an interior dropped on this load. That entry is an empty list when nothing was on the interior's floor, and the pass skips an empty list without a warn. Nothing is written to the save, and on an intact install every key resolves and every list sits beside a loaded interior, so the pass gathers nothing and the engine's loop runs as before.

## See Also

- [save_load_dyn_grid_tolerance](save_load_dyn_grid_tolerance.md) - The fix whose dropped interiors this one recovers the floor items of.
- [save_load_dropped_interior_retention](save_load_dropped_interior_retention.md) - The fix that lands the same interiors' stored items and furniture at the same position.
- [save_load_props_tolerance](save_load_props_tolerance.md) - Another location keyed table the family makes tolerant.
