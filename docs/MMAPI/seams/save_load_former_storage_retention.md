# Engine Fix: save_load_former_storage_retention

Items stored in furniture that no longer has a chest or a factory are left on the floor at its position instead of being forgotten.

`save_load_former_storage_retention` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is one of the retention fixes, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Data/Grid/__GridGeneral/Grid.gml` |
| **Locator** | text anchor on the auto feeder inventory assignment in `load_objects` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_former_storage_retention` |

## The Edit

The replace appends a test after the last inventory assignment of the furniture branch, which it re-emits unchanged. The test, with the marker on its line, passes when an inventories array was given, the saved entry carries an `inventory` index, and the node does not hold the inventory that index names. It then hands that inventory to the framework helper `__mmapi_save_park_slots` in `mmapi/mmapi_save_load.gml`, from the first slot. When the helper reports at least one parked stack, a warn names the object and the count.

The furniture branch of `load_objects` takes a saved inventory for a prototype with a `factory`, for a prototype with an `interaction_chest`, and for the auto feeder. Any other furniture is placed, and the field copy further down skips its `inventory` key. The inventory is then held by nothing, the saver writes only the inventories of placed nodes, and the engine logs no line. An `interaction_chest` is fiddle content, so a mod can give storage to furniture it does not own, and the furniture loses that storage when the mod is removed.

The test compares the node's inventory with the saved one by identity. Each of the three takers assigns the saved inventory itself to the node, so the comparison is equal for all of them and the edit names none of them.

Each filled slot becomes one lost item entry at the center of the entry's saved top left cell. The furniture is still there, and the items restore beneath its top left corner. On an intact install every saved inventory index belongs to one of the three takers, so the test never passes.

## See Also

- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto each grid's lost items.
- [save_load_chest_size_tolerance](save_load_chest_size_tolerance.md) - The fix for a chest that kept its storage and lost slots.
- [save_load_former_tabletop_retention](save_load_former_tabletop_retention.md) - The fix for furniture that lost its tabletop.
