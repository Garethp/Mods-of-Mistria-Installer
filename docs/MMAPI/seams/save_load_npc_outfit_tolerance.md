# Engine Fix: save_load_npc_outfit_tolerance

An NPC saved in an unknown outfit is given the season's outfit with a warn instead of aborting the load.

`save_load_npc_outfit_tolerance` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GameplaySystems/NPCs/Npc.gml` |
| **Locator** | text anchor on the `set_outfit` call in `deserialize` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_npc_outfit_tolerance` |

## The Edit

The replace looks the saved outfit up before it sets it. A lookup of `value.outfit` in `self.wardrobe.outfits`, with the marker on its line, is the lookup `set_outfit` asserts on. When the lookup finds the outfit, the pristine `set_outfit` call runs. When it does not, the fix takes the outfit `default_npc_outfit_selector` returns for the NPC and `CALENDAR.time`, logs a warn naming the NPC, the saved outfit and the replacement, and sets the replacement.

Every NPC blob in the save carries the name of the outfit the NPC was wearing, and `Npc.deserialize` passes it to `Wardrobe.set_outfit`, which asserts that the NPC has an outfit of that name. Outfits are fiddle content, so mods can mint outfit names. An NPC that was wearing a mod's outfit when the save was written aborts the load once the mod is removed.

`default_npc_outfit_selector` returns the outfit named for the season of a calendar time, or `spring` when the NPC has no outfit for that season. `load_game` restores `CALENDAR.time` before it reaches the NPCs, so the replacement is the outfit for the season of the saved date. The fix calls that function and not the prototype's `get_suitable_outfit_key`. A selector that asks whether its NPC is unlocked reads `MIST.scene_history`, and `load_game` restores `MIST.scene_history` after the NPCs, so inside `deserialize` such a selector answers as it does for a locked NPC. An NPC whose own selector would return another outfit therefore wears the season's outfit until `npcs_on_new_day()` next sets every NPC's outfit from its own selector.

The edit sits at the load's own call. `set_outfit` itself is unchanged, so every other caller keeps the assert.

`set_outfit` also writes the outfit's name to the NPC's `<npc>_outfit` world fact, and `load_game` restores the saved world facts after the NPCs. The fact therefore holds the saved name again when the load finishes. It keeps that name until the NPC's outfit is next set, which `npcs_on_new_day()` does for every NPC.

For an outfit the NPC has, the pristine call runs with the same argument, so an intact install behaves exactly as before.

## See Also

- [save_load_npc_location_tolerance](save_load_npc_location_tolerance.md) - The fix for the location the same NPC blob carries.
- [save_load_animal_variant_tolerance](save_load_animal_variant_tolerance.md) - Another fix that replaces a saved name instead of dropping it.
- [save_load_failure_report](save_load_failure_report.md) - The fix that logs a load that still throws.
