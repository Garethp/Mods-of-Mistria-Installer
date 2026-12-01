# Engine Fix: save_load_retention_spill

Moves the items parked by the retention fixes onto each grid's lost items once the saved lists are in place.

`save_load_retention_spill` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is the companion of every fix that parks an inventory, which are [save_load_unknown_object_retention](save_load_unknown_object_retention.md), [save_load_unplaced_object_retention](save_load_unplaced_object_retention.md), [save_load_former_storage_retention](save_load_former_storage_retention.md), [save_load_former_tabletop_retention](save_load_former_tabletop_retention.md), [save_load_chest_size_tolerance](save_load_chest_size_tolerance.md), [save_load_dropped_interior_retention](save_load_dropped_interior_retention.md), and the skip in [save_load_blueprint_node_tolerance](save_load_blueprint_node_tolerance.md). See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Cycle/LoadGame.gml` |
| **Locator** | text anchor on the trace that closes the grid load in `load_game` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_retention_spill` |

## The Edit

The replace inserts one call ahead of the trace that reports the grid load time, and re-emits the trace unchanged. The call, with the marker on its line, runs the framework helper `__mmapi_save_spill_parked_stacks` in `mmapi/mmapi_save_load.gml`. The helper walks every location grid and every dynamic grid, pushes each parked entry onto that grid's `lost_items`, and clears the parked field.

Most of the fixes that park run inside `Grid.load`, while a grid's objects are being written. `load_game` assigns a grid's `lost_items` from the save further down, after every grid has loaded, and that assignment replaces the list. An entry pushed during the grid load would be lost for any grid the save holds a list for, which is every building interior. They therefore park their entries on the grid in a field of their own, and this edit lands them after the saved lists are in place.

The parked field lives on the `Grid`, which is saved through a fixed list of fields, so it never reaches a save. The entries themselves are ordinary lost items. They restore as floor items when Ari next enters the room, and the engine saves them as it saves any other lost item.

On an intact install nothing is parked, so the helper finds no field on any grid and pushes nothing.

## See Also

- [save_load_unknown_object_retention](save_load_unknown_object_retention.md) - Parks the inventories of an object whose name does not resolve.
- [save_load_unplaced_object_retention](save_load_unplaced_object_retention.md) - Parks the inventories of an object that fails to place.
- [save_load_former_storage_retention](save_load_former_storage_retention.md) - Parks the inventory of furniture that no longer stores items.
- [save_load_former_tabletop_retention](save_load_former_tabletop_retention.md) - Parks what was on top of furniture that no longer has a tabletop.
- [save_load_chest_size_tolerance](save_load_chest_size_tolerance.md) - Parks the slots a chest no longer has.
- [save_load_blueprint_node_tolerance](save_load_blueprint_node_tolerance.md) - Parks the materials of a construction node it skips.
- [save_load_dropped_interior_retention](save_load_dropped_interior_retention.md) - Parks what a dropped building interior carried, where its building was.
