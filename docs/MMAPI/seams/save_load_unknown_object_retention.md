# Engine Fix: save_load_unknown_object_retention

Items stored in an unknown object, and furniture on top of it, are left on the floor at its position instead of being forgotten.

`save_load_unknown_object_retention` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It is one of the retention fixes, and [save_load_retention_spill](save_load_retention_spill.md) is the companion that lands what it parks. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/Data/Grid/__GridGeneral/Grid.gml` |
| **Locator** | text anchor on the unknown object name error and its `continue` in `load_objects` |
| **Feeds** | (no hook) |
| **Depends on** | [`save_load_blueprint_node_tolerance`](save_load_blueprint_node_tolerance.md) |
| **Marker** | `mmapi_save_unknown_object_retention` |

## The Edit

The replace inserts one call between the engine's error line and its `continue`, and re-emits both unchanged. The call, with the marker on its line, hands the grid, the saved entry, and the inventories array to the framework helper `__mmapi_save_park_entry` in `mmapi/mmapi_save_load.gml`. When the helper reports at least one parked stack, a warn names the object and the count.

`Grid.load` turns every saved inventory into a live `Inventory` before `load_objects` runs, and `load_objects` hands each one to the node whose saved entry names it. An entry whose object name does not resolve is skipped, so its inventory is held by nothing. The saver writes only the inventories of placed nodes, so the next save forgets what the inventory held. Object prototypes are fiddle content, so mods can mint object names.

The helper parks the entry's own inventory and everything inside its `sub_grid_blob`, at any depth. The blob holds the furniture on top of the object, and it is loaded only through the node, so a skipped table takes the chest on top of it along. Each filled slot becomes one lost item entry, which is what the engine's `erase_object_node` produces for a storage node that goes away while Ari is elsewhere. Each piece of furniture in the blob becomes the item it is placed from, which is what the engine's `poof_furniture_to_items` produces for furniture that loses the floor under it. The item keeps the piece's infusion, and its date photo when the prototype is a date photo. A piece whose own name does not resolve gives no item, and neither does a piece that no item places. A piece of a pair of house stairs gives none either, because the engine returns one item for the pair when the half that still stands is picked up. An essence machine also gives back the stones for the essence it held, as `poof_furniture_to_items` does, with one entry for each kind of stone. The unknown object itself gives nothing. A saved entry carries its top left cell and no footprint, so the entries sit at the center of that cell. A cell outside the room would leave them out of reach, so their position is moved to 16 pixels inside the room's edge, which is what the engine's `mist_give_items_after_scene` does with a drop position that is off the grid. An entry skipped inside the grid of a piece of furniture is parked on the room's grid, at the top left cell of the furniture on the room's floor.

The furniture on top of a skipped entry was never read by the load before. The engine's item reader throws on a name it does not know, and a throw inside `load_game` returns the save to the title. The helper therefore reads each saved slot on its own inside a `try`. A slot that cannot be read is dropped with a warn, and the load goes on.

The entries are parked on the grid and not pushed onto `lost_items`, because `load_game` assigns a grid's `lost_items` from the save after the grid has loaded. The companion fix moves them once the saved lists are in place.

The anchor lies inside text that [save_load_blueprint_node_tolerance](save_load_blueprint_node_tolerance.md) re-emits verbatim, so the catalog declares the dependency. On an intact install every object name resolves, and the call never runs.

## See Also

- [save_load_retention_spill](save_load_retention_spill.md) - The companion that moves the parked entries onto each grid's lost items.
- [save_load_unplaced_object_retention](save_load_unplaced_object_retention.md) - The same rescue for a known object that fails to place.
- [save_load_former_tabletop_retention](save_load_former_tabletop_retention.md) - The same rescue for furniture on top of a piece that was placed.
- [save_load_lost_items_relocate](save_load_lost_items_relocate.md) - The fix that recovers lost items whose location is gone.
