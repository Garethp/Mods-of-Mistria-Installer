# Engine Fix: save_load_chest_size_tolerance

Items in the extra slots of a chest saved larger than its prototype are left on the floor at its position instead of aborting the load.

`save_load_chest_size_tolerance` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is one of the retention fixes, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Data/Grid/__GridGeneral/Grid.gml` |
| **Locator** | text anchor on the chest inventory size assert and the resize below it in `load_objects` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_chest_size_tolerance` |

## The Edit

The replace puts a guard ahead of the engine's assert and resize, and re-emits both unchanged. The guard, with the marker on its line, runs when the saved inventory has more slots than the prototype's `inventory_size`. It hands the inventory to the framework helper `__mmapi_save_park_slots` in `mmapi/mmapi_save_load.gml`, starting at the first slot past that size, and then resizes the inventory to the prototype's size. When the helper reports at least one parked stack, a warn names the object, the size, and the count.

The chest branch of `load_objects` asserts that the saved inventory is no larger than the prototype's `inventory_size`, then resizes to it. A failing assert throws. `Game` runs `load_game` inside a `try` and answers a throw with the invalid save popup and the title screen, and nothing is logged about the cause. An `inventory_size` is fiddle content, so a mod can enlarge a chest, and a save written with the larger chest stops loading when the mod is removed.

The guard resizes first, so the engine's assert passes and its resize changes nothing. Slots past the prototype's size that hold nothing are dropped without a line, which is what the engine's own resize does to them. Each filled one becomes a lost item entry at the center of the entry's saved top left cell, and the chest keeps every slot that fits.

On an intact install no saved inventory is larger than its prototype, so the guard never runs. A saved inventory smaller than its prototype is the engine's own case, and the resize grows it as before.

## See Also

- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto each grid's lost items.
- [save_load_former_storage_retention](save_load_former_storage_retention.md) - The fix for furniture that lost its storage altogether.
