# Engine Fix: save_load_dropped_interior_retention

Items stored in a dropped building interior, and its furniture, are left on the floor at its building's position instead of being forgotten.

`save_load_dropped_interior_retention` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It recovers what [save_load_dyn_grid_tolerance](save_load_dyn_grid_tolerance.md) leaves behind when it drops an interior, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Cycle/LoadGame.gml` |
| **Locator** | text anchor on the assignment of `GRID` after the location grid loop in `load_game` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_dropped_interior_retention` |

## The Edit

The replace re-emits the assignment unchanged and adds a loop over the saved interior slots below it, with the marker on the loop's first line. For each slot it hands the interior's saved file and the slot's entry in `DYNAMIC_GRIDS` to the framework helper `__mmapi_save_park_dropped_interior` in `mmapi/mmapi_save_load.gml`. When the helper reports at least one parked stack, a warn names the slot, the count, and where the items went.

An interior in an unknown location is dropped whole by the dyn grid fix, and its file is never loaded. The chests and furniture placed in it are never built, and the next save, written into a fresh vault, no longer carries the file. Location prototypes are fiddle content, so mods can mint location names.

The helper acts on a slot whose file the save holds while `DYNAMIC_GRIDS` holds no grid for it. A demolished building leaves no file, so that state can only come from an interior dropped on this load, and the test needs no signal from the dyn grid fix. For every object in the file the helper parks what [save_load_unknown_object_retention](save_load_unknown_object_retention.md) parks for a skipped entry, which is the object's inventory, the object as the item it is placed from when it is furniture, and the same for the furniture on top of it.

The engine's own answer when an interior goes away is the demolition in `obj_farm_plate`, which drops what the interior held at the building's plot. What it drops depends on the kind of building. For a stable it drops what the chests and the auto feeder hold, and returns the auto feeder and the ocarina statue with its essence. For a greenhouse or a mini museum it returns every piece of furniture as its item through `poof_furniture_to_items`. A dropped interior's kind went with its room, so the helper applies the furniture rule to every dropped interior. The dyn grid fix records the location and top left cell of the building that owned the interior on the interior's file, and the entries are parked at the center of that cell, in that building's room. They restore as floor items when Ari next enters the room. The interior's own floor items land at the same cell, through [save_load_lost_items_relocate](save_load_lost_items_relocate.md).

An interior that no building in any location file owns has no such cell. What it carried is parked on the Town grid instead, in the row of four cells that starts at cell 121, 262, just below the Lost and Found box. That is the row [save_load_lost_items_relocate](save_load_lost_items_relocate.md) starts from. An object takes the cell its place in the file selects, so the load consumes no random numbers. The warn says which of the two places the items went.

The edit sits after the location grid loop because the helper parks on a location grid, and ahead of the companion fix, which moves the parked entries onto that grid's `lost_items` once the saved lists are in place. On an intact install every interior with a file has a grid, so the helper parks nothing.

## See Also

- [save_load_dyn_grid_tolerance](save_load_dyn_grid_tolerance.md) - The fix whose dropped interiors this one recovers the contents of, and which records where their buildings were.
- [save_load_lost_items_relocate](save_load_lost_items_relocate.md) - The fix that lands the same interiors' floor items at the same position.
- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto the grid's lost items.
