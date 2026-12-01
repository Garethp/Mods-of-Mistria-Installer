# Engine Fix: save_load_unplaced_object_retention

Furniture that can no longer be placed, the items stored in it, and furniture on top of it are left on the floor at its position instead of being forgotten.

`save_load_unplaced_object_retention` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is one of the retention fixes, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Data/Grid/__GridGeneral/Grid.gml` |
| **Locator** | text anchor on the failed to make error, the brace that closes its branch, and the `continue` below it in `load_objects` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_unplaced_object_retention` |

## The Edit

The replace inserts one call ahead of the `continue` that skips an entry whose node could not be made, and re-emits the engine's lines around it unchanged. The call, with the marker on its line, hands the grid, the saved entry, and the inventories array to the framework helper `__mmapi_save_park_entry` in `mmapi/mmapi_save_load.gml`. When the helper reports at least one parked stack, a warn names the object and the count.

`load_objects` writes each saved entry back through `write_node`, which runs the engine's own placement test. The test refuses a position that is occupied or no longer valid, and the entry is then skipped with a failed to make line. A prototype's `size` is fiddle content, so a mod can change the footprint an object was saved with, and a wider footprint can overlap the object beside it.

A skipped entry leaves its inventory held by nothing, as an unknown object name does, and the saver writes only the inventories of placed nodes. The helper parks the entry's own inventory and everything inside its `sub_grid_blob`, exactly as [save_load_unknown_object_retention](save_load_unknown_object_retention.md) describes. The object's own name resolves here, so a piece of furniture that failed to place is itself parked as the item it is placed from. An entry that carries a `blueprint_id` is part of a construction site and gives no item, as the engine gives none when a blueprint is removed. Every entry sits at the center of the skipped entry's saved top left cell.

The insertion sits after the branch that reports the failure, so it runs for both of that branch's arms. An entry that is not furniture and carries no inventory parks nothing and logs nothing. The helper also parks nothing for a caller that passes no inventories array, which is how the farm expansion writes its objects. A new game writes the starting farm through `load_objects` with an inventories array, so an entry that fails to place there is parked too, and the warn is logged. Nothing lands it, because the companion runs only in `load_game`, and it is forgotten as the engine forgets it.

On an intact install the engine is expected to place every saved entry, so the call does not run. An entry the engine fails to place there is left on the floor the same way.

## See Also

- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto each grid's lost items.
- [save_load_unknown_object_retention](save_load_unknown_object_retention.md) - The same rescue for an object whose name does not resolve.
