# Engine Fix: save_load_former_tabletop_retention

Furniture on top of a piece that no longer has a tabletop, and the items stored in that furniture, are left on the floor at the piece's position instead of being forgotten.

`save_load_former_tabletop_retention` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is one of the retention fixes, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Data/Grid/__GridGeneral/Grid.gml` |
| **Locator** | text anchor on the `sub_grid_blob` load in the furniture branch of `load_objects` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_former_tabletop_retention` |

## The Edit

The replace appends a test after the engine's load of a saved `sub_grid_blob`, which it re-emits unchanged. The test, with the marker on its line, passes when an inventories array was given, the node was placed, the node has no `child_grid`, and the saved entry carries a `sub_grid_blob`. It then hands the grid, the entry's saved top left cell, and the blob to the framework helper `__mmapi_save_park_tabletop` in `mmapi/mmapi_save_load.gml`. When the helper reports at least one parked stack, a warn names the object and the count.

A piece of furniture with a tabletop has a grid of its own, its `child_grid`, and the furniture placed on top of the piece lives in that grid. The saver writes that grid into the piece's entry as a `sub_grid_blob`, and the furniture branch of `load_objects` reads the blob back only into the `child_grid` of the placed node. A node with no `child_grid` is placed, its blob is never read, and the engine logs no line. A prototype's `child_grid` is fiddle content, so a mod can give a tabletop to furniture it does not own, and the furniture loses that tabletop when the mod is removed.

The helper parks every entry in the blob the way [save_load_unknown_object_retention](save_load_unknown_object_retention.md) parks a skipped entry. That is the entry's inventory, the entry as the item it is placed from, and the same for the furniture on top of it at any depth. The piece itself was placed and gives nothing. Every parked entry sits at the center of the piece's saved top left cell. The piece is still there, and the items restore beneath its top left corner.

On an intact install a saved entry carries a blob only when its prototype has a `child_grid`, so the test never passes. A piece that kept its tabletop loads its blob as before, and an entry that no longer fits on that tabletop is the case [save_load_unplaced_object_retention](save_load_unplaced_object_retention.md) handles.

## See Also

- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto each grid's lost items.
- [save_load_former_storage_retention](save_load_former_storage_retention.md) - The fix for furniture that lost its storage.
- [save_load_unknown_object_retention](save_load_unknown_object_retention.md) - The fix that describes what a skipped entry gives back.
