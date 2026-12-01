// A building interior the load left empty takes its chests and furniture with
// it. The save still holds the interior's file, and what its objects carried
// lands where the building that owned the interior was.

// The file carries the owner's location and cell, as the load records them.
var ia_farm = sl_room();
var ia_town = sl_room();
var ia_file = {
    object_list: [
        { object_id: "chest", top_left_x: 4, top_left_y: 6, inventory: 0 },
        { object_id: "vase", top_left_x: 8, top_left_y: 6 },
        { object_id: "turnip_crop", top_left_x: 10, top_left_y: 6 },
    ],
    inventories: [sl_saved([10, 0, 5])],
    __mmapi_owner_grid: LocationId.Farm,
    __mmapi_owner_x: 140,
    __mmapi_owner_y: 30,
};
sl_grids([ia_farm, ia_town], [undefined]);
deq("the file's owner is the room its building was in", __mmapi_save_interior_owner_room(ia_file), ia_farm);
deq("the count of what the interior carried comes back", __mmapi_save_park_dropped_interior(ia_file, undefined), 4);
__mmapi_save_spill_parked_stacks();
deq("a chest in the interior lands in its building's room as its item", sl_count_item(ia_farm, "chest_item"), 1);
deq("  with the stacks it stored", sl_count_item(ia_farm, "stored"), 2);
deq("furniture in the interior lands as its item", sl_count_item(ia_farm, "vase_item"), 1);
deq("an object that is not furniture and stores nothing adds nothing", ia_farm.lost_items.count(), 4);
deq("everything lands at the building's cell, across", ia_farm.lost_items.get(3).x, 140 * 8 + 4);
deq("  and down", ia_farm.lost_items.get(3).y, 30 * 8 + 4);
deq("Town gains nothing", ia_town.lost_items.count(), 0);

// An interior no building owns has no cell to land at, and goes to Town.
var ib_farm = sl_room();
var ib_town = sl_room();
var ib_file = {
    object_list: [
        { object_id: "vase", top_left_x: 0, top_left_y: 0 },
        { object_id: "vase", top_left_x: 2, top_left_y: 0 },
        { object_id: "vase", top_left_x: 4, top_left_y: 0 },
        { object_id: "vase", top_left_x: 6, top_left_y: 0 },
        { object_id: "vase", top_left_x: 8, top_left_y: 0 },
    ],
    inventories: [],
};
sl_grids([ib_farm, ib_town], [undefined]);
deq("a file with no record has no owner", __mmapi_save_interior_owner_room(ib_file), undefined);
__mmapi_save_park_dropped_interior(ib_file, undefined);
__mmapi_save_spill_parked_stacks();
deq("what an interior with no building carried lands in Town", ib_town.lost_items.count(), 5);
deq("the first object lands at the first cell of the row, across", ib_town.lost_items.get(0).x, 121 * 8 + 4);
deq("  and down", ib_town.lost_items.get(0).y, 262 * 8 + 4);
deq("the fourth object lands at the last cell of the row", ib_town.lost_items.get(3).x, 124 * 8 + 4);
deq("the fifth lands back at the first", ib_town.lost_items.get(4).x, 121 * 8 + 4);
deq("no other room gains anything", ib_farm.lost_items.count(), 0);

// A building in a location the load built no grid for is no place to land.
var ic_farm = sl_room();
var ic_town = sl_room();
var ic_file = {
    object_list: [{ object_id: "vase", top_left_x: 0, top_left_y: 0 }],
    inventories: [],
    __mmapi_owner_grid: LocationId.Dungeon,
    __mmapi_owner_x: 5,
    __mmapi_owner_y: 5,
};
sl_grids([ic_farm, ic_town], [undefined]);
deq("an owner in a location with no grid is no owner", __mmapi_save_interior_owner_room(ic_file), undefined);
__mmapi_save_park_dropped_interior(ic_file, undefined);
__mmapi_save_spill_parked_stacks();
deq("  and the items go to Town", ic_town.lost_items.count(), 1);

// Only an interior the load left empty is touched.
var id_farm = sl_room();
var id_town = sl_room();
var id_barn = sl_room();
sl_grids([id_farm, id_town], [id_barn, undefined]);
deq("an interior that loaded parks nothing", __mmapi_save_park_dropped_interior(ib_file, id_barn), 0);
deq("a slot with no file in the save parks nothing", __mmapi_save_park_dropped_interior(undefined, undefined), 0);
deq("a slot with no file in the save has no owner", __mmapi_save_interior_owner_room(undefined), undefined);
__mmapi_save_spill_parked_stacks();
deq("  and nothing lands anywhere", id_town.lost_items.count() + id_farm.lost_items.count(), 0);
