// A saved entry that will not become a node gives up everything it carried,
// which is its own inventory and the inventory of everything saved inside it.
// None of the names here has an item, so only stored items land.

var ea_room = sl_room();
var ea_entry = { object_id: "gone", top_left_x: 126, top_left_y: 32, inventory: 1 };
deq("the count of what was parked comes back",
    __mmapi_save_park_entry(ea_room, ea_entry, [sl_filled([1]), sl_filled([10, 10, 10])]), 3);
sl_land([ea_room], []);
deq("the entry's inventory is the one its index names", ea_room.lost_items.count(), 3);

// This table has a chest on top of it, and the chest is saved inside the
// table's entry.
var eb_room = sl_room();
var eb_entry = {
    object_id: "gone", top_left_x: 134, top_left_y: 30,
    sub_grid_blob: {
        object_list: [{ object_id: "builtin", top_left_x: 1, top_left_y: 1, inventory: 0 }],
        inventories: [sl_saved([10, 0, 4])],
    },
};
var eb_fields = array_length(struct_get_names(eb_entry));
__mmapi_save_park_entry(eb_room, eb_entry, []);
sl_land([eb_room], []);
deq("what was on top of a skipped entry lands with it", eb_room.lost_items.count(), 2);
deq("  at the skipped entry's cell, across", eb_room.lost_items.get(0).x, 134 * 8 + 4);
deq("  and down", eb_room.lost_items.get(0).y, 30 * 8 + 4);
deq("the saved entry gains no field", array_length(struct_get_names(eb_entry)), eb_fields);

// This entry has furniture on top of the furniture on top of it.
var ec_room = sl_room();
var ec_entry = {
    object_id: "gone", top_left_x: 7, top_left_y: 9, inventory: 0,
    sub_grid_blob: {
        object_list: [{
            object_id: "builtin", top_left_x: 0, top_left_y: 0, inventory: 0,
            sub_grid_blob: {
                object_list: [{ object_id: "builtin", top_left_x: 0, top_left_y: 0, inventory: 0 }],
                inventories: [sl_saved([2])],
            },
        }],
        inventories: [sl_saved([3, 3])],
    },
};
__mmapi_save_park_entry(ec_room, ec_entry, [sl_filled([1])]);
sl_land([ec_room], []);
deq("every level saved inside the entry lands", ec_room.lost_items.count(), 4);
deq("  all at the skipped entry's cell", ec_room.lost_items.get(3).x, 7 * 8 + 4);

// An entry with nothing to give parks nothing.
var ed_room = sl_room();
deq("an entry that stores nothing parks nothing",
    __mmapi_save_park_entry(ed_room, { object_id: "gone", top_left_x: 1, top_left_y: 1 }, [sl_filled([9])]), 0);
deq("a caller with no inventories array is not loading a save, and parks nothing",
    __mmapi_save_park_entry(ed_room, { object_id: "chest", top_left_x: 1, top_left_y: 1, inventory: 0 }, undefined), 0);
sl_land([ed_room], []);
deq("  and nothing lands", ed_room.lost_items.count(), 0);
